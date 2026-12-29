#import "DriftLaunchCoordinator.h"
#import "authenticator/BaseAuthenticator.h"
#import "PLProfiles.h"
#import "PLVersionManifest.h"
#import "LauncherPreferences.h"
#import "MinecraftResourceDownloadTask.h"
#import "DownloadTaskManager.h"
#import "ALTServerConnection.h"
#import "ios_uikit_bridge.h"
#import "utils.h"
#import "JavaGUIViewController.h"
#import "external/UnzipKit/UZKArchive.h"
#import "external/UnzipKit/UZKFileInfo.h"
extern BOOL JVMUsedInProcess(void);
#include <math.h>
#include <unistd.h>

extern NSMutableArray<NSDictionary *> *remoteVersionList;
extern NSString *amePCLVersionGameDirAbsolute(NSDictionary *profile,NSString *concreteVersionId);

static NSString *DriftLaunchDirectory(void){const char *dir=getenv("POJAV_GAME_DIR");return dir?[@(dir) stringByResolvingSymlinksInPath]:nil;}
static BOOL DriftLaunchID(NSString *identifier){return [identifier isKindOfClass:NSString.class]&&identifier.length&&[identifier isEqual:identifier.lastPathComponent]&&![identifier isEqual:@"."]&&![identifier isEqual:@".."];}
static NSString *DriftLaunchConcrete(NSString *version){
    if([version isEqual:@"latest-release"])return getPrefObject(@"internal.latest_version.release");
    if([version isEqual:@"latest-snapshot"])return getPrefObject(@"internal.latest_version.snapshot");
    return version;
}
@interface DriftLaunchCoordinator ()
@property(nonatomic,weak) UIViewController *host;
@property(nonatomic,strong) MinecraftResourceDownloadTask *task;
@property(nonatomic) BOOL launchPreparing,launchDownloadVerified,launchHandoffPending,leftForGame,authRefreshing,cancelAfterAuthRefresh;
@property(nonatomic) NSUInteger attempt;
@property(nonatomic,readwrite) BOOL jarLaunch;
@property(nonatomic,copy,readwrite) NSString*jarFileName;
@property(nonatomic,copy) NSString*jarStage;
@property(nonatomic,copy) NSString *launchProfileName,*launchVersionId,*launchConcreteVersion,*launchAccountId,*launchGameDirectory,*launchProfileDirectory,*launchStore;
@property(nonatomic,readwrite) double progress;
@property(nonatomic,copy,readwrite) NSString *phase;
@property(nonatomic,strong) UIAlertController *jitPrompt;
@end

@implementation DriftLaunchCoordinator
- (instancetype)initWithHost:(UIViewController *)host{
    if((self=[super init])){_host=host;_phase=@"Ready";_progress=-1;[NSNotificationCenter.defaultCenter addObserver:self selector:@selector(downloadChanged:) name:DownloadTaskManagerDidUpdateTaskNotification object:nil];[NSNotificationCenter.defaultCenter addObserver:self selector:@selector(downloadChanged:) name:DownloadTaskManagerTaskCompletedNotification object:nil];}
    return self;
}
- (void)dealloc{[NSNotificationCenter.defaultCenter removeObserver:self];}
- (BOOL)isBusy{return self.launchPreparing;}
- (BOOL)verified{return self.launchDownloadVerified;}
- (NSString *)profileIdentifier{return self.launchProfileName;}
- (NSString *)versionIdentifier{return self.launchVersionId;}
- (NSString *)taskIdentifier{return self.task.currentDownloadTaskItem.taskId;}
+ (BOOL)jitReady{
    BOOL enabled=isJITEnabled(NO);if(!enabled&&AMEJailbreakNativeJITPathApplies())enabled=AMEJailbreakNativeJITReady();
    return enabled&&(!DeviceHasJITFlags(JIT_FLAG_FORCE_MIRRORED|JIT_FLAG_HAS_TXM)||JIT26IsLikelyDebuggerKeepAttached());
}
+ (NSString *)jitLabel{
    if([self jitReady])return NSLocalizedString(@"JIT ready",nil);
    if(isJITEnabled(NO))return NSLocalizedString(@"JIT requires reattachment",nil);
    return NSLocalizedString(@"JIT not ready",nil);
}
- (UIWindow *)ownedLauncherWindow{UIWindow *window=self.host.viewIfLoaded.window;return window.rootViewController==self.host?window:nil;}
- (UIViewController *)topPresenter{
    UIViewController *host=[self ownedLauncherWindow].rootViewController;while(host.presentedViewController)host=host.presentedViewController;return host;
}
- (void)updatePhase:(NSString *)phase{self.phase=phase;if(self.didChange)self.didChange();}
- (void)resetLaunchAttempt{
    self.attempt++;
    if(self.jitPrompt.presentingViewController&&!self.jitPrompt.isBeingDismissed)[self.jitPrompt dismissViewControllerAnimated:YES completion:nil];
    self.jitPrompt=nil;self.task=nil;
    if(self.jarStage.length&&!self.launchHandoffPending)[NSFileManager.defaultManager removeItemAtPath:self.jarStage error:nil];
    self.jarStage=nil;self.jarFileName=nil;self.jarLaunch=NO;self.authRefreshing=NO;self.cancelAfterAuthRefresh=NO;self.launchPreparing=NO;self.launchDownloadVerified=NO;self.launchHandoffPending=NO;self.leftForGame=NO;
    self.launchProfileName=nil;self.launchVersionId=nil;self.launchConcreteVersion=nil;self.launchAccountId=nil;self.launchGameDirectory=nil;self.launchProfileDirectory=nil;self.launchStore=nil;self.progress=-1;
    if([self ownedLauncherWindow]){AmeGameLandscapeLockExit();UIApplication.sharedApplication.idleTimerDisabled=NO;}
    [self updatePhase:NSLocalizedString(@"Ready",nil)];
}
- (void)fail:(NSString *)message{[self resetLaunchAttempt];if(self.didFail)self.didFail(message);}
- (void)cancel{
    if(!self.busy||self.launchHandoffPending)return;
    // A refresh may still save tokens into the same account. Keep other
    // account actions fenced until its existing terminal callback arrives.
    if(self.authRefreshing){self.cancelAfterAuthRefresh=YES;[self updatePhase:@"Finishing account check before canceling"];return;}
    MinecraftResourceDownloadTask *task=self.task;DownloadTaskItem *item=task.currentDownloadTaskItem;
    if(item.taskId.length)[DownloadTaskManager.sharedManager cancelTaskWithId:item.taskId];else [task cancel];
    [self resetLaunchAttempt];
}
- (void)hostDidDisappear{if(self.launchHandoffPending)self.leftForGame=YES;}
- (void)hostDidAppear{if(self.launchHandoffPending&&self.leftForGame)[self resetLaunchAttempt];else if(self.didChange)self.didChange();}
- (BOOL)launchSelectionIsCurrent{
    PLProfiles *store=PLProfiles.current;NSString *profile=store.selectedProfileName;NSDictionary *data=store.profiles[profile?:@""];
    BaseAuthenticator *auth=BaseAuthenticator.current;NSString *account=[auth.authData[@"accountId"] description];
    return [self ownedLauncherWindow]&&auth&&[store.profilePath isEqual:self.launchStore]&&[profile isEqual:self.launchProfileName]&&[data[@"lastVersionId"] isEqual:self.launchVersionId]&&
        [account isEqual:self.launchAccountId]&&[DriftLaunchDirectory() isEqual:self.launchGameDirectory]&&
        (!self.launchConcreteVersion||([DriftLaunchConcrete(self.launchVersionId) isEqual:self.launchConcreteVersion]&&[amePCLVersionGameDirAbsolute(data,self.launchConcreteVersion).stringByResolvingSymlinksInPath isEqual:self.launchProfileDirectory]));
}
- (void)launchSelectedProfile{
    if(self.busy||![self ownedLauncherWindow])return;if(JVMUsedInProcess()){if(self.didFail)self.didFail(@"Restart Air before launching again. The Java runtime has already been used in this process.");return;}PLProfiles *store=PLProfiles.current;
    NSString *profile=store.selectedProfileName;NSDictionary *data=store.profiles[profile?:@""];NSString *raw=data[@"lastVersionId"];
    if(!profile.length||!DriftLaunchID(raw)){if(self.didFail)self.didFail(NSLocalizedString(@"Choose a valid instance and version first.",nil));return;}
    BaseAuthenticator *auth=BaseAuthenticator.current;
    if(!auth){if(self.needsAccount)self.needsAccount(profile);return;}
    NSString *account=[auth.authData[@"accountId"] description],*directory=DriftLaunchDirectory();if(!account.length||!directory.length||!store.profilePath.length){if(self.didFail)self.didFail(NSLocalizedString(@"The account or game directory is unavailable.",nil));return;}
    self.launchProfileName=profile;self.launchVersionId=raw;self.launchStore=store.profilePath;self.launchAccountId=account;self.launchGameDirectory=directory;
    self.launchPreparing=YES;self.progress=-1;NSUInteger attempt=++self.attempt;AmeGameLandscapeLockEnter();UIApplication.sharedApplication.idleTimerDisabled=YES;
    if([auth isKindOfClass:MicrosoftAuthenticator.class]){
        self.authRefreshing=YES;[self updatePhase:@"Checking Microsoft account"];__weak typeof(self)weak=self;
        [auth refreshTokenWithCallback:^(id status,BOOL success){dispatch_async(dispatch_get_main_queue(),^{
            if(!weak.busy||weak.attempt!=attempt||!weak.authRefreshing)return;
            BOOL terminalDemo=success&&[status isKindOfClass:NSString.class]&&[status isEqual:@"DEMO"];
            if(success&&status&&!terminalDemo){if(!weak.cancelAfterAuthRefresh)[weak updatePhase:@"Checking Microsoft account"];return;}
            weak.authRefreshing=NO;if(weak.cancelAfterAuthRefresh){[weak resetLaunchAttempt];return;}
            if(!success){[weak fail:[status isKindOfClass:NSError.class]?[status localizedDescription]:[status isKindOfClass:NSString.class]?status:@"Microsoft account verification failed. Select the account and sign in again."];return;}
            if([BaseAuthenticator current]!=auth||![weak launchSelectionIsCurrent]){[weak fail:@"The selected account or instance changed. Launch again."];return;}
            [weak resolveVersionForAttempt:attempt profile:profile raw:raw directory:directory];
        });}];
        return;
    }
    [self resolveVersionForAttempt:attempt profile:profile raw:raw directory:directory];
}
- (void)resolveVersionForAttempt:(NSUInteger)attempt profile:(NSString*)profile raw:(NSString*)raw directory:(NSString*)directory{
    [self updatePhase:NSLocalizedString(@"Resolving version",nil)];__weak typeof(self) weak=self;
    [PLVersionManifest fetchWithCompletion:^(NSDictionary *manifest,NSError *error){
        if(!weak.busy||weak.attempt!=attempt)return;
        if(![weak launchSelectionIsCurrent]){[weak fail:NSLocalizedString(@"The selected account or instance changed. Launch again.",nil)];return;}
        NSArray *versions=[manifest[@"versions"] isKindOfClass:NSArray.class]?manifest[@"versions"]:nil;
        if(versions.count){remoteVersionList=[versions mutableCopy];NSDictionary *latest=manifest[@"latest"];if([latest isKindOfClass:NSDictionary.class])setPrefObject(@"internal.latest_version",latest);}
        NSString *version=DriftLaunchConcrete(raw);if(!DriftLaunchID(version)){[weak fail:error.localizedDescription?:NSLocalizedString(@"Could not resolve Minecraft version.",nil)];return;}
        NSDictionary *versionObject=nil;for(NSDictionary *candidate in remoteVersionList)if([candidate[@"id"] isEqual:version]){versionObject=candidate;break;}
        if(!versionObject){NSString *path=[directory stringByAppendingPathComponent:[NSString stringWithFormat:@"versions/%@/%@.json",version,version]];NSDictionary *attrs=[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];if([attrs[NSFileType] isEqual:NSFileTypeRegular])versionObject=@{@"id":version,@"type":@"custom"};}
        if(!versionObject){[weak fail:error.localizedDescription?:NSLocalizedString(@"Minecraft version is not available.",nil)];return;}
        weak.launchConcreteVersion=version;NSDictionary *current=PLProfiles.current.profiles[profile];weak.launchProfileDirectory=amePCLVersionGameDirAbsolute(current,version).stringByResolvingSymlinksInPath;
        if(![weak launchSelectionIsCurrent]){[weak fail:NSLocalizedString(@"Instance data changed during preparation.",nil)];return;}
        [weak startDownloadWithVersion:versionObject];
    }];
}
- (void)launchJarAtURL:(NSURL*)url{
    if(self.busy||![self ownedLauncherWindow])return;
    if(JVMUsedInProcess()){if(self.didFail)self.didFail(@"Restart Air before executing another JAR. Java can only start once per app process.");return;}
    if(!url.isFileURL||![url.pathExtension.lowercaseString isEqual:@"jar"]){if(self.didFail)self.didFail(@"Choose a local .jar file.");return;}
    self.jarLaunch=YES;self.jarFileName=url.lastPathComponent;self.launchPreparing=YES;self.progress=-1;NSUInteger attempt=++self.attempt;self.launchGameDirectory=DriftLaunchDirectory();[self updatePhase:@"Validating JAR"];
    NSString*stage=[NSTemporaryDirectory() stringByAppendingPathComponent:[@"drift-jar-" stringByAppendingString:NSUUID.UUID.UUIDString]];self.jarStage=stage;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        BOOL scoped=[url startAccessingSecurityScopedResource];NSFileManager*fm=NSFileManager.defaultManager;NSError*error=nil;NSDictionary*a=[fm attributesOfItemAtPath:url.path error:nil];NSString*copy=[stage stringByAppendingPathComponent:@"selected.jar"];NSString*failure=nil;
        if(![a[NSFileType] isEqual:NSFileTypeRegular]||![a[NSFileSize] unsignedLongLongValue]||[a[NSFileSize] unsignedLongLongValue]>256ULL*1024*1024||![fm createDirectoryAtPath:stage withIntermediateDirectories:NO attributes:nil error:&error]||![fm copyItemAtURL:url toURL:[NSURL fileURLWithPath:copy] error:&error])failure=error.localizedDescription?:@"Invalid or oversized JAR.";
        if(scoped)[url stopAccessingSecurityScopedResource];
        if(!failure){
            // Bound the two entries used by the existing Java GUI preflight.
            UZKArchive*archive=[[UZKArchive alloc]initWithPath:copy error:&error];NSArray<UZKFileInfo*>*entries=[archive listFileInfo:&error];NSMutableDictionary*info=[NSMutableDictionary dictionary];
            if(!entries||entries.count>100000)failure=@"Invalid or unusually large archive index.";
            else for(UZKFileInfo*entry in entries){if(!entry.filename.length||info[entry.filename]){failure=@"JAR has duplicate archive entries.";break;}info[entry.filename]=entry;}
            UZKFileInfo*manifest=info[@"META-INF/MANIFEST.MF"];if(!failure&&(!manifest||manifest.uncompressedSize>256*1024))failure=@"JAR manifest missing or too large.";
            if(!failure){NSData*d=[archive extractDataFromFile:manifest.filename error:&error];NSString*text=d?[[NSString alloc]initWithData:d encoding:NSUTF8StringEncoding]:nil;NSString*main=nil;
                for(NSString*line in [text componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet]){NSString*t=[line stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];if([t hasPrefix:@"Main-Class:"]){main=[[t substringFromIndex:11] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];break;}}
                if(!main.length||main.length>512||[main containsString:@"/"]||[main containsString:@"\\"]||[main containsString:@".."])failure=@"JAR has no valid runnable main class.";
                else{NSString*classPath=[[main stringByReplacingOccurrencesOfString:@"." withString:@"/"] stringByAppendingString:@".class"];UZKFileInfo*entry=info[classPath];if(!entry||entry.uncompressedSize<8||entry.uncompressedSize>8*1024*1024)failure=@"Main class missing or too large.";}
            }
        }
        dispatch_async(dispatch_get_main_queue(),^{
            if(!self.busy||self.attempt!=attempt||!self.jarLaunch){[fm removeItemAtPath:stage error:nil];return;}
            if(failure||![self ownedLauncherWindow]||![DriftLaunchDirectory() isEqual:self.launchGameDirectory]){[self fail:failure?:@"Launcher state changed."];return;}
            JavaGUIViewController*vc=[JavaGUIViewController new];vc.filepath=copy;[vc setHitEnterAfterWindowShown:NO];int java=vc.requiredJavaVersion;NSString*javaHome=java?getSelectedJavaHome(@"execute_jar",java):nil;
            if(!javaHome){[self fail:java?[NSString stringWithFormat:@"No compatible Java %d runtime selected for JAR execution.",java]:@"The JAR main class cannot be opened."];return;}
            self.launchVersionId=[NSString stringWithFormat:@"Java %d",java];self.launchDownloadVerified=YES;[self updatePhase:@"Checking Java and JIT"];
            __weak typeof(self)weak=self;[self invokeAfterJITEnabled:^{[weak presentVerifiedJar:vc attempt:attempt javaHome:javaHome minJava:java retries:30];}];
        });
    });
}
- (void)presentVerifiedJar:(JavaGUIViewController*)vc attempt:(NSUInteger)attempt javaHome:(NSString*)javaHome minJava:(int)minJava retries:(NSUInteger)retries{
    if(!self.busy||self.attempt!=attempt||!self.jarLaunch||self.launchHandoffPending)return;
    if(![self ownedLauncherWindow]||JVMUsedInProcess()||![DriftLaunchDirectory() isEqual:self.launchGameDirectory]||![getSelectedJavaHome(@"execute_jar",minJava) isEqual:javaHome]){[self fail:@"The Java runtime or launcher state changed."];return;}
    UIViewController*presenter=self.host;
    if(presenter.presentedViewController||presenter.transitionCoordinator||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){if(!retries){[self fail:@"Could not present the JAR window."];return;}dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC/4),dispatch_get_main_queue(),^{[self presentVerifiedJar:vc attempt:attempt javaHome:javaHome minJava:minJava retries:retries-1];});return;}
    self.launchHandoffPending=YES;[self updatePhase:@"Launching JAR"];vc.modalPresentationStyle=UIModalPresentationFullScreen;[presenter presentViewController:vc animated:YES completion:nil];
}
- (void)startDownloadWithVersion:(NSDictionary *)versionObject{
    MinecraftResourceDownloadTask *task=[MinecraftResourceDownloadTask new];self.task=task;self.progress=0;[self updatePhase:NSLocalizedString(@"Verifying Minecraft files",nil)];
    __weak typeof(self) weak=self;__weak MinecraftResourceDownloadTask *weakTask=task;
    task.handleError=^{dispatch_async(dispatch_get_main_queue(),^{if(weak.task==weakTask&&weak.busy&&!weak.verified)[weak fail:NSLocalizedString(@"Minecraft resource verification failed. Check Download Center for details.",nil)];});};
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT,0),^{if(weak.task==task)[task downloadVersion:versionObject];});
}
- (void)downloadChanged:(NSNotification *)notification{
    DownloadTaskItem *item=notification.userInfo[DownloadTaskManagerTaskKey];if(!self.task||item.rawTask!=self.task||self.verified)return;
    if(![self ownedLauncherWindow]||![self launchSelectionIsCurrent]){[self cancel];return;}
    if(item.state==DownloadTaskStateCancelled){[self resetLaunchAttempt];return;}
    if(item.state==DownloadTaskStateFailed){[self fail:item.errorInfo.localizedDescription?:NSLocalizedString(@"Minecraft download failed.",nil)];return;}
    if(isfinite(item.progress)&&item.progress>=0){self.progress=MIN(1,item.progress);if(self.didChange)self.didChange();}
    // Reaching 100% is not proof: only the exact task's published terminal success permits launch.
    if(item.state==DownloadTaskStateCompleted){self.launchDownloadVerified=YES;[self continueVerifiedLaunch];}
}
- (void)continueVerifiedLaunch{
    MinecraftResourceDownloadTask *task=self.task;NSDictionary *metadata=[task.metadata copy];
    if(!metadata||![self launchSelectionIsCurrent]){[self fail:NSLocalizedString(@"The verified instance or account changed. Launch again.",nil)];return;}
    __weak typeof(self) weak=self;
    [self invokeAfterJITEnabled:^{
        if(weak.task!=task||!weak.verified||weak.launchHandoffPending)return;UIWindow *window=[weak ownedLauncherWindow];
        if(!window||![weak launchSelectionIsCurrent]){[weak fail:NSLocalizedString(@"The selected account or instance changed. Launch again.",nil)];return;}
        NSMutableDictionary *profile=[PLProfiles.current.profiles[weak.launchProfileName] mutableCopy];
        if(profile){
            // Runtime reads renderer, graphics API, Java and memory from the selected profile. Do not rewrite global defaults.
            profile[@"lastPlayed"]=@(NSDate.date.timeIntervalSince1970);PLProfiles.current.profiles[weak.launchProfileName]=profile;[PLProfiles.current save];
        }
        weak.launchHandoffPending=YES;[weak updatePhase:NSLocalizedString(@"Launching Minecraft",nil)];if(weak.didHandoff)weak.didHandoff();UIKit_launchMinecraftSurfaceVC(window,metadata);
    }];
}

- (void)presentJITPrompt:(UIAlertController *)alert attemptsRemaining:(NSUInteger)attemptsRemaining recoverOnFailure:(BOOL)recoverOnFailure {
    if (self.jitPrompt != alert || ![self ownedLauncherWindow] || self.launchHandoffPending) return;
    UIViewController *host = [self topPresenter];
    if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive &&
        host.viewIfLoaded.window && !host.isBeingDismissed && !host.isBeingPresented &&
        !host.presentedViewController && ![host isKindOfClass:UIAlertController.class] &&
        !host.transitionCoordinator) {
        [host presentViewController:alert animated:YES completion:nil];
        return;
    }
    if (attemptsRemaining > 0) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self presentJITPrompt:alert attemptsRemaining:attemptsRemaining - 1 recoverOnFailure:recoverOnFailure];
        });
    } else if (recoverOnFailure) {
        self.jitPrompt = nil;
        if (self.launchPreparing || self.task) [self resetLaunchAttempt];
        else AmeGameLandscapeLockExit();
        NSLog(@"[JIT] Retry prompt unavailable; launch cancelled so the user can retry.");
    }
}

- (void)invokeAfterJITEnabled:(void(^)(void))handler {
    // ★ [JIT-FLOW] 原为 getEntitlementValue(@"jb.pmap_cs.custom_trust")：侧载模板
    //   预写了该 entitlement，导致【每个侧载包】都判成 TrollStore 机，被送进
    //   下面 apple-magnifier:// 那条 completionHandler:nil 的静默失败分支。
    //   改用 entitlement【且】磁盘标记的 isTrollStoreInstall()。
    BOOL hasTrollStoreJIT = isTrollStoreInstall();
    NSLog(@"[JIT-FLOW] [DriftLaunch] invokeAfterJITEnabled: isJITEnabled=%d trollstore=%d keepAttached=%d ppid=%d jb=%@",
          isJITEnabled(false), hasTrollStoreJIT, JIT26IsLikelyDebuggerKeepAttached(), getppid(), AMEJailbreakEnvSummary());

    // ★ [JB-ADAPT] 越狱环境：JIT 原生可用（无需调试器 attach，也不需要外部 JIT 工具）。
    //   先用**真能力自检**（本进程能否直接把匿名页置 RX；AMEJailbreakNativeJITReady 内部
    //   即 DeviceCanCreateRXMap）确认，就绪 ⇒ 直接启动，**不再等待/调起外部 JIT 工具**。
    //   不就绪 ⇒ 不加拦截，落回下方既有链路（TrollStore → 外部使能器 → stikjit://），
    //   不把"越狱但本 App 未开 JIT"的用户挡死。
    //   ⚠ 绝不因"检测到越狱"就放行：isJITEnabled 已不看 isJailbroken（[JB-ADAPT] 收紧）。
    if (!isJITEnabled(false) && AMEJailbreakNativeJITPathApplies()) {
        NSLog(@"[JB-ADAPT] [DriftLaunch] jailbreak env=%@ -- attempting native JIT (skipping external enabler)",
              AMEJailbreakEnvSummary());
        if (AMEJailbreakNativeJITReady()) {
            NSLog(@"[JB-ADAPT] [DriftLaunch] native JIT verified -- launching directly without any external JIT tool");
            handler();
            return;
        }
        NSLog(@"[JB-ADAPT] [DriftLaunch] native JIT not ready -- falling back to configured enabler path");
    }

    if (isJITEnabled(false)) {
        [ALTServerManager.sharedManager stopDiscovering];
        // TXM 机型（议题 #133）：CS_DEBUGGED 置位只证明"曾经启用过"，外部工具
        // 退出后调试器早已脱离（ppid=1、无 P_TRACED、无异常端口），此时直接启动
        // 会在 launchJVM 的 brk #0x69 上 EXC_BREAKPOINT 闪退。探针全无时先经
        // stikjit:// 把 UniversalJIT26 脚本重附加，等调试器真正存活再启动。
        if (DeviceHasJITFlags(JIT_FLAG_FORCE_MIRRORED | JIT_FLAG_HAS_TXM) &&
            !JIT26IsLikelyDebuggerKeepAttached() &&
            !getPrefBool(@"debug.jit26_script_disable")) {
            NSLog(@"[JIT] [DriftLaunch] CS_DEBUGGED set but no live JIT26 debugger (ppid=%d traced=%d exn=%d) -- re-attaching",
                  getppid(), JIT26DebuggerAttachedViaPtrace(), JIT26DebuggerViaExceptionPorts());
            [self jit_reattachJIT26ThenLaunch:handler];
            return;
        }
        // ★ [JIT-FLOW] #115/#129/#151：快路径（越狱 / dynamic-codesigning entitlement /
        //   粘滞 CS_DEBUGGED）是「能力声明」而非实测，直启会在 HotSpot 首个 brk #0x69
        //   处闪退/卡死（越狱环境 SIGBUS 亦常源于此）。Universal 设备上先做一次真能力
        //   自检（申请+写一小块 JIT 区）；不过就改走重挂（其等待也已改为已验证就绪）。
        if (DeviceNeedsDebugJITMapping() &&
            !getPrefBool(@"debug.jit26_script_disable") &&
            !AMEJITVerifyWritableJITRegion()) {
            NSLog(@"[JIT-FLOW] [DriftLaunch] isJITEnabled=1 but self-check failed (entitlement/jailbreak/sticky CS_DEBUGGED) -- re-attaching instead of launching");
            [self jit_reattachJIT26ThenLaunch:handler];
            return;
        }
        // ★ [JIT-FLOW] 三态可见化：isJITEnabled=1 但探针全灭 ⇒ CS_DEBUGGED 粘滞。
        if (!JIT26IsLikelyDebuggerKeepAttached()) {
            NSLog(@"[JIT-FLOW] [DriftLaunch] WARNING: isJITEnabled=1 but no live JIT26 debugger (ppid=%d traced=%d exn=%d); launch may hit brk #0x69",
                  getppid(), JIT26DebuggerAttachedViaPtrace(), JIT26DebuggerViaExceptionPorts());
        }
        NSLog(@"[JIT] [DriftLaunch] JIT enabled with live JIT26 debugger, launching directly");
        handler();
        return;
    } else if (hasTrollStoreJIT) {
        // ★ [JIT-FLOW] 原为 completionHandler:nil：apple-magnifier:// 无人处理
        //   （未装 TrollStore/StikDebug，或 TrollStore 未启用 URL Scheme）时
        //   iOS 静默失败，UI 却照样弹「正在等待」⇒ 用户白等一整个超时窗口。
        //   现在拿 urlOK 并在失败时给明确提示。
        NSURL *jitURL = [NSURL URLWithString:[NSString stringWithFormat:@"apple-magnifier://enable-jit?bundle-id=%@", NSBundle.mainBundle.bundleIdentifier]];
        [UIApplication.sharedApplication openURL:jitURL options:@{} completionHandler:^(BOOL urlOK) {
            NSLog(@"[JIT-FLOW] [DriftLaunch] openURL apple-magnifier:// (TrollStore) -> %d", urlOK);
            if (!urlOK) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    showDialog(localize(@"Error", nil), @"apple-magnifier:// 无响应（TrollStore / StikDebug 未处理该 URL Scheme？）。请在 TrollStore 设置里启用 URL Scheme，或改用其它 JIT 开启方式。\napple-magnifier:// was not handled (TrollStore URL Scheme disabled?). Enable it in TrollStore settings, or use another JIT enabler.");
                });
            }
        }];
    } else if (getPrefBool(@"debug.debug_skip_wait_jit")) {
        NSLog(@"Debug option skipped waiting for JIT. Java might not work.");
        handler();
        return;
    } else if (AMEJITConfiguredExternalEnablerIsActive()) {
        // ★ [JIT-ADAPT] 用户在设置里显式选了“非 stikjit”的 JIT 获取方式
        //   (StikDebug(stikdebug://)/StosDebug/JitStreamer/SideJITServer/SideStore/
        //    TrollStore/AltStore/Sideloadly/越狱/manual)。原 UI 路径完全忽略该偏好、
        //   永远走 stikjit:// ⇒ 只装了这些工具的用户“点了没反应”。这里按偏好调起或引导；
        //   判定「已开」仍只认下方统一的可验证自检(AMEJITWaitReadyVerified → 真拿可写 JIT 区)。
        AMEJITEnablerActionResult jitAdaptAct = AMEJITOpenConfiguredExternalEnabler();
        NSLog(@"[JIT-ADAPT] [DriftLaunch] configured enabler=%@ action=%ld",
              AMEJITConfiguredEnablerKey(), (long)jitAdaptAct);
        if (jitAdaptAct == AMEJITEnablerActionResultMissingTool) {
            // 工具没装 / URL 无人处理 ⇒ 立刻给可辨识提示 + 安装建议，并走既有「重试/取消」
            // 出路（取消时的方向与交互恢复同超时路径），不再白等一整个超时窗口。
            showDialog(localize(@"jit.wait.abort.title", nil),
                       [NSString stringWithFormat:localize(@"jit.wait.missing.tool", nil),
                        AMEJITConfiguredEnablerDisplayName() ?: AMEJITConfiguredEnablerKey()]);
            [self jit_showTimeoutRetryAlert:handler];
            return;
        }
        // Opened / Manual ⇒ 落到下方统一「可验证等待 + 超时重试」；外部-attach 类
        // (AltStore/Sideloadly/SideJITServer/越狱/manual)顺带给一次「怎么做」的引导。
        NSString *jitAdaptGuideKey = AMEJITConfiguredEnablerGuidanceKey();
        if (jitAdaptGuideKey.length > 0) {
            showDialog(localize(@"jit.guide.title", nil), localize(jitAdaptGuideKey, nil));
        }
    } else if (@available(iOS 17.4, *)) {
        NSString *scriptDataString = @"";
        if (DeviceNeedsDebugJITMapping()) {
            NSData *scriptData = [NSData dataWithContentsOfFile:[NSBundle.mainBundle.bundlePath stringByAppendingPathComponent:@"UniversalJIT26.js"]];
            scriptDataString = [@"&script-data=" stringByAppendingString:[scriptData base64EncodedStringWithOptions:0]];
        }
        [UIApplication.sharedApplication openURL:[NSURL URLWithString:[NSString stringWithFormat:@"stikjit://enable-jit?bundle-id=%@&pid=%d%@", NSBundle.mainBundle.bundleIdentifier, getpid(), scriptDataString]] options:@{} completionHandler:^(BOOL urlOK) {
            NSLog(@"[JIT] [DriftLaunch] openURL stikjit:// -> %d", urlOK);
            if (!urlOK) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    showDialog(localize(@"Error", nil), @"stikjit:// 无响应（未安装 StikDebug？）。请安装 StikDebug 后重试，或换用其它 JIT 开启方式。\nstikjit:// was not handled (StikDebug not installed?). Install StikDebug and retry.");
                });
            }
        }];
    } else {
        // Assuming 16.7-17.3.1. SideStore still lacks this URL scheme at the time of writing, so it only jumps to SideStore.
        [UIApplication.sharedApplication openURL:[NSURL URLWithString:[NSString stringWithFormat:@"sidestore://sidejit-enable?pid=%d", getpid()]] options:@{} completionHandler:nil];
    }

    [self updatePhase:localize(@"i18n_str_436", nil)];

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:localize(@"i18n_str_437", nil)
                                                                   message:hasTrollStoreJIT ? localize(@"i18n_str_2054", nil) : localize(@"i18n_str_439", nil)
                                                            preferredStyle:UIAlertControllerStyleAlert];
    self.jitPrompt = alert;
    [self presentJITPrompt:alert attemptsRemaining:20 recoverOnFailure:NO];

    // 后台任务断言：stikjit:// 会把 App 切后台，无断言时 iOS 立即挂起进程，
    // 等待循环被冻结、用户只能看到无限转圈。
    __block UIBackgroundTaskIdentifier jit_bgt = [UIApplication.sharedApplication beginBackgroundTaskWithName:@"jit-wait" expirationHandler:^{}];

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        // 有界等待 120s + 心跳日志，超时走重试弹窗（替代裸 while 死循环）。
        // ★ [JIT-FLOW] 等待条件由裸 isJITEnabled(false)（CS_DEBUGGED 粘滞 ⇒ attach
        //   即 <2s 假阳性）改为 AMEJITWaitReadyVerified()：Universal 路径下必须真的
        //   发 brk #0x69 拿到可写 JIT 区才算就绪，独立于外部工具的「完成」提示。
        BOOL ok = ame169_waitForJITCondition(^{ return AMEJITWaitReadyVerified(); }, 120.0, @"JIT-FLOW verify");
        // 自愈式派发：后台被楔死的主队列上续接块可能丢失，三道防线兜底。
        ame185_dispatchToMainSelfHealing(^{
            if (jit_bgt != UIBackgroundTaskInvalid) {
                [UIApplication.sharedApplication endBackgroundTask:jit_bgt];
                jit_bgt = UIBackgroundTaskInvalid;
            }
            if (self.jitPrompt != alert || ![self ownedLauncherWindow]) return;
            if (ok) {
                NSLog(@"[JIT-FLOW] [DriftLaunch] verified before launch (writable JIT region=%p)",
                      AMEJITVerifiedRegionPtr());
                // 后台态 dismiss 的 completion 可能悬空，completion:nil + 直接执行。
                self.jitPrompt = nil;
                if (alert.presentingViewController) [alert dismissViewControllerAnimated:YES completion:nil];
                // 等待成功不等于能安全启动：TXM 上调试器可能在等待期间再次脱离，
                // 存活性复查不过就重挂。
                if (DeviceHasJITFlags(JIT_FLAG_FORCE_MIRRORED | JIT_FLAG_HAS_TXM) &&
                    !JIT26IsLikelyDebuggerKeepAttached() &&
                    !getPrefBool(@"debug.jit26_script_disable")) {
                    NSLog(@"[JIT] [DriftLaunch] wait satisfied but JIT26 debugger is gone -- re-attaching before launch");
                    [self jit_reattachJIT26ThenLaunch:handler];
                } else {
                    handler();
                }
            } else {
                // ★ [JIT-FLOW] 外部工具（如 StikDebug）可能已弹自己的「jit complete」，
                //   但我们独立自检（brk #0x69 -> 可写 JIT 区）未过 ⇒ 明确告知，
                //   绝不静默继续启动（否则就是黑屏/闪退）。
                NSLog(@"[JIT-FLOW] [DriftLaunch] stikdebug reported complete but self-check failed (brk #0x69 not serviced) -- NOT launching");
                self.jitPrompt = nil;
                if (alert.presentingViewController) [alert dismissViewControllerAnimated:YES completion:nil];
                [self jit_showTimeoutRetryAlert:handler];
            }
        }, @"Drift native main wait");
    });
}

// JIT26 调试器重挂统一助手：stikjit://（附 UniversalJIT26.js）+ 前台等待 +
// 后台断言 + 有界等调试器存活，超时走重试弹窗。
- (void)jit_reattachJIT26ThenLaunch:(void(^)(void))handler {
    [self updatePhase:localize(@"i18n_str_436", nil)];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:localize(@"i18n_str_437", nil)
                                                                   message:localize(@"i18n_str_439", nil)
                                                            preferredStyle:UIAlertControllerStyleAlert];
    self.jitPrompt = alert;
    [self presentJITPrompt:alert attemptsRemaining:20 recoverOnFailure:NO];

    __block UIBackgroundTaskIdentifier jit_bgt = [UIApplication.sharedApplication beginBackgroundTaskWithName:@"jit26-reattach" expirationHandler:^{}];

    void (^fireURL)(void) = ^{
        if (self.jitPrompt != alert || ![self ownedLauncherWindow]) return;
        NSString *scriptDataString = @"";
        NSData *scriptData = [NSData dataWithContentsOfFile:[NSBundle.mainBundle.bundlePath stringByAppendingPathComponent:@"UniversalJIT26.js"]];
        if (scriptData) {
            scriptDataString = [@"&script-data=" stringByAppendingString:[scriptData base64EncodedStringWithOptions:0]];
        }
        [UIApplication.sharedApplication openURL:[NSURL URLWithString:[NSString stringWithFormat:@"stikjit://enable-jit?bundle-id=%@&pid=%d%@", NSBundle.mainBundle.bundleIdentifier, getpid(), scriptDataString]] options:@{} completionHandler:^(BOOL urlOK) {
            NSLog(@"[JIT] [DriftLaunch] re-attach stikjit:// -> %d (script=%lu bytes)", urlOK, (unsigned long)scriptData.length);
        }];
    };

    if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive) {
        // 后台态 openURL 无效：先等回前台再拉起（一次性监听 + 10s 兜底）。
        __block id obs = nil;
        obs = [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
            [[NSNotificationCenter defaultCenter] removeObserver:obs];
            obs = nil;
            fireURL();
        }];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (obs) {
                [[NSNotificationCenter defaultCenter] removeObserver:obs];
                obs = nil;
                fireURL();
            }
        });
    } else {
        fireURL();
    }

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        // 等调试器真正存活（探针），绝不用 CS_DEBUGGED（早已置位，会抢跑进首个 brk）。
        BOOL ok = ame169_waitForJITCondition(^{ return AMEJITWaitReadyVerified(); }, 120.0, @"JIT26 debugger attach");
        ame185_dispatchToMainSelfHealing(^{
            if (jit_bgt != UIBackgroundTaskInvalid) {
                [UIApplication.sharedApplication endBackgroundTask:jit_bgt];
                jit_bgt = UIBackgroundTaskInvalid;
            }
            if (self.jitPrompt != alert || ![self ownedLauncherWindow]) return;
            self.jitPrompt = nil;
            if (alert.presentingViewController) [alert dismissViewControllerAnimated:YES completion:nil];
            if (ok) {
                if (handler) handler();
            } else {
                [self jit_showTimeoutRetryAlert:handler];
            }
        }, @"Drift native reattach wait");
    });
}

// JIT 等待超时后的出路弹窗：重试 = 重走一轮 invokeAfterJITEnabled；
// 取消 = 回到启动器，用户可手动附加调试器后重试。
- (void)jit_showTimeoutRetryAlert:(void(^)(void))handler {
    NSLog(@"[JIT] [DriftLaunch] JIT wait timed out, showing retry alert");
    UIAlertController *retry = [UIAlertController alertControllerWithTitle:localize(@"i18n_str_437", nil)
                                                                   message:localize(@"jit.timeout_retry_msg", nil)
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [retry addAction:[UIAlertAction actionWithTitle:localize(@"resman.common.cancel", nil) style:UIAlertActionStyleCancel handler:^(UIAlertAction * _Nonnull action) {
        // ★ [GAME-LANDSCAPE] 用户取消启动 ⇒ 立刻恢复启动器方向（与 Enter 成对；防"启动失败/取消后仍被锁横屏"）
        if (self.launchPreparing || self.task) [self resetLaunchAttempt];
        else AmeGameLandscapeLockExit();
    }]];
    [retry addAction:[UIAlertAction actionWithTitle:localize(@"jit.retry", nil) style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        self.jitPrompt = nil;
        [self invokeAfterJITEnabled:handler];
    }]];
    if (UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPad) {
        retry.popoverPresentationController.sourceView = self.host.view;
        retry.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.host.view.bounds), CGRectGetMidY(self.host.view.bounds), 0, 0);
    }
    self.jitPrompt = retry;
    [self presentJITPrompt:retry attemptsRemaining:20 recoverOnFailure:YES];
}


@end
