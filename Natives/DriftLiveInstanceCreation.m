#import "DriftLiveInstanceCreation.h"
#import "DriftLiveLoader.h"
#import "PLProfiles.h"
#import "PLVersionIdentity.h"
extern NSString *amePCLVersionGameDirAbsolute(NSDictionary*,NSString*);
#import "LauncherPreferences.h"
extern NSMutableArray<NSDictionary *> *remoteVersionList;
#import "MinecraftResourceDownloadTask.h"
#import "DownloadTaskItem.h"
#import "DownloadTaskManager.h"
#import "PLVersionManifest.h"
#import "PLDownloadClient.h"
#import "PLMirrorCenter.h"
#import "ModpackImportService.h"
#include <stdlib.h>

static NSError *DriftCreateError(NSString *reason){return [NSError errorWithDomain:@"DriftInstanceCreation" code:1 userInfo:@{NSLocalizedDescriptionKey:reason}];}
static NSString *DriftCreationRoot(void){
    const char *env=getenv("POJAV_GAME_DIR");return env?[@(env) stringByResolvingSymlinksInPath]:nil;
}
static BOOL DriftCreationNameValid(NSString *value){return value.length&&value.length<=100&&![value isEqual:@"."]&&![value isEqual:@".."]&&![value containsString:@"/"]&&![value containsString:@"\\"];}
static NSDictionary*DriftCreationControlOptions(void){
    const char*env=getenv("POJAV_HOME");NSString*home=env?[@(env) stringByResolvingSymlinksInPath]:nil;NSMutableDictionary*result=[NSMutableDictionary dictionary];
    if(!home.length)return @{};
    for(NSString*k in @[@"defaultTouchCtrl",@"defaultGamepadCtrl"]){NSString*dir=[home stringByAppendingPathComponent:[k isEqual:@"defaultTouchCtrl"]?@"controlmap":@"controlmap/gamepads"];NSMutableArray*names=[NSMutableArray array];if([dir.stringByResolvingSymlinksInPath isEqual:dir])for(NSString*n in [NSFileManager.defaultManager contentsOfDirectoryAtPath:dir error:nil]){NSString*p=[dir stringByAppendingPathComponent:n];if([n.pathExtension.lowercaseString isEqual:@"json"]&&[p.stringByResolvingSymlinksInPath isEqual:p]&&[[NSFileManager.defaultManager attributesOfItemAtPath:p error:nil][NSFileType] isEqual:NSFileTypeRegular])[names addObject:n];}result[k]=[names sortedArrayUsingSelector:@selector(localizedStandardCompare:)];}
    return result;
}
static BOOL DriftCreationControlsValid(NSDictionary*selected){NSDictionary*options=DriftCreationControlOptions();for(NSString*k in selected)if(![options[k] containsObject:selected[k]])return NO;return YES;}
@interface DriftLiveInstanceCreation ()
@property(nonatomic,readwrite,getter=isBusy) BOOL busy;
@property(nonatomic,strong) MinecraftResourceDownloadTask *activeTask;
@property(nonatomic,strong) ModpackImportService *importService;
@property(nonatomic,copy) NSString *reviewedPath;
@property(nonatomic,copy) NSDictionary *reviewedInfo;
@property(nonatomic,copy) NSString *reviewedRoot;
@property(nonatomic,copy) NSString *reviewedStore;
@end
@implementation DriftLiveInstanceCreation
- (DriftCreateInstanceViewController *)createControllerWithDark:(BOOL)dark version:(DriftCatalogRecord *)version{
    DriftCreateInstanceViewController *vc=[[DriftCreateInstanceViewController alloc]initWithDark:dark version:version];
    vc.fetchVersions=^(void (^reply)(NSArray<DriftCatalogRecord *> *,NSError *)){[PLVersionManifest fetchWithCompletion:^(NSDictionary *manifest,NSError *error){
        NSArray *versions=[manifest[@"versions"] isKindOfClass:NSArray.class]?manifest[@"versions"]:nil;reply(versions?[DriftCatalogRecord versions:versions query:@"" filter:0]:nil,error);
    }];};
    vc.controlOptions=DriftCreationControlOptions();__weak DriftCreateInstanceViewController*weakVC=vc;
    vc.createVanilla=^(NSString *name,DriftCatalogRecord *record,void (^reply)(NSString *,NSError *)){[self createVanillaWithName:name version:record controls:weakVC.selectedControls?:@{} completion:reply];};
    vc.createWithLoader=^(NSString *name,DriftCatalogRecord *record,DriftLoaderChoice *choice,void(^reply)(NSString *,NSError *)){[self createWithLoaderName:name version:record choice:choice controls:weakVC.selectedControls?:@{} completion:reply];};
    return vc;
}
- (DriftLoaderPickerViewController *)loaderPickerForVersion:(DriftCatalogRecord *)version dark:(BOOL)dark{return [[DriftLiveLoader new] pickerForMinecraft:version.identifier dark:dark];}
- (DriftModpackReviewViewController *)reviewControllerWithDark:(BOOL)dark localURL:(NSURL *)url{
    DriftModpackReviewViewController *vc=[[DriftModpackReviewViewController alloc]initWithDark:dark];
    vc.loadInfo=^(void (^reply)(NSDictionary *,NSError *)){[self parseLocalModpack:url completion:reply];};
    vc.importInfo=^(NSDictionary *info,void (^reply)(NSError *)){[self importReviewedModpack:info completion:reply];};return vc;
}
- (DriftModpackReviewViewController *)reviewControllerWithDark:(BOOL)dark record:(DriftCatalogRecord *)record release:(DriftAssetRelease *)release{
    DriftModpackReviewViewController *vc=[[DriftModpackReviewViewController alloc]initWithDark:dark];
    vc.loadInfo=^(void (^reply)(NSDictionary *,NSError *)){[self fetchModpack:record release:release completion:reply];};
    vc.importInfo=^(NSDictionary *info,void (^reply)(NSError *)){[self importReviewedModpack:info completion:reply];};return vc;
}
- (void)createVanillaWithName:(NSString *)name version:(DriftCatalogRecord *)version controls:(NSDictionary*)controls completion:(void (^)(NSString *,NSError *))completion{
    NSAssert(NSThread.isMainThread,@"Creation starts on main");
    name=[name stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    PLProfiles *store=PLProfiles.current;NSString *root=DriftCreationRoot(),*storePath=store.profilePath.stringByResolvingSymlinksInPath;
    if(self.busy||!DriftCreationControlsValid(controls)||!root.length||!storePath.length||!DriftCreationNameValid(name)||store.profiles[name]||version.source!=DriftCatalogMinecraft||!version.identifier.length){completion(nil,DriftCreateError(NSLocalizedString(@"Choose a unique instance name and valid Minecraft version.",nil)));return;}
    self.busy=YES;__weak typeof(self) weakSelf=self;
    // Re-read the real manifest and require the exact requested id. Never
    // download a synthetic fixture or a version selected from another source.
    [PLVersionManifest fetchWithCompletion:^(NSDictionary *manifest,NSError *error){
        __strong typeof(weakSelf) s=weakSelf;if(!s)return;
        NSDictionary *entry=nil;for(id v in [manifest[@"versions"] isKindOfClass:NSArray.class]?manifest[@"versions"]:@[])if([v isKindOfClass:NSDictionary.class]&&[v[@"id"] isEqual:version.identifier]){entry=v;break;}
        if(!entry||![root isEqual:DriftCreationRoot()]||![storePath isEqual:PLProfiles.current.profilePath.stringByResolvingSymlinksInPath]){s.busy=NO;completion(nil,error?:DriftCreateError(NSLocalizedString(@"Minecraft version or active game directory changed.",nil)));return;}
        remoteVersionList=[manifest[@"versions"] mutableCopy];if([manifest[@"latest"] isKindOfClass:NSDictionary.class])setPrefObject(@"internal.latest_version",manifest[@"latest"]);
        // The manifest-backed JSON and all libraries/assets use the existing
        // resource downloader and manager-owned verification state.
        MinecraftResourceDownloadTask *task=[MinecraftResourceDownloadTask new];task.maxRetryCount=3;s.activeTask=task;
        __weak MinecraftResourceDownloadTask *weakTask=task;
        void (^finish)(BOOL,NSError *)=^(BOOL success,NSError *failure){
            dispatch_async(dispatch_get_main_queue(),^{
                __strong typeof(weakSelf) strong=weakSelf;MinecraftResourceDownloadTask *t=weakTask;
                if(!strong||!t||strong.activeTask!=t)return;strong.activeTask=nil;strong.busy=NO;
                PLProfiles *fresh=PLProfiles.current;
                if(!success||!DriftCreationControlsValid(controls)||![root isEqual:DriftCreationRoot()]||![storePath isEqual:fresh.profilePath.stringByResolvingSymlinksInPath]||fresh.profiles[name]){
                    completion(nil,failure?:DriftCreateError(NSLocalizedString(@"Download not verified or target changed. No profile was created.",nil)));return;
                }
                NSString *relative=[@"custom_gamedir" stringByAppendingPathComponent:NSUUID.UUID.UUIDString],*folder=[root stringByAppendingPathComponent:relative];
                NSError *dirError=nil;NSFileManager *fm=NSFileManager.defaultManager;NSString *parent=[folder stringByDeletingLastPathComponent];
                if(![fm createDirectoryAtPath:parent withIntermediateDirectories:YES attributes:nil error:&dirError]||[fm fileExistsAtPath:folder]||![fm createDirectoryAtPath:folder withIntermediateDirectories:NO attributes:nil error:&dirError]){completion(nil,dirError?:DriftCreateError(NSLocalizedString(@"Could not create a new isolated directory.",nil)));return;}
                NSMutableDictionary *profile=[@{@"name":name,@"lastVersionId":version.identifier,@"gameDir":[@"./" stringByAppendingString:relative],@"versionIsolation":@"1",@"type":@"custom",@"created":[NSDate date].description} mutableCopy];
                [profile addEntriesFromDictionary:controls];
                NSError *saveError=nil;if(![fresh insertNewProfile:profile withName:name error:&saveError]){NSArray *remaining=[fm contentsOfDirectoryAtPath:folder error:nil];if(remaining&&!remaining.count)[fm removeItemAtPath:folder error:nil];completion(nil,saveError?:DriftCreateError(@"Could not save profile."));return;}
                NSData *data=[NSData dataWithContentsOfFile:fresh.profilePath];
                id saved=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:nil]:nil;
                id savedProfiles=[saved isKindOfClass:NSDictionary.class]?saved[@"profiles"]:nil;
                id savedProfile=[savedProfiles isKindOfClass:NSDictionary.class]?savedProfiles[name]:nil;
                if(![savedProfile isKindOfClass:NSDictionary.class]||![savedProfile[@"gameDir"] isEqual:profile[@"gameDir"]]||![savedProfile[@"lastVersionId"] isEqual:version.identifier]){
                    completion(nil,DriftCreateError(NSLocalizedString(@"The profile was written but could not be reopened. Its data was preserved.",nil)));return;
                }
                [[NSNotificationCenter defaultCenter] postNotificationName:@"ReloadProfileList" object:nil];completion(name,nil);
            });
        };
        task.handleError=^{finish(NO,DriftCreateError(NSLocalizedString(@"Minecraft resource download failed.",nil)));};
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
            [task downloadVersion:entry];NSDate *deadline=[NSDate dateWithTimeIntervalSinceNow:30*60];BOOL ok=NO;
            while(deadline.timeIntervalSinceNow>0){
                if(task.progress.cancelled||![root isEqual:DriftCreationRoot()])break;
                DownloadTaskItem *item=task.currentDownloadTaskItem;
                if(item&&(item.state==DownloadTaskStateCompleted||item.state==DownloadTaskStateFailed||item.state==DownloadTaskStateCancelled)){ok=item.state==DownloadTaskStateCompleted;break;}
                [NSThread sleepForTimeInterval:.5];
            }
            if(!ok&&!task.progress.cancelled)[task cancel];finish(ok,nil);
        });
    }];
}
- (BOOL)verifyVersion:(NSDictionary *)entry valid:(BOOL(^)(void))valid error:(NSError **)error{
    MinecraftResourceDownloadTask *task=[MinecraftResourceDownloadTask new];task.maxRetryCount=3;self.activeTask=task;
    NSObject *lock=[NSObject new];__block BOOL failed=NO;task.handleError=^{@synchronized(lock){failed=YES;}};
    if(!valid())return NO;[task downloadVersion:entry];NSDate *deadline=[NSDate dateWithTimeIntervalSinceNow:30*60];BOOL ok=NO;
    while(deadline.timeIntervalSinceNow>0&&valid()){
        @synchronized(lock){if(failed)break;}
        DownloadTaskItem *item=task.currentDownloadTaskItem;if(item&&(item.state==DownloadTaskStateCompleted||item.state==DownloadTaskStateFailed||item.state==DownloadTaskStateCancelled)){ok=item.state==DownloadTaskStateCompleted;break;}
        if(task.progress.cancelled)break;[NSThread sleepForTimeInterval:.35];
    }
    if(!ok&&task.currentDownloadTaskItem.state!=DownloadTaskStateCancelled)[task cancel];self.activeTask=nil;
    if(!ok&&error)*error=DriftCreateError(@"Minecraft files did not finish verification.");return ok&&valid();
}
- (void)createWithLoaderName:(NSString *)name version:(DriftCatalogRecord *)version choice:(DriftLoaderChoice *)choice controls:(NSDictionary*)controls completion:(void (^)(NSString *,NSError *))completion{
    name=[name stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];NSString *installed=choice.installedVersionIdentifier;
    PLProfiles *store=PLProfiles.current;NSString *root=DriftCreationRoot(),*path=store.profilePath.stringByResolvingSymlinksInPath;
    if(self.busy||!DriftCreationControlsValid(controls)||!installed.length||![choice.minecraft isEqual:version.identifier]||!root.length||!path.length||!DriftCreationNameValid(name)||store.profiles[name]||version.source!=DriftCatalogMinecraft){completion(nil,DriftCreateError(@"Choose a compatible loader and unused instance name."));return;}
    self.busy=YES;__weak typeof(self) weak=self;
    BOOL (^valid)(void)=^BOOL{return weak.busy&&[root isEqual:DriftCreationRoot()]&&[path isEqual:PLProfiles.current.profilePath.stringByResolvingSymlinksInPath]&&!PLProfiles.current.profiles[name];};
    [PLVersionManifest fetchWithCompletion:^(NSDictionary *manifest,NSError *fetchError){
        NSDictionary *entry=nil;for(NSDictionary*v in manifest[@"versions"])if([v[@"id"] isEqual:version.identifier]){entry=v;break;}
        if(!entry||!valid()){weak.busy=NO;completion(nil,fetchError?:DriftCreateError(@"The source Minecraft version or target changed."));return;}
        remoteVersionList=[manifest[@"versions"] mutableCopy];if([manifest[@"latest"] isKindOfClass:NSDictionary.class])setPrefObject(@"internal.latest_version",manifest[@"latest"]);
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
            NSError *failure=nil;NSFileManager *fm=NSFileManager.defaultManager;NSString *relative=[@"custom_gamedir" stringByAppendingPathComponent:NSUUID.UUID.UUIDString],*folder=[root stringByAppendingPathComponent:relative];
            BOOL created=valid()&&[fm createDirectoryAtPath:folder.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:&failure]&&![fm fileExistsAtPath:folder]&&[fm createDirectoryAtPath:folder withIntermediateDirectories:NO attributes:nil error:&failure];
            BOOL ok=created&&[weak verifyVersion:entry valid:valid error:&failure]&&[[DriftLiveLoader new] prepareChoice:choice root:root gameDirectory:folder valid:valid error:&failure]&&[weak verifyVersion:@{@"id":installed,@"type":@"custom"} valid:valid error:&failure];
            dispatch_async(dispatch_get_main_queue(),^{BOOL publish=ok&&valid()&&DriftCreationControlsValid(controls);weak.busy=NO;if(!publish){NSArray *remaining=created?[fm contentsOfDirectoryAtPath:folder error:nil]:nil;if(remaining&&!remaining.count)[fm removeItemAtPath:folder error:nil];completion(nil,failure?:DriftCreateError(@"Loader setup did not verify; no profile was published."));return;}
                NSMutableDictionary *profile=[@{@"name":name,@"lastVersionId":installed,@"gameDir":[@"./" stringByAppendingString:relative],@"versionIsolation":@"1",@"type":@"custom",@"created":[NSDate date].description} mutableCopy];
                [profile addEntriesFromDictionary:controls];
                NSError *saveError=nil;if(![PLProfiles.current insertNewProfile:profile withName:name error:&saveError]){completion(nil,saveError?:DriftCreateError(@"Could not save the new instance."));return;}
                [NSNotificationCenter.defaultCenter postNotificationName:@"ReloadProfileList" object:nil];completion(name,nil);
            });
        });
    }];
}
- (void)changeLoaderForProfile:(NSString*)identifier expected:(NSDictionary*)expected choice:(DriftLoaderChoice*)choice completion:(void(^)(NSError*))completion{
    PLProfiles*store=PLProfiles.current;NSString*root=DriftCreationRoot(),*path=store.profilePath.stringByResolvingSymlinksInPath,*raw=expected[@"lastVersionId"];
    NSString*concrete=[raw isEqual:@"latest-release"]?getPrefObject(@"internal.latest_version.release"):[raw isEqual:@"latest-snapshot"]?getPrefObject(@"internal.latest_version.snapshot"):raw;
    NSString*mc=PLParseVersionIdentity(concrete)[@"minecraft"],*installed=choice.installedVersionIdentifier,*oldDirectory=amePCLVersionGameDirAbsolute(expected,concrete).stringByResolvingSymlinksInPath;
    if(self.busy||!identifier.length||!root.length||!path.length||!installed.length||![choice.minecraft isEqual:mc]||![store.profiles[identifier] isEqual:expected]||!([oldDirectory isEqual:root]||[oldDirectory hasPrefix:[root stringByAppendingString:@"/"]])){completion(DriftCreateError(@"The exact instance or loader target changed."));return;}
    if([installed isEqual:raw]){completion(nil);return;}
    NSMutableDictionary*replacement=[expected mutableCopy];replacement[@"lastVersionId"]=installed;
    // Changing the id can alter implicit version isolation. Pin the exact
    // prior save/mod directory; no existing world or mod folder is moved.
    if(![amePCLVersionGameDirAbsolute(replacement,installed).stringByResolvingSymlinksInPath isEqual:oldDirectory]){if([oldDirectory isEqual:root]){replacement[@"gameDir"]=@".";replacement[@"versionIsolation"]=@"0";}else{replacement[@"gameDir"]=[@"./" stringByAppendingString:[oldDirectory substringFromIndex:root.length+1]];replacement[@"versionIsolation"]=@"1";}}
    if(![amePCLVersionGameDirAbsolute(replacement,installed).stringByResolvingSymlinksInPath isEqual:oldDirectory]){completion(DriftCreateError(@"Could not preserve this instance's file directory."));return;}
    self.busy=YES;__weak typeof(self)weak=self;
    BOOL(^valid)(void)=^BOOL{return weak.busy&&[root isEqual:DriftCreationRoot()]&&[path isEqual:PLProfiles.current.profilePath.stringByResolvingSymlinksInPath]&&[PLProfiles.current.profiles[identifier] isEqual:expected]&&[amePCLVersionGameDirAbsolute(expected,concrete).stringByResolvingSymlinksInPath isEqual:oldDirectory];};
    [PLVersionManifest fetchWithCompletion:^(NSDictionary*manifest,NSError*e){
        NSDictionary*entry=nil;for(NSDictionary*v in manifest[@"versions"])if([v[@"id"] isEqual:mc]){entry=v;break;}
        if(!entry||!valid()){weak.busy=NO;completion(e?:DriftCreateError(@"Minecraft base version unavailable or instance changed."));return;}
        remoteVersionList=[manifest[@"versions"] mutableCopy];if([manifest[@"latest"] isKindOfClass:NSDictionary.class])setPrefObject(@"internal.latest_version",manifest[@"latest"]);
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{NSError*failure=nil;NSFileManager*fm=NSFileManager.defaultManager;NSString*temp=[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
            BOOL created=[fm createDirectoryAtPath:temp withIntermediateDirectories:NO attributes:nil error:&failure];
            BOOL ok=created&&valid()&&[weak verifyVersion:entry valid:valid error:&failure]&&[[DriftLiveLoader new] prepareChoice:choice root:root gameDirectory:temp valid:valid error:&failure];
            if(ok&&![installed isEqual:mc])ok=[weak verifyVersion:@{@"id":installed,@"type":@"custom"} valid:valid error:&failure];
            if(created)[fm removeItemAtPath:temp error:nil];
            dispatch_async(dispatch_get_main_queue(),^{BOOL ready=ok&&valid();weak.busy=NO;if(!ready){completion(failure?:DriftCreateError(@"Loader verification failed. Your profile is unchanged."));return;}NSError*save=nil;if(![PLProfiles.current replaceProfileNamed:identifier expected:expected replacement:replacement newName:identifier error:&save]){completion(save?:DriftCreateError(@"Could not update instance; original settings remain."));return;}[NSNotificationCenter.defaultCenter postNotificationName:@"ReloadProfileList" object:nil];completion(nil);});
        });
    }];
}
- (void)parseLocalModpack:(NSURL *)url completion:(void (^)(NSDictionary *,NSError *))completion{
    if(self.busy||!url.isFileURL){completion(nil,DriftCreateError(NSLocalizedString(@"Choose a local modpack archive.",nil)));return;}
    self.busy=YES;self.reviewedRoot=DriftCreationRoot();self.reviewedStore=PLProfiles.current.profilePath.stringByResolvingSymlinksInPath;
    __weak typeof(self) weakSelf=self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        BOOL access=[url startAccessingSecurityScopedResource];NSString *extension=url.pathExtension.lowercaseString;
        NSString *dest=[NSTemporaryDirectory() stringByAppendingPathComponent:[NSUUID.UUID.UUIDString stringByAppendingPathExtension:[extension isEqual:@"mrpack"]?@"mrpack":@"zip"]];
        NSError *error=nil;BOOL copied=[NSFileManager.defaultManager copyItemAtURL:url toURL:[NSURL fileURLWithPath:dest] error:&error];if(access)[url stopAccessingSecurityScopedResource];
        if(!copied){dispatch_async(dispatch_get_main_queue(),^{weakSelf.busy=NO;completion(nil,error);});return;}
        dispatch_async(dispatch_get_main_queue(),^{[weakSelf parseCopiedArchive:dest completion:completion];});
    });
}
- (void)fetchModpack:(DriftCatalogRecord *)record release:(DriftAssetRelease *)release completion:(void (^)(NSDictionary *,NSError *))completion{
    if(self.busy||![record.category isEqual:@"modpack"]||![release matchesRecord:record]||!release.downloadURL.length){completion(nil,DriftCreateError(NSLocalizedString(@"The modpack file is invalid.",nil)));return;}
    self.busy=YES;self.reviewedRoot=DriftCreationRoot();self.reviewedStore=PLProfiles.current.profilePath.stringByResolvingSymlinksInPath;
    // .zip extension preserves archive fallback verification; parser detects
    // the contained manifest regardless of extension.
    NSString *dest=[NSTemporaryDirectory() stringByAppendingPathComponent:[NSUUID.UUID.UUIDString stringByAppendingPathExtension:@"zip"]];
    PLDownloadRequest *request=[PLDownloadRequest new];request.candidateURLs=[PLMirrorCenter candidateURLsForOriginalURL:[NSURL URLWithString:release.downloadURL] resourceType:PLMirrorResourceTypeAssetDownload];request.destinationPath=dest;request.expectedSHA1=release.fileSHA1;request.allowZipFallbackCheck=YES;
    DownloadTaskManager *manager=DownloadTaskManager.sharedManager;
    DownloadTaskItem *item=[manager registerTaskWithResourceType:DownloadTaskResourceTypeModpack resourceName:record.identifier displayName:[NSString stringWithFormat:NSLocalizedString(@"%@ archive",nil),record.title] downloadSource:record.source==DriftCatalogCurseForge?@"CurseForge":@"Modrinth" rawTask:nil supportsResume:YES iconURL:nil];
    request.taskIdentifier=item.taskId;__block int64_t received=0;__weak typeof(self) weakSelf=self;
    [manager setTaskWithId:item.taskId state:DownloadTaskStateDownloading];
    PLDownloadOperation *operation=[PLDownloadClient.sharedClient startRequest:request progress:^(int64_t delta,int64_t total){
        received=MAX(0,received+delta);[manager updateTaskWithId:item.taskId progress:total>0?MIN(1,(double)received/total):-1 totalBytes:total downloadedBytes:received];
    } speed:nil completion:^(BOOL ok,NSError *error){
        if(ok)[manager setTaskWithId:item.taskId completedWithError:nil];else if(error.code!=NSURLErrorCancelled)[manager setTaskWithId:item.taskId completedWithError:error];
        dispatch_async(dispatch_get_main_queue(),^{if(!ok){weakSelf.busy=NO;[NSFileManager.defaultManager removeItemAtPath:dest error:nil];completion(nil,error?:DriftCreateError(NSLocalizedString(@"Could not download the modpack.",nil)));return;}[weakSelf parseCopiedArchive:dest completion:completion];});
    }];item.rawTask=operation;
}
- (void)parseCopiedArchive:(NSString *)path completion:(void (^)(NSDictionary *,NSError *))completion{
    if(self.reviewedPath.length)[NSFileManager.defaultManager removeItemAtPath:self.reviewedPath error:nil];self.reviewedPath=path;self.reviewedInfo=nil;
    ModpackImportService *service=[ModpackImportService new];self.importService=service;__weak typeof(self) weakSelf=self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        NSError *error=nil;NSDictionary *info=[service parseModpackAtURL:[NSURL fileURLWithPath:path] error:&error];
        dispatch_async(dispatch_get_main_queue(),^{__strong typeof(weakSelf) s=weakSelf;if(!s)return;s.busy=NO;
            if(!info||![s.reviewedRoot isEqual:DriftCreationRoot()]||![s.reviewedStore isEqual:PLProfiles.current.profilePath.stringByResolvingSymlinksInPath]){
                [NSFileManager.defaultManager removeItemAtPath:path error:nil];s.reviewedPath=nil;completion(nil,error?:DriftCreateError(NSLocalizedString(@"Modpack could not be reviewed.",nil)));return;}
            s.reviewedInfo=info;completion(info,nil);
        });
    });
}
- (void)discardReviewedModpack{
    if(self.busy)return;
    if(self.reviewedPath.length)[NSFileManager.defaultManager removeItemAtPath:self.reviewedPath error:nil];
    self.reviewedPath=nil;self.reviewedInfo=nil;self.importService=nil;
}
- (void)importReviewedModpack:(NSDictionary *)info completion:(void (^)(NSError *))completion{
    if(self.busy||!self.reviewedInfo||![info isEqual:self.reviewedInfo]||![self.reviewedRoot isEqual:DriftCreationRoot()]||![self.reviewedStore isEqual:PLProfiles.current.profilePath.stringByResolvingSymlinksInPath]){completion(DriftCreateError(NSLocalizedString(@"The reviewed modpack or target changed. Review it again.",nil)));return;}
    self.busy=YES;ModpackImportService *service=self.importService;NSString *path=self.reviewedPath;__weak typeof(self) weakSelf=self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        NSError *error=nil;BOOL ok=[service importModpack:info progress:nil error:&error];
        [NSFileManager.defaultManager removeItemAtPath:path error:nil];
        dispatch_async(dispatch_get_main_queue(),^{__strong typeof(weakSelf) s=weakSelf;if(!s)return;s.busy=NO;s.reviewedInfo=nil;s.reviewedPath=nil;s.importService=nil;
            if(ok)[[NSNotificationCenter defaultCenter] postNotificationName:@"ReloadProfileList" object:nil];
            completion(ok?nil:error?:DriftCreateError(NSLocalizedString(@"Modpack import failed.",nil)));
        });
    });
}
@end
