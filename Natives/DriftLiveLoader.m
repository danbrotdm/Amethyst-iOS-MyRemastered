#import "DriftLiveLoader.h"
#import "installer/FabricUtils.h"
#import "installer/NeoForgeVersionFetcher.h"
#import "installer/ForgeDirectInstaller.h"
#import "installer/NeoForgeDirectInstaller.h"
#import "MinecraftResourceUtils.h"
#import "PLMirrorCenter.h"
#import "PLDownloadClient.h"
#import "DownloadTaskManager.h"
#import <CommonCrypto/CommonDigest.h>

static NSError *DLError(NSString *message){return [NSError errorWithDomain:@"DriftLoader" code:1 userInfo:@{NSLocalizedDescriptionKey:message}];}
static NSString *DLString(id v){return [v isKindOfClass:NSString.class]?v:@"";}
static BOOL DLSafe(NSString *v){return v.length&&[v isEqual:v.lastPathComponent]&&![v isEqual:@"."]&&![v isEqual:@".."]&&[v rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._+-"] invertedSet]].location==NSNotFound;}
static DriftLoaderChoice *DLChoice(NSString *kind,NSString *mc,NSString *version,NSDictionary *raw){DriftLoaderChoice*c=[DriftLoaderChoice new];c.kind=kind;c.minecraft=mc;c.version=version;c.label=version;c.raw=raw?:@{};return c.installedVersionIdentifier?c:nil;}
@implementation DriftLiveLoader
- (DriftLoaderPickerViewController *)pickerForMinecraft:(NSString *)version dark:(BOOL)dark{
    DriftLoaderPickerViewController *vc=[[DriftLoaderPickerViewController alloc]initWithMinecraft:version dark:dark];vc.fetchChoices=^(NSString *kind,NSString *minecraft,DriftLoaderChoicesReply reply){[self choices:kind minecraft:minecraft reply:reply];};return vc;
}
- (void)fetchURLs:(NSArray<NSURL*>*)urls index:(NSUInteger)index done:(void(^)(NSData*,NSError*))done{
    if(index>=urls.count){done(nil,DLError(@"All loader version sources failed."));return;}NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:urls[index]];request.timeoutInterval=25;
    [[NSURLSession.sharedSession dataTaskWithRequest:request completionHandler:^(NSData*data,NSURLResponse*response,NSError*error){
        NSInteger code=[(NSHTTPURLResponse*)response statusCode];if(error||code<200||code>=300||!data.length||data.length>16*1024*1024){[self fetchURLs:urls index:index+1 done:done];return;}done(data,nil);
    }] resume];
}
- (void)choices:(NSString*)kind minecraft:(NSString*)mc reply:(DriftLoaderChoicesReply)reply{
    if(!DLSafe(mc)){reply(nil,DLError(@"Choose an exact Minecraft release first."));return;}
    if([kind isEqual:@"neoforge"]){[NeoForgeVersionFetcher fetchVersionsForGameVersion:mc completion:^(NSArray *versions,NSError *error){NSMutableArray *rows=[NSMutableArray array];for(id v in versions){DriftLoaderChoice*c=DLChoice(kind,mc,DLString(v),@{});if(c)[rows addObject:c];}dispatch_async(dispatch_get_main_queue(),^{reply(rows,error);});}];return;}
    NSURL *url=nil;if([kind isEqual:@"fabric"]||[kind isEqual:@"quilt"]){NSString*vendor=[kind isEqual:@"fabric"]?@"Fabric":@"Quilt";url=[NSURL URLWithString:[NSString stringWithFormat:@"%@/%@",FabricUtils.endpoints[vendor][@"loader"],mc]];}
    else if([kind isEqual:@"forge"])url=[NSURL URLWithString:@"https://maven.minecraftforge.net/net/minecraftforge/forge/maven-metadata.xml"];
    else if([kind isEqual:@"optifine"])url=[NSURL URLWithString:[NSString stringWithFormat:@"https://bmclapi2.bangbang93.com/optifine/%@",mc]];
    if(!url){reply(nil,DLError(@"Unsupported loader."));return;}
    NSArray*urls=[PLMirrorCenter candidateURLsForOriginalURL:url resourceType:PLMirrorResourceTypeModLoader];
    [self fetchURLs:urls index:0 done:^(NSData*data,NSError*error){NSMutableArray *rows=[NSMutableArray array];NSMutableSet *seen=[NSMutableSet set];
        if(data&&[kind isEqual:@"forge"]){NSString *xml=[[NSString alloc]initWithData:data encoding:NSUTF8StringEncoding];NSString *prefix=[mc stringByAppendingString:@"-"];NSRegularExpression *re=[NSRegularExpression regularExpressionWithPattern:@"<version>([^<]+)</version>" options:0 error:nil];for(NSTextCheckingResult*t in [re matchesInString:xml?:@"" options:0 range:NSMakeRange(0,xml.length)]){NSString*full=[xml substringWithRange:[t rangeAtIndex:1]];if(![full hasPrefix:prefix])continue;NSString*version=[full substringFromIndex:prefix.length];if([seen containsObject:version])continue;DriftLoaderChoice*c=DLChoice(kind,mc,version,@{@"coordinate":full});if(c){[rows addObject:c];[seen addObject:version];}}[rows sortUsingComparator:^NSComparisonResult(DriftLoaderChoice*a,DriftLoaderChoice*b){return [b.version localizedStandardCompare:a.version];}];}
        else if(data){id json=[NSJSONSerialization JSONObjectWithData:data options:0 error:&error];if([json isKindOfClass:NSArray.class])for(NSDictionary*r in json){if(![r isKindOfClass:NSDictionary.class])continue;NSString*version=nil;if([kind isEqual:@"optifine"]){NSString*t=DLString(r[@"type"]),*p=DLString(r[@"patch"]);if(!DLSafe(t)||!DLSafe(p))continue;version=[NSString stringWithFormat:@"%@_%@",t,p];}else if([r[@"loader"] isKindOfClass:NSDictionary.class])version=DLString(r[@"loader"][@"version"]);
            if(!version.length||[seen containsObject:version])continue;DriftLoaderChoice*c=DLChoice(kind,mc,version,r);if(c){[rows addObject:c];[seen addObject:version];}}}
        dispatch_async(dispatch_get_main_queue(),^{reply(rows,error);});
    }];
}
- (BOOL)download:(NSArray<NSURL*>*)urls path:(NSString*)path archive:(BOOL)archive name:(NSString*)name valid:(BOOL(^)(void))valid error:(NSError**)error{
    PLDownloadRequest *req=[PLDownloadRequest new];req.candidateURLs=urls;req.destinationPath=path;req.allowZipFallbackCheck=archive;
    DownloadTaskManager*m=DownloadTaskManager.sharedManager;DownloadTaskItem *item=[m registerTaskWithResourceType:DownloadTaskResourceTypeModloader resourceName:name displayName:name downloadSource:@"configured" rawTask:nil supportsResume:NO iconURL:nil];
    [m setTaskWithId:item.taskId state:DownloadTaskStateDownloading];dispatch_semaphore_t sem=dispatch_semaphore_create(0);__block BOOL success=NO;__block NSError*failure=nil;
    PLDownloadOperation*op=[PLDownloadClient.sharedClient startRequest:req progress:nil speed:nil completion:^(BOOL ok,NSError*e){success=ok;failure=e;dispatch_semaphore_signal(sem);}];item.rawTask=op;
    NSDate*deadline=[NSDate dateWithTimeIntervalSinceNow:15*60];while(dispatch_semaphore_wait(sem,dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC))!=0){if(!valid()||item.state==DownloadTaskStateCancelled||deadline.timeIntervalSinceNow<=0){[PLDownloadClient.sharedClient cancelOperation:op];failure=DLError(@"Loader download stopped or target changed.");break;}}
    BOOL ok=success&&valid()&&item.state!=DownloadTaskStateCancelled;if(!ok&&!failure)failure=DLError(@"Loader download did not verify.");if(item.state!=DownloadTaskStateCancelled)[m setTaskWithId:item.taskId completedWithError:ok?nil:failure];if(!ok&&error)*error=failure;return ok;
}
- (BOOL)validJSON:(NSDictionary*)json identifier:(NSString*)identifier minecraft:(NSString*)mc{
    return [json isKindOfClass:NSDictionary.class]&&[json[@"id"] isEqual:identifier]&&[json[@"inheritsFrom"] isEqual:mc]&&[json[@"mainClass"] isKindOfClass:NSString.class]&&[json[@"mainClass"] length]&&![json[@"mainClass"] containsString:@"MissingLoader"]&&[json[@"libraries"] isKindOfClass:NSArray.class]&&[json[@"libraries"] count]>0;
}
- (BOOL)prepareChoice:(DriftLoaderChoice*)choice root:(NSString*)root gameDirectory:(NSString*)gameDirectory valid:(BOOL(^)(void))valid error:(NSError**)error{
    NSString *identifier=choice.installedVersionIdentifier,*mc=choice.minecraft,*kind=choice.kind;
    if(!identifier||!valid()||NSThread.isMainThread){if(error)*error=DLError(@"Invalid or changed loader target.");return NO;}
    if([kind isEqual:@"vanilla"])return YES;
    NSFileManager *fm=NSFileManager.defaultManager;NSString *versionDir=[root stringByAppendingPathComponent:[@"versions" stringByAppendingPathComponent:identifier]],*jsonPath=[versionDir stringByAppendingPathComponent:[identifier stringByAppendingPathExtension:@"json"]];
    if(![versionDir isEqual:versionDir.stringByResolvingSymlinksInPath]){if(error)*error=DLError(@"The version directory is a symbolic link.");return NO;}
    if([fm fileExistsAtPath:versionDir]){NSData*d=[NSData dataWithContentsOfFile:jsonPath];NSDictionary*j=d?[NSJSONSerialization JSONObjectWithData:d options:0 error:nil]:nil;if([self validJSON:j identifier:identifier minecraft:mc])return YES;if(error)*error=DLError(@"An incomplete loader directory already exists. Its files were not overwritten.");return NO;}
    NSString *temp=[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];if(![fm createDirectoryAtPath:temp withIntermediateDirectories:NO attributes:nil error:error])return NO;
    BOOL installed=NO;
    @try{
        if([kind isEqual:@"fabric"]||[kind isEqual:@"quilt"]){
            NSString*vendor=[kind isEqual:@"fabric"]?@"Fabric":@"Quilt";NSString*file=[temp stringByAppendingPathComponent:@"profile.json"];
            if(![self download:[FabricUtils candidateURLsForVendor:vendor minecraftVersion:mc loaderVersion:choice.version] path:file archive:NO name:choice.label valid:valid error:error])return NO;
            NSData*d=[NSData dataWithContentsOfFile:file];NSDictionary*j=d?[NSJSONSerialization JSONObjectWithData:d options:0 error:nil]:nil;
            if(![self validJSON:j identifier:identifier minecraft:mc]||!valid()){if(error)*error=DLError(@"The loader profile did not match the selected version.");return NO;}
            if(![fm createDirectoryAtPath:versionDir withIntermediateDirectories:NO attributes:nil error:error])return NO;
            installed=[fm moveItemAtPath:file toPath:jsonPath error:error];
        }else if([kind isEqual:@"forge"]||[kind isEqual:@"neoforge"]){
            NSString*url=nil;
            if([kind isEqual:@"forge"]){NSString*full=[NSString stringWithFormat:@"%@-%@",mc,choice.version];url=[NSString stringWithFormat:@"https://maven.minecraftforge.net/net/minecraftforge/forge/%@/forge-%@-installer.jar",full,full];}
            else url=[NeoForgeVersionFetcher installerURLForVersion:choice.version];
            NSString*file=[temp stringByAppendingPathComponent:@"installer.jar"];if(![self download:[PLMirrorCenter candidateURLsForOriginalURL:[NSURL URLWithString:url] resourceType:PLMirrorResourceTypeModLoader] path:file archive:YES name:choice.label valid:valid error:error]||!valid()||[fm fileExistsAtPath:versionDir])return NO;
            if([kind isEqual:@"forge"])installed=[ForgeDirectInstaller installForgeFromInstaller:file versionId:identifier customGameDir:gameDirectory skipRegisterVersion:YES progress:nil error:error];
            else installed=[NeoForgeDirectInstaller installNeoForgeFromInstaller:file versionId:identifier customGameDir:gameDirectory skipRegisterVersion:YES progress:nil error:error];
        }else if([kind isEqual:@"optifine"]){
            NSString*t=DLString(choice.raw[@"type"]),*p=DLString(choice.raw[@"patch"]),*filename=DLString(choice.raw[@"filename"]);if(!DLSafe(t)||!DLSafe(p))return NO;
            NSMutableArray*urls=[NSMutableArray arrayWithObject:[NSURL URLWithString:[NSString stringWithFormat:@"https://bmclapi2.bangbang93.com/optifine/%@/%@/%@",mc,t,p]]];if(DLSafe(filename))[urls addObject:[NSURL URLWithString:[NSString stringWithFormat:@"https://optifine.net/downloadx?f=%@",filename]]];
            NSString*file=[temp stringByAppendingPathComponent:@"optifine.jar"];if(![self download:urls path:file archive:YES name:choice.label valid:valid error:error])return NO;
            NSData*jar=[NSData dataWithContentsOfFile:file];if(!jar.length||jar.length>UINT32_MAX||!valid())return NO;NSString*libraryRelative=[NSString stringWithFormat:@"optifine/OptiFine/%@/%@.jar",mc,identifier],*libraries=[root stringByAppendingPathComponent:@"libraries"],*library=[libraries stringByAppendingPathComponent:libraryRelative];
            if(![library isEqual:library.stringByResolvingSymlinksInPath]||![fm createDirectoryAtPath:library.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:error])return NO;
            if([fm fileExistsAtPath:library]){if(![[NSData dataWithContentsOfFile:library] isEqual:jar]){if(error)*error=DLError(@"An existing OptiFine library differs; it was preserved.");return NO;}}
            else if(![fm moveItemAtPath:file toPath:library error:error])return NO;
            NSArray*wrapper=[MinecraftResourceUtils optifineLaunchWrapperLibrariesWithOptiFineJarPath:library librariesDir:libraries];if(!wrapper){if(error)*error=DLError(@"This OptiFine archive has no supported launch wrapper.");return NO;}
            unsigned char digest[CC_SHA1_DIGEST_LENGTH];CC_SHA1(jar.bytes,(CC_LONG)jar.length,digest);NSMutableString*sha=[NSMutableString string];for(int i=0;i<CC_SHA1_DIGEST_LENGTH;i++)[sha appendFormat:@"%02x",digest[i]];
            NSArray*libs=[wrapper arrayByAddingObject:@{@"name":[NSString stringWithFormat:@"optifine:OptiFine:%@",identifier],@"downloads":@{@"artifact":@{@"path":libraryRelative,@"url":@"",@"size":@(jar.length),@"sha1":sha}}}];
            NSDictionary*json=@{@"id":identifier,@"inheritsFrom":mc,@"type":@"release",@"mainClass":@"net.minecraft.launchwrapper.Launch",@"minecraftArguments":@"--username ${auth_player_name} --version ${version_name} --gameDir ${game_directory} --assetsDir ${assets_root} --assetIndex ${assets_index_name} --uuid ${auth_uuid} --accessToken ${auth_access_token} --userType ${user_type} --versionType ${version_type} --tweakClass optifine.OptiFineTweaker",@"libraries":libs,@"jar":mc,@"minimumLauncherVersion":@21};
            if(!valid()||![fm createDirectoryAtPath:versionDir withIntermediateDirectories:NO attributes:nil error:error])return NO;NSData*d=[NSJSONSerialization dataWithJSONObject:json options:NSJSONWritingPrettyPrinted error:error];installed=d&&[d writeToFile:jsonPath options:NSDataWritingAtomic error:error];
        }
        NSData*d=[NSData dataWithContentsOfFile:jsonPath];NSDictionary*j=d?[NSJSONSerialization JSONObjectWithData:d options:0 error:nil]:nil;
        if(!installed||!valid()||![self validJSON:j identifier:identifier minecraft:mc]){if(error&&!*error)*error=DLError(@"The loader did not produce a valid matching launch profile.");return NO;}return YES;
    }@finally{[fm removeItemAtPath:temp error:nil];}
}
@end
