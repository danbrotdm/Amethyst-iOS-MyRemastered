#import "DriftLiveRuntime.h"
#import "DriftRuntimeXZ.h"
#import "DownloadTaskManager.h"
#import "DownloadTaskItem.h"
#import "PLTaskStages.h"
#import "LauncherPreferences.h"
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
static NSString *RuntimeHome(void){const char*p=getenv("POJAV_HOME");return p?[@(p) stringByResolvingSymlinksInPath]:nil;}
static BOOL RuntimeInside(NSString*path,NSString*root){return path.length&&root.length&&([path isEqual:root]||[path hasPrefix:[root stringByAppendingString:@"/"]]);}
static uint32_t be32(const unsigned char*p){return (uint32_t)p[0]<<24|(uint32_t)p[1]<<16|(uint32_t)p[2]<<8|p[3];}
static uint32_t le32(const unsigned char*p){return (uint32_t)p[3]<<24|(uint32_t)p[2]<<16|(uint32_t)p[1]<<8|p[0];}
static BOOL ThinARM64(int fd,uint64_t offset){unsigned char h[32];if(offset>INT64_MAX||pread(fd,h,sizeof h,(off_t)offset)!=sizeof h)return NO;return le32(h)==0xfeedfacf&&le32(h+4)==0x0100000c&&le32(h+12)==6;}
static BOOL RuntimeMachO(NSString*path){int fd=open(path.fileSystemRepresentation,O_RDONLY|O_NOFOLLOW);if(fd<0)return NO;BOOL valid=ThinARM64(fd,0);unsigned char h[8];if(!valid&&pread(fd,h,8,0)==8){uint32_t magic=be32(h),n=be32(h+4);if((magic==0xcafebabe||magic==0xcafebabf)&&n<=64){size_t stride=magic==0xcafebabf?32:20;for(uint32_t i=0;i<n;i++){unsigned char slice[32];if(pread(fd,slice,stride,8+stride*i)!=(ssize_t)stride)break;if(be32(slice)==0x0100000c){uint64_t off=magic==0xcafebabf?((uint64_t)be32(slice+8)<<32)|be32(slice+12):be32(slice+8);if(ThinARM64(fd,off)){valid=YES;break;}}}}}close(fd);return valid;}
static NSString *RuntimeValue(NSString*text,NSString*key){NSString*prefix=[key stringByAppendingString:@"=\""];for(NSString*line in [text componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet])if([line hasPrefix:prefix]&&[line hasSuffix:@"\""]&&line.length>prefix.length)return [line substringWithRange:NSMakeRange(prefix.length,line.length-prefix.length-1)];return nil;}
@interface DriftLiveRuntime ()
@property(nonatomic,readwrite,getter=isBusy) BOOL busy;
@property(nonatomic,readwrite,copy) NSString*status;
@property(nonatomic,strong) NSProgress*progress;
@property(nonatomic,copy) NSString*taskId;
@property(nonatomic) int64_t totalBytes;
@end
static int RuntimeCancelled(void*ctx){DriftLiveRuntime*o=(__bridge DriftLiveRuntime*)ctx;return o.progress.cancelled;}
static void RuntimeProgress(void*ctx,uint64_t bytes){DriftLiveRuntime*o=(__bridge DriftLiveRuntime*)ctx;dispatch_async(dispatch_get_main_queue(),^{if(!o.busy||o.progress.cancelled)return;o.progress.completedUnitCount=MIN((int64_t)bytes,o.totalBytes);double fraction=o.totalBytes?MIN(.99,(double)bytes/o.totalBytes):0;o.status=[NSString stringWithFormat:@"Extracting · %.0f%%",100*fraction];DownloadTaskManager*m=DownloadTaskManager.sharedManager;if(o.taskId.length){[m updateTaskWithId:o.taskId progress:fraction totalBytes:o.totalBytes downloadedBytes:(int64_t)bytes];[m updateTaskWithId:o.taskId stageAtIndex:0 progress:fraction message:o.status];}if(o.didChange)o.didChange();});}
@implementation DriftLiveRuntime
+ (NSDictionary*)runtimeInfoAtPath:(NSString*)path external:(BOOL)external{
    if(!path.length)return nil;NSFileManager*fm=NSFileManager.defaultManager;NSString*canonical=path.stringByResolvingSymlinksInPath;
    NSMutableArray*roots=[NSMutableArray arrayWithObject:canonical];for(NSString*n in [fm contentsOfDirectoryAtPath:canonical error:nil]){NSString*p=[canonical stringByAppendingPathComponent:n];if([p.stringByResolvingSymlinksInPath isEqual:p]&&[[fm attributesOfItemAtPath:p error:nil][NSFileType] isEqual:NSFileTypeDirectory])[roots addObject:p];}
    NSMutableArray*valid=[NSMutableArray array];for(NSString*dir in roots){NSString*release=[dir stringByAppendingPathComponent:@"release"],*jvm=[dir stringByAppendingPathComponent:@"lib/server/libjvm.dylib"];NSDictionary*a=[fm attributesOfItemAtPath:release error:nil];if(![a[NSFileType] isEqual:NSFileTypeRegular]||[a[NSFileSize] unsignedLongLongValue]>524288||!RuntimeInside(jvm.stringByResolvingSymlinksInPath,dir)||!RuntimeMachO(jvm.stringByResolvingSymlinksInPath))continue;NSString*text=[NSString stringWithContentsOfFile:release encoding:NSUTF8StringEncoding error:nil];NSString*version=RuntimeValue(text,@"JAVA_VERSION");NSInteger major=[version hasPrefix:@"1.8"]?8:version.integerValue;if(major<8||(external&&(![RuntimeValue(text,@"OS_ARCH") isEqual:@"aarch64"]||![RuntimeValue(text,@"OS_NAME") isEqual:@"Darwin"])))continue;[valid addObject:@{@"root":dir,@"version":version,@"major":[@(major) stringValue]}];}
    return valid.count==1?valid.firstObject:nil;
}
- (void)importURL:(NSURL*)url completion:(void(^)(NSString*,NSString*))completion{
    if(self.busy||!url.isFileURL||![url.path.lowercaseString hasSuffix:@".tar.xz"]){completion(nil,@"Choose a Java runtime .tar.xz archive.");return;}
    NSString*home=RuntimeHome();if(!home.length){completion(nil,@"Launcher home unavailable.");return;}
    BOOL scoped=[url startAccessingSecurityScopedResource];NSFileManager*fm=NSFileManager.defaultManager;NSDictionary*a=[fm attributesOfItemAtPath:url.path error:nil];uint64_t size=[a[NSFileSize] unsignedLongLongValue];
    if(![a[NSFileType] isEqual:NSFileTypeRegular]||!size||size>2ULL*1024*1024*1024){if(scoped)[url stopAccessingSecurityScopedResource];completion(nil,@"Archive is invalid or exceeds 2 GB.");return;}
    NSString*parent=[home stringByAppendingPathComponent:@"java_runtimes"],*stage=[parent stringByAppendingPathComponent:[@".drift-runtime-" stringByAppendingString:NSUUID.UUID.UUIDString]];
    NSError*error=nil;if(![parent.stringByResolvingSymlinksInPath isEqual:parent]||![fm createDirectoryAtPath:parent withIntermediateDirectories:YES attributes:nil error:&error]||![fm createDirectoryAtPath:stage withIntermediateDirectories:NO attributes:nil error:&error]){if(scoped)[url stopAccessingSecurityScopedResource];completion(nil,error.localizedDescription?:@"Cannot create safe runtime staging directory.");return;}
    self.busy=YES;self.status=@"Preparing runtime import";self.totalBytes=size;self.progress=[NSProgress progressWithTotalUnitCount:size];DownloadTaskManager*m=DownloadTaskManager.sharedManager;
    NSString*filename=url.lastPathComponent;DownloadTaskItem*task=[m registerTaskWithResourceType:DownloadTaskResourceTypeJavaRuntime resourceName:filename displayName:[@"Import Java · " stringByAppendingString:filename] downloadSource:@"Local file" rawTask:self.progress supportsResume:NO iconURL:nil];
    self.taskId=task.taskId;if(self.taskId.length){[m setTaskWithId:self.taskId stages:PLTaskStagesSingleFile()];[m setTaskWithId:self.taskId state:DownloadTaskStateDownloading];[m updateTaskWithId:self.taskId stageAtIndex:0 status:PLTaskStageStatusRunning];}
    if(self.didChange)self.didChange();
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{char message[512]={0};BOOL ok=DriftExtractRuntimeXZ(url.path.fileSystemRepresentation,stage.fileSystemRepresentation,3ULL*1024*1024*1024,RuntimeProgress,RuntimeCancelled,(__bridge void*)self,message,sizeof message);if(scoped)[url stopAccessingSecurityScopedResource];
        NSDictionary*info=ok?[DriftLiveRuntime runtimeInfoAtPath:stage external:YES]:nil;NSString*failure=ok?(info?nil:@"Archive does not contain exactly one compatible ARM64 Darwin Java runtime with libjvm.dylib."):([NSString stringWithUTF8String:message]?:@"Extraction failed.");
        NSString*root=info[@"root"];
        if(info){for(NSString*relative in [fm enumeratorAtPath:root]){NSString*p=[root stringByAppendingPathComponent:relative];if(!RuntimeInside(p.stringByResolvingSymlinksInPath,root)){failure=@"Runtime links escape its Java home.";break;}}}
        dispatch_async(dispatch_get_main_queue(),^{BOOL cancelled=self.progress.cancelled;NSString*imported=nil,*err=failure;
            if(!err&&!cancelled&&[RuntimeHome() isEqual:home]&&[parent.stringByResolvingSymlinksInPath isEqual:parent]){
                NSString*name=[NSString stringWithFormat:@"java-%@-import-%@",info[@"major"],[NSUUID.UUID.UUIDString substringToIndex:8]],*dest=[parent stringByAppendingPathComponent:name];NSError*e=nil;
                if(![fm fileExistsAtPath:dest]&&[fm moveItemAtPath:root toPath:dest error:&e]){if([DriftLiveRuntime runtimeInfoAtPath:dest external:YES])imported=name;else{err=@"Imported runtime could not be verified after publication.";if([dest.stringByResolvingSymlinksInPath isEqual:dest])[fm removeItemAtPath:dest error:nil];}}else err=e.localizedDescription?:@"Cannot publish runtime.";
            }else if(!err)err=cancelled?@"Import cancelled.":@"Launcher home changed during import.";
            // Delete only this unique staging directory; if its root was moved, it is absent.
            if([stage.stringByResolvingSymlinksInPath isEqual:stage]&&[fm fileExistsAtPath:stage])[fm removeItemAtPath:stage error:nil];
            if(self.taskId.length){if(imported){[m updateTaskWithId:self.taskId progress:1 totalBytes:self.totalBytes downloadedBytes:self.totalBytes];[m updateTaskWithId:self.taskId stageAtIndex:0 status:PLTaskStageStatusCompleted];[m setTaskWithId:self.taskId state:DownloadTaskStateCompleted];}else if(cancelled)[m setTaskWithId:self.taskId state:DownloadTaskStateCancelled];else{[m updateTaskWithId:self.taskId stageAtIndex:0 status:PLTaskStageStatusFailed];[m updateTaskWithId:self.taskId error:[NSError errorWithDomain:@"DriftRuntime" code:1 userInfo:@{NSLocalizedDescriptionKey:err?:@"Import failed."}]];[m setTaskWithId:self.taskId state:DownloadTaskStateFailed];}}
            self.busy=NO;self.taskId=nil;self.progress=nil;self.status=imported?@"Runtime imported":err;if(self.didChange)self.didChange();completion(imported,err);
        });
    });
}
- (void)cancel{[self.progress cancel];}
@end
