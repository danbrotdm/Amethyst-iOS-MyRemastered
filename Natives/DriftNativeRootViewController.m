#import "DriftNativeRootViewController.h"
#import "Drift/DriftRouteStack.h"
#import "Drift/DriftHomeView.h"
#import "Drift/DriftInstancesViewController.h"
#import "Drift/DriftLaunchProgressViewController.h"
#import "Drift/DriftAppearance.h"
#import "IconLoader.h"
#import "Drift/DriftAvatarCropViewController.h"
#import "Drift/DriftTouchCanvasViewController.h"
#import "DriftLiveProfileLibrary.h"
#import "DriftLiveCatalog.h"
#import "DriftLiveInstanceCreation.h"
#import "DriftLiveLoader.h"
#import "DriftLiveAssetInstaller.h"
#import "PLVersionIdentity.h"
#import "installer/modpack/ModrinthAPI.h"
#import "installer/ForgeProcessorExecutor.h"
#import "DriftLiveSettings.h"
#import "DriftLiveAccounts.h"
#import "DriftLiveAI.h"
#import "DriftLiveResources.h"
#import "DriftLiveProfileConfig.h"
#import "DriftLiveInstanceStorage.h"
#import "DriftLiveFeed.h"
#import "DriftLiveSpecialSettings.h"
#import "DriftLiveServers.h"
#import "DriftLiveMultiplayer.h"
#import "DriftLiveDirectories.h"
#import "DriftLaunchCoordinator.h"
#import "authenticator/BaseAuthenticator.h"
#import "PLProfiles.h"
#import "PLVersionManifest.h"
extern NSMutableArray<NSDictionary *> *remoteVersionList;
#import "AvatarManager.h"
#import "BackgroundManager.h"
#import "LauncherPreferences.h"
#import "VersionDataMigration.h"
extern NSString *amePCLVersionGameDirAbsolute(NSDictionary *,NSString *);
#import "AMEGlassStyle.h"
#import "utils.h"
#import "Drift/DriftSettingsSchema.h"
#import "Drift/DriftFeedViewController.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <PhotosUI/PhotosUI.h>
extern BOOL AmeGameLandscapeLockActive(void);

static NSString *DriftRootDirectory(void){const char *p=getenv("POJAV_GAME_DIR");return p?[@(p) stringByResolvingSymlinksInPath]:@"";}
@interface DriftRootActionsPage : UIViewController
- (instancetype)initWithDark:(BOOL)dark title:(NSString *)title subtitle:(NSString *)subtitle actions:(NSArray<NSDictionary *> *)actions back:(dispatch_block_t)back;
@end
@implementation DriftRootActionsPage
- (instancetype)initWithDark:(BOOL)dark title:(NSString *)title subtitle:(NSString *)subtitle actions:(NSArray<NSDictionary *> *)actions back:(dispatch_block_t)back{
    if((self=[super initWithNibName:nil bundle:nil])){
        UIView *root=[UIView new];root.backgroundColor=UIColor.clearColor;self.view=root;
        UIScrollView *scroll=[UIScrollView new];scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;scroll.translatesAutoresizingMaskIntoConstraints=NO;[root addSubview:scroll];
        UIStackView *body=[UIStackView new];body.axis=UILayoutConstraintAxisVertical;body.spacing=10;body.translatesAutoresizingMaskIntoConstraints=NO;[scroll addSubview:body];
        UILabel *header=[UILabel new];header.text=title;header.font=[UIFont systemFontOfSize:25 weight:UIFontWeightBold];header.textColor=DriftColor(DriftText,dark,NO);header.numberOfLines=0;
        UIButton *returnButton=[UIButton buttonWithType:UIButtonTypeSystem];[returnButton setTitle:@"Back" forState:UIControlStateNormal];[returnButton setTitleColor:DriftColor(DriftAccent,dark,NO) forState:UIControlStateNormal];DriftApplyActionGlyph(returnButton,@"back",15,NO);[returnButton.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[returnButton addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){if(back)back();}] forControlEvents:UIControlEventTouchUpInside];
        UIStackView *top=[[UIStackView alloc]initWithArrangedSubviews:@[returnButton,header]];top.axis=UILayoutConstraintAxisHorizontal;top.spacing=10;[returnButton setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[body addArrangedSubview:top];
        UILabel *detail=[UILabel new];detail.text=subtitle;detail.font=[UIFont systemFontOfSize:14];detail.textColor=DriftColor(DriftMuted,dark,NO);detail.numberOfLines=0;if(subtitle.length)[body addArrangedSubview:detail];
        for(NSDictionary *entry in actions){UIButton *button=[UIButton buttonWithType:UIButtonTypeSystem];[button setTitle:entry[@"title"] forState:UIControlStateNormal];[button setTitleColor:DriftColor(DriftText,dark,NO) forState:UIControlStateNormal];[button setImage:DriftActionGlyph(entry[@"icon"]?:@"settings",19) forState:UIControlStateNormal];button.tintColor=DriftColor(DriftAccent,dark,NO);button.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeading;button.titleLabel.font=[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];button.titleLabel.adjustsFontSizeToFitWidth=YES;button.titleLabel.minimumScaleFactor=.75;button.contentEdgeInsets=UIEdgeInsetsMake(10,14,10,14);button.imageEdgeInsets=UIEdgeInsetsMake(0,0,0,8);button.backgroundColor=DriftColor(DriftSurface,dark,NO);button.layer.cornerRadius=18;[button.heightAnchor constraintGreaterThanOrEqualToConstant:58].active=YES;dispatch_block_t action=entry[@"action"];[button addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){if(action)action();}] forControlEvents:UIControlEventTouchUpInside];[body addArrangedSubview:button];}
        [NSLayoutConstraint activateConstraints:@[[scroll.leadingAnchor constraintEqualToAnchor:root.leadingAnchor],[scroll.trailingAnchor constraintEqualToAnchor:root.trailingAnchor],[scroll.topAnchor constraintEqualToAnchor:root.topAnchor],[scroll.bottomAnchor constraintEqualToAnchor:root.bottomAnchor],[body.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor],[body.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor],[body.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],[body.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-10],[body.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor]]];
    }return self;
}
@end
@interface DriftNativeRootViewController ()<UIDocumentPickerDelegate,PHPickerViewControllerDelegate,UIAdaptivePresentationControllerDelegate>
@property(nonatomic) BOOL themeDark,themeLiquid,profileActionBusy,appearanceRebuildQueued;
@property(nonatomic,copy) NSString*displayedWallpaperPath;
@property(nonatomic,strong) UIImage*displayedWallpaper;
@property(nonatomic,strong) DriftRouteStack *routes;
@property(nonatomic,strong) UIViewController *homeController;
@property(nonatomic,strong) DriftHomeView *home;
@property(nonatomic,strong) DriftInstancesViewController *instances;
@property(nonatomic,strong) DriftDownloadTabViewController *downloads;
@property(nonatomic,strong) DriftAIViewController *ai;
@property(nonatomic,strong) DriftSettingsViewController *settings;
@property(nonatomic,strong) DriftAccountsViewController *accountPage;
@property(nonatomic,strong) DriftLaunchProgressViewController *launchPage;
@property(nonatomic,strong) DriftLiveProfileLibrary *profileService;
@property(nonatomic,strong) DriftLiveCatalog *catalogService;
@property(nonatomic,strong) DriftLiveInstanceCreation *creationService;
@property(nonatomic,strong) DriftLiveSettings *settingsService;
@property(nonatomic,strong) DriftLiveAccounts *accountService;
@property(nonatomic,strong) DriftLiveAI *aiService;
@property(nonatomic,strong) DriftLiveResources *resourceService;
@property(nonatomic,strong) DriftLiveProfileConfig *profileConfig;
@property(nonatomic,strong) DriftLiveInstanceStorage *storageService;
@property(nonatomic,strong) DriftLiveSpecialSettings *specialSettings,*homeSpecialSettings;
@property(nonatomic,strong) DriftLiveServers *serverService;
@property(nonatomic,strong) DriftLiveMultiplayer *multiplayerService;
@property(nonatomic,strong) DriftLiveDirectories *directoriesService;
@property(nonatomic,strong) DriftLaunchCoordinator *launch;
@property(nonatomic,copy) NSString *pendingProfile,*pendingVersion,*pendingStore,*pendingDirectory,*avatarIdentity;
@property(nonatomic,strong) UIImage *avatar;
@property(nonatomic,strong) UIDocumentPickerViewController *modpackPicker,*avatarFilePicker,*jarPicker;
@property(nonatomic,strong) PHPickerViewController *avatarPhotoPicker;
@property(nonatomic,strong) DriftAvatarCropViewController *avatarCrop;
@property(nonatomic,copy) NSString *avatarEditID,*avatarEditToken,*avatarRequestToken;

@end
@implementation DriftNativeRootViewController
- (instancetype)init{
    NSString *theme=getPrefObject(@"general.ui_theme");BOOL dark=[theme isEqual:@"dark"]||(![theme isEqual:@"light"]&&UITraitCollection.currentTraitCollection.userInterfaceStyle!=UIUserInterfaceStyleLight);
    BOOL liquid=AMEGlassStyleUsesLiquidGlass();
    DriftConfigurePalette(getPrefObject(@"general.accent_color"),getPrefObject(@"general.text_color"),getPrefObject(@"general.card_color"),AMEGlassStyleHandDrawnOverlayEnabled());
    if((self=[super initWithTitles:@[@"Home",@"Downloads",@"AI",@"Instances",@"Settings"] liquid:liquid dark:dark])){
        _themeDark=dark;_themeLiquid=liquid;_profileService=[DriftLiveProfileLibrary new];_catalogService=[DriftLiveCatalog new];_creationService=[DriftLiveInstanceCreation new];_settingsService=[DriftLiveSettings new];_accountService=[DriftLiveAccounts new];_aiService=[DriftLiveAI new];_launch=[[DriftLaunchCoordinator alloc]initWithHost:self];
        _homeController=[UIViewController new];_home=[[DriftHomeView alloc]initWithLiquid:liquid];_homeController.view=_home;_downloads=[_catalogService makeDownloadTabWithDark:dark liquid:liquid];_ai=[_aiService makeAIWithDark:dark liquid:liquid];_instances=[[DriftInstancesViewController alloc]initWithDark:dark picker:NO];_settings=[_settingsService makeSettingsWithDark:dark];
        _routes=[[DriftRouteStack alloc]initWithShell:self roots:@[_homeController,_downloads,_ai,_instances,_settings]];
        [self bindRoutes];
    }return self;
}
- (void)viewDidLoad{
    [super viewDidLoad];for(NSString *name in @[@"SelectedProfileChanged",@"ReloadProfileList",@"UpdateAccountInfo",UIApplicationDidBecomeActiveNotification])[NSNotificationCenter.defaultCenter addObserver:self selector:@selector(storeChanged:) name:name object:nil];
    for(NSString*name in @[@"LauncherAppearanceChanged",@"UIThemeChanged",AMEGlassStyleChangedNotification])[NSNotificationCenter.defaultCenter addObserver:self selector:@selector(scheduleAppearance:) name:name object:nil];
    [self refreshWallpaper];DriftSetVersionArtworkManifest(remoteVersionList?:@[]);[self refresh];__weak typeof(self) weak=self;
    for(NSString *type in @[@"release",@"snapshot"]){
        [IconLoader loadIconForImageView:nil URL:DriftMinecraftArtworkURL(type) placeholder:nil fallback:nil targetSize:CGSizeMake(40,40) options:IconLoaderOptionsNoMirror completion:^(UIImage *image){
            if(!image)return;DriftSetMinecraftArtwork(type,image);if(weak&&!weak.busy)[weak refresh];
        }];
    }
    [PLVersionManifest fetchWithCompletion:^(NSDictionary *manifest,NSError *error){if(!weak||weak.launch.busy)return;if([manifest[@"versions"] isKindOfClass:NSArray.class]){remoteVersionList=[manifest[@"versions"] mutableCopy];DriftSetVersionArtworkManifest(remoteVersionList);setPrefObject(@"internal.latest_version",manifest[@"latest"]);[weak refresh];}}];
}
- (void)dealloc{[NSNotificationCenter.defaultCenter removeObserver:self];}
- (void)viewDidAppear:(BOOL)animated{[super viewDidAppear:animated];[self.launch hostDidAppear];[self refresh];if(self.appearanceRebuildQueued)[self scheduleAppearance:nil];}
- (void)viewDidDisappear:(BOOL)animated{[super viewDidDisappear:animated];[self.launch hostDidDisappear];}
- (UIInterfaceOrientationMask)supportedInterfaceOrientations{return AmeGameLandscapeLockActive()?UIInterfaceOrientationMaskLandscape:UIInterfaceOrientationMaskAllButUpsideDown;}
- (BOOL)busy{return self.launch.busy||self.accountService.busy||self.creationService.busy||self.aiService.busy||self.resourceService.busy||self.profileConfig.busy||self.storageService.busy||self.profileActionBusy||self.specialSettings.busy||self.homeSpecialSettings.busy||self.avatarEditToken.length;}
- (void)bindRoutes{
    __weak typeof(self) weak=self;
    self.canSelectTab=^BOOL(NSInteger index){UIViewController*control=[weak.routes topOfTab:4];if([control isKindOfClass:DriftTouchCanvasViewController.class]&&[(DriftTouchCanvasViewController*)control hasUnsavedChanges]&&index!=4){[weak alert:@"Save or discard your control layout edits before switching tabs."];return NO;}if(weak.accountService.busy||weak.avatarEditToken.length)return index==0;if(weak.homeSpecialSettings.busy)return index==0||index==1;if(weak.specialSettings.busy)return index==4||index==1;if(weak.resourceService.busy||weak.profileConfig.busy||weak.storageService.busy||weak.profileActionBusy)return index==3;if(weak.launch.busy)return index==0||index==1;return YES;};
    self.didSelectTab=^(NSInteger index){[weak refresh];if(weak.appearanceRebuildQueued&&!weak.busy)[weak scheduleAppearance:nil];if(weak.launch.busy&&index==1)[weak.downloads showDownloadCenter];if(weak.launchPage&&!weak.launch.busy&&index==0&&[weak.routes topOfTab:0]==weak.launchPage){weak.launchPage=nil;[weak.routes popTab:0];}};
    self.home.didAct=^(DriftHomeAction action,NSString *identifier){[weak homeAction:action identifier:identifier];};
    self.instances.didAct=^(DriftInstanceAction action,NSString *identifier,NSString *route){[weak instanceAction:action identifier:identifier route:route];};
    self.downloads.canLeaveCenter=^BOOL{return !weak.launch.busy;};
    self.downloads.didOpenRecord=^(DriftCatalogRecord *record){if(!weak.busy)[weak showCreate:record];};
    self.downloads.didOpenRoute=^(NSString *route){if([route isEqual:@"modpack-import"]&&!weak.busy)[weak pickModpack];};
    self.downloads.didRequestNewInstance=^(DriftCatalogRecord *record,DriftAssetRelease *release){if(!weak.busy)[weak reviewRemote:record release:release];};
    self.aiService.openSafety=^{[weak showSettings:@"ai-settings"];};
    self.settingsService.didOpenRoute=^(NSString *route,NSDictionary *field){[weak specialSetting:route field:field];};
    NSError *(^write)(NSDictionary *,id)=self.settings.writeValue;
    self.settings.writeValue=^NSError *(NSDictionary *field,id value){if(weak.busy)return [NSError errorWithDomain:@"DriftRoot" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Wait until the current operation finishes."}];return write?write(field,value):nil;};
    self.accountService.didChange=^{[weak accountChanged];};self.accountService.didReturn=^{[weak cancelPendingLaunch];[weak.routes popTab:0];[weak refresh];};
    self.accountService.avatarAction=^(NSString *identifier,NSString *action){[weak editAvatar:identifier action:action];};
    self.launch.didChange=^{[weak launchChanged];};self.launch.didFail=^(NSString *message){[weak alert:message];};self.launch.needsAccount=^(NSString *identifier){[weak requireAccountForLaunch:identifier];};
}
- (void)storeChanged:(NSNotification *)note{dispatch_block_t work=^{[self refresh];if([note.name isEqual:UIApplicationDidBecomeActiveNotification]){[self refreshWallpaper];if(self.appearanceRebuildQueued)[self scheduleAppearance:nil];}};if(NSThread.isMainThread)work();else dispatch_async(dispatch_get_main_queue(),work);}
- (void)refreshWallpaper{
    BackgroundManager*m=BackgroundManager.sharedManager;NSString*path=m.currentBackgroundPath;
    BOOL exists=path.length&&[[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil][NSFileType] isEqual:NSFileTypeRegular];
    if(![self.displayedWallpaperPath?:@"" isEqual:path?:@""]){self.displayedWallpaperPath=path;self.displayedWallpaper=exists&&m.currentType==BackgroundTypeImage?[UIImage imageWithContentsOfFile:path]:nil;}
    NSURL*videoURL=exists&&m.currentType==BackgroundTypeVideo?[NSURL fileURLWithPath:path]:nil;
    [self applyCustomBackground:exists?self.displayedWallpaper:nil videoURL:videoURL opacity:m.uiOpacity blur:m.uiEffect==BackgroundUIEffectBlur?m.blurIntensity:0];
    if(m.globalBackgroundContainer)[m removeGlobalBackground]; // the native shell owns the only active background
}
- (void)scheduleAppearance:(NSNotification*)note{
    self.appearanceRebuildQueued=YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.35*NSEC_PER_SEC)),dispatch_get_main_queue(),^{if(!self.appearanceRebuildQueued||self.busy||self.presentedViewController)return;UIViewController*control=[self.routes topOfTab:4];if([control isKindOfClass:DriftTouchCanvasViewController.class]&&[(DriftTouchCanvasViewController*)control hasUnsavedChanges])return;[self rebuildAppearance];});
}
- (void)rebuildAppearance{
    if(self.busy||self.presentedViewController)return;self.appearanceRebuildQueued=NO;NSInteger selected=self.selectedIndex;NSString*route=self.settings.currentRoute;
    NSString*theme=getPrefObject(@"general.ui_theme");BOOL dark=[theme isEqual:@"dark"]||(![theme isEqual:@"light"]&&UIScreen.mainScreen.traitCollection.userInterfaceStyle!=UIUserInterfaceStyleLight);BOOL liquid=AMEGlassStyleUsesLiquidGlass();
    DriftConfigurePalette(getPrefObject(@"general.accent_color"),getPrefObject(@"general.text_color"),getPrefObject(@"general.card_color"),AMEGlassStyleHandDrawnOverlayEnabled());
    self.themeDark=dark;self.themeLiquid=liquid;self.didSelectTab=nil;
    self.specialSettings=nil;self.homeSpecialSettings=nil;self.accountPage=nil;self.resourceService=nil;self.profileConfig=nil;self.storageService=nil;
    self.homeController=[UIViewController new];self.home=[[DriftHomeView alloc]initWithLiquid:liquid];self.homeController.view=self.home;
    self.downloads=[self.catalogService makeDownloadTabWithDark:dark liquid:liquid];self.ai=[self.aiService makeAIWithDark:dark liquid:liquid];self.instances=[[DriftInstancesViewController alloc]initWithDark:dark picker:NO];self.settings=[self.settingsService makeSettingsWithDark:dark];
    self.routes=[[DriftRouteStack alloc]initWithShell:self roots:@[self.homeController,self.downloads,self.ai,self.instances,self.settings]];
    [self applyLiquid:liquid dark:dark];[self bindRoutes];if(route.length)[self.settings showSettingsRoute:route];[self selectDestination:selected];[self refreshWallpaper];[self refresh];
}
- (void)refresh{
    if(!self.profileService)return;DriftProfileLibrary *library=[self.profileService snapshot];[self.instances applyLibrary:library];DriftHomeState *state=[DriftHomeState new];
    BaseAuthenticator *auth=self.accountService.busy?nil:BaseAuthenticator.current;state.launchEnabled=!self.busy;state.launchTitle=self.launch.busy?NSLocalizedString(@"Preparing…",nil):auth?NSLocalizedString(@"Play",nil):NSLocalizedString(@"Sign in & play",nil);state.jitReady=[DriftLaunchCoordinator jitReady];state.jitTitle=[DriftLaunchCoordinator jitLabel];[library populateHomeState:state];
    NSString *identifier=[auth.authData[@"accountId"] description],*username=auth.authData[@"username"];
    if(username.length)state.avatarInitials=[[username substringToIndex:MIN(2,username.length)] uppercaseString];else state.avatarInitials=@"";
    if(!self.accountService.busy&&![identifier?:@"" isEqual:self.avatarIdentity?:@""]){self.avatarIdentity=identifier;NSString *token=NSUUID.UUID.UUIDString;self.avatarRequestToken=token;self.avatar=identifier.length?[[AvatarManager sharedManager] avatarForAccount:identifier]:nil;if(auth&&identifier.length&&!self.avatar){__weak typeof(self) weak=self;[[AvatarManager sharedManager] loadArtworkForAccount:auth.authData includeBody:NO completion:^(UIImage *avatar,UIImage *body){if([weak.avatarIdentity isEqual:identifier]&&[weak.avatarRequestToken isEqual:token]){weak.avatar=avatar;[weak refresh];}}];}}
    state.avatar=self.avatar;[self.home applyState:state];
}
- (void)homeAction:(DriftHomeAction)action identifier:(NSString *)identifier{
    if(action==DriftHomeLaunch){if(!self.busy)[self.launch launchSelectedProfile];return;}
    if(self.busy)return;
    switch(action){
        case DriftHomeAccount:[self showAccounts];break;
        case DriftHomeChooseProfile:[self pickProfile];break;
        case DriftHomeManage:[self.routes resetTab:3];break;
        case DriftHomeChooseRecent:[self.profileService selectIdentifier:identifier];[self refresh];break;
        case DriftHomeJIT:[self showJIT];break;
        case DriftHomeTools:[self showTools];break;
        default:break;
    }
}
- (void)pickProfile{
    DriftInstancesViewController *picker=[[DriftInstancesViewController alloc]initWithDark:self.themeDark picker:YES];[picker applyLibrary:[self.profileService snapshot]];
    __weak typeof(self) weak=self;picker.didAct=^(DriftInstanceAction action,NSString *identifier,NSString *route){if(action==DriftInstanceSelect&&!weak.busy){[weak.profileService selectIdentifier:identifier];[weak.routes popTab:0];[weak refresh];}else if(action==DriftInstanceBack)[weak.routes popTab:0];};[self.routes push:picker tab:0];
}
- (void)showAccounts{if(!self.accountPage)self.accountPage=[self.accountService makeAccountsWithDark:self.themeDark];else [self.accountService refreshAccounts];if([self.routes topOfTab:0]==self.accountPage)[self selectDestination:0];else [self.routes push:self.accountPage tab:0];}
- (void)requireAccountForLaunch:(NSString *)identifier{self.pendingProfile=identifier;self.pendingVersion=PLProfiles.current.profiles[identifier][@"lastVersionId"];self.pendingStore=PLProfiles.current.profilePath;self.pendingDirectory=DriftRootDirectory();[self showAccounts];}
- (void)cancelPendingLaunch{self.pendingProfile=nil;self.pendingVersion=nil;self.pendingStore=nil;self.pendingDirectory=nil;}
- (void)accountChanged{
    [self refresh];if(self.accountService.busy||!self.pendingProfile.length||!BaseAuthenticator.current)return;
    BOOL matches=[PLProfiles.current.selectedProfileName isEqual:self.pendingProfile]&&[PLProfiles.current.profiles[self.pendingProfile][@"lastVersionId"] isEqual:self.pendingVersion]&&[PLProfiles.current.profilePath isEqual:self.pendingStore]&&[DriftRootDirectory() isEqual:self.pendingDirectory];[self cancelPendingLaunch];[self.routes resetTab:0];if(matches)[self.launch launchSelectedProfile];else [self alert:@"The selected instance changed. Tap Play again."];
}
- (void)launchChanged{
    if(self.launch.busy){
        if(!self.launchPage){self.launchPage=[[DriftLaunchProgressViewController alloc]initWithDark:self.themeDark];self.launchPage.jarMode=self.launch.jarLaunch;__weak typeof(self) weak=self;self.launchPage.didCancel=^{[weak.launch cancel];};self.launchPage.didOpenTransfers=^{[weak showTransfers];};[self.routes push:self.launchPage tab:0];}
        DriftInstanceSummary *p=[[self.profileService snapshot] profileWithIdentifier:self.launch.profileIdentifier];[self.launchPage applyProfile:self.launch.jarLaunch?self.launch.jarFileName:p.name?:@"" version:self.launch.versionIdentifier?:@"" phase:self.launch.phase progress:self.launch.progress verified:self.launch.verified jitReady:[DriftLaunchCoordinator jitReady] cancellable:![@[NSLocalizedString(@"Launching Minecraft",nil),@"Launching JAR"] containsObject:self.launch.phase]];
    }else if(self.launchPage&&self.selectedIndex==0&&[self.routes topOfTab:0]==self.launchPage){self.launchPage=nil;[self.routes popTab:0];}
    [self refresh];
}
- (void)showTransfers{[self.routes resetTab:1];[self.downloads showDownloadCenter];}
- (void)showNativeDownloadDetailWithTaskId:(NSString *)taskId{if(self.launch.busy&&[taskId isEqual:self.launch.taskIdentifier])return;if(self.accountService.busy)return;[self showTransfers];[self.downloads showTransferIdentifier:taskId];}
- (void)instanceAction:(DriftInstanceAction)action identifier:(NSString *)identifier route:(NSString *)route{
    if(self.busy)return;switch(action){
        case DriftInstanceCreate:[self showCreate:nil];break;
        case DriftInstanceSelect:[self.profileService selectIdentifier:identifier];[self refresh];break;
        case DriftInstancePlay:if([self.profileService selectIdentifier:identifier]){[self.routes resetTab:0];[self.launch launchSelectedProfile];}break;
        case DriftInstanceOpenRoute:[self openInstanceRoute:route identifier:identifier];break;
        case DriftInstanceBack:[self.routes resetTab:0];break;
    }
}
- (void)openInstanceRoute:(NSString *)route identifier:(NSString *)identifier{
    if([route isEqual:@"components"]){[self showComponents:identifier];return;}
    if([route isEqual:@"server-settings"]){[self showServerSettings:identifier];return;}
    if([route isEqual:@"servers"]){[self showServers:identifier tab:3];return;}
    if([route isEqual:@"instance-actions"]){[self showInstanceActions:identifier];return;}
    if([@[@"files",@"modpack-export"] containsObject:route]){
        DriftLiveInstanceStorage*service=[DriftLiveInstanceStorage new];DriftProfileConfigViewController*page=[service pageForProfile:identifier export:[route isEqual:@"modpack-export"] dark:self.themeDark];if(!page){[self alert:@"The exact instance directory is unavailable."];return;}
        self.storageService=service;__weak typeof(self) weak=self;service.canMutate=^BOOL{return !weak.launch.busy&&!weak.creationService.busy&&!weak.accountService.busy&&!weak.aiService.busy&&!weak.resourceService.busy&&!weak.profileConfig.busy;};
        service.didReturn=^{weak.storageService=nil;[weak.routes popTab:3];[weak refresh];};[self.routes push:page tab:3];return;
    }
    NSDictionary *kinds=@{@"manage-mods":@"mod",@"manage-shaders":@"shader",@"manage-resources":@"resourcepack",@"manage-data":@"datapack",@"manage-worlds":@"world"};
    NSString *kind=kinds[route];if(!kind){
        DriftLiveProfileConfig *service=[DriftLiveProfileConfig new];DriftProfileConfigViewController *editor=[service editorForProfile:identifier route:route dark:self.themeDark];
        if(!editor){[self unbound:route];return;}self.profileConfig=service;__weak typeof(self) weak=self;
        service.canEdit=^BOOL{return !weak.launch.busy&&!weak.creationService.busy&&!weak.accountService.busy&&!weak.aiService.busy&&!weak.resourceService.busy;};
        service.didChange=^(NSString *key){[weak refresh];[weak.instances showProfileIdentifier:key];};
        service.didOpenSettings=^(NSString *setting){if([setting isEqual:@"isolation-wizard"]){[weak showIsolationWizardFromTab:3];}else if([setting isEqual:@"game-directory"]){[weak showSettings:@"settings-data"];[weak showGameDirectories];}else [weak showSettings:setting];};
        editor.didReturn=^{weak.profileConfig=nil;[weak.routes popTab:3];[weak refresh];};[self.routes push:editor tab:3];return;
    }
    DriftLiveResources *service=[DriftLiveResources new];DriftResourceManagerViewController *page=[service managerForProfile:identifier kind:kind dark:self.themeDark];
    if(!page){[self alert:@"The selected instance or resource directory is unavailable."];return;}
    self.resourceService=service;__weak typeof(self) weak=self;service.canMutate=^BOOL{return !weak.launch.busy&&!weak.creationService.busy&&!weak.accountService.busy&&!weak.aiService.busy;};
    page.didBrowse=^{[weak.routes resetTab:1];[weak.downloads showCategory:kind preferredProfile:identifier];};
    page.didReturn=^{weak.resourceService=nil;[weak.routes popTab:3];[weak refresh];};[self.routes push:page tab:3];
}
- (void)showComponents:(NSString*)identifier{
    NSDictionary*p=[PLProfiles.current.profiles[identifier] copy];if(!p)return;__weak typeof(self)weak=self;
    DriftRootActionsPage*page=[[DriftRootActionsPage alloc]initWithDark:self.themeDark title:@"Components" subtitle:p[@"name"]?:identifier actions:@[@{@"title":@"Fabric API",@"icon":@"download",@"action":^{[weak openFabricAPI:identifier expected:p];}},@{@"title":@"OptiFine",@"icon":@"download",@"action":^{[weak chooseComponentLoader:identifier expected:p initial:@"optifine"];}},@{@"title":@"Mod loader",@"icon":@"cube",@"action":^{[weak chooseComponentLoader:identifier expected:p initial:nil];}}] back:^{[weak.routes popTab:3];}];[self.routes push:page tab:3];
}
- (void)openFabricAPI:(NSString*)identifier expected:(NSDictionary*)profile{
    if(self.busy||![PLProfiles.current.profiles[identifier] isEqual:profile])return;NSString*root=DriftRootDirectory(),*store=PLProfiles.current.profilePath;UIViewController*route=[self.routes topOfTab:3];self.profileActionBusy=YES;[self refresh];__weak typeof(self)weak=self;
    [ModrinthAPI.sharedInstance searchModWithFilters:@{@"projectType":@"mod",@"query":@"Fabric API",@"limit":@30,@"offset":@0} completion:^(NSArray*records,NSError*e){dispatch_async(dispatch_get_main_queue(),^{if(!weak)return;weak.profileActionBusy=NO;[weak refresh];if([weak.routes topOfTab:3]!=route||![DriftRootDirectory() isEqual:root]||![PLProfiles.current.profilePath isEqual:store]||![PLProfiles.current.profiles[identifier] isEqual:profile])return;DriftCatalogRecord*record=nil;for(NSDictionary*raw in records){DriftCatalogRecord*r=[DriftCatalogRecord project:raw requestedSource:DriftCatalogModrinth];if([r.identifier isEqual:@"P7dR8mSH"]&&[r.category isEqual:@"mod"]){record=r;break;}}if(!record){[weak alert:e.localizedDescription?:@"Could not find the verified Fabric API project."];return;}
        DriftAssetDetailViewController*detail=[[DriftLiveAssetInstaller new] detailForRecord:record dark:weak.themeDark];detail.preferredProfileIdentifier=identifier;detail.requiredProfileIdentifier=identifier;detail.didRequestBack=^{[weak.routes popTab:3];};detail.didOpenTransfers=^{[weak showTransfers];};[weak.routes push:detail tab:3];
    });}];
}
- (void)chooseComponentLoader:(NSString*)identifier expected:(NSDictionary*)profile initial:(NSString*)kind{
    if(self.busy||![PLProfiles.current.profiles[identifier] isEqual:profile])return;NSString*raw=profile[@"lastVersionId"];NSString*concrete=[raw isEqual:@"latest-release"]?getPrefObject(@"internal.latest_version.release"):[raw isEqual:@"latest-snapshot"]?getPrefObject(@"internal.latest_version.snapshot"):raw;NSString*mc=PLParseVersionIdentity(concrete)[@"minecraft"];if(!mc.length){[self alert:@"Minecraft base version unavailable."];return;}
    DriftLoaderPickerViewController*picker=[[DriftLiveLoader new] pickerForMinecraft:mc dark:self.themeDark];picker.initialKind=kind;__weak typeof(self)weak=self;picker.didReturn=^{[weak.routes popTab:3];};picker.didChoose=^(DriftLoaderChoice*choice){if(weak.busy)return;UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Change instance loader?" message:[NSString stringWithFormat:@"Install %@ for Minecraft %@ and update %@ only after verification. Existing game files, mods and saves remain in the same directory. Mods for a different loader may not be compatible.",choice.label,choice.minecraft,profile[@"name"]?:identifier] preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Install and change" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[weak showTransfers];[weak.creationService changeLoaderForProfile:identifier expected:profile choice:choice completion:^(NSError*e){[weak refresh];[weak.routes resetTab:3];[weak.instances showProfileIdentifier:identifier];if(e)[weak alert:e.localizedDescription];else if([ForgeProcessorExecutor jvmUsedThisProcess])[weak alert:@"Loader installed. Restart Air before launching."];else [weak alert:@"Loader verified and instance updated."]; }];[weak refresh];}]];[weak presentViewController:a animated:YES completion:nil];};[self.routes push:picker tab:3];
}
- (void)showServerSettings:(NSString*)identifier{
    NSDictionary*p=PLProfiles.current.profiles[identifier];if(!p)return;__weak typeof(self)weak=self;DriftRootActionsPage*page=[[DriftRootActionsPage alloc]initWithDark:self.themeDark title:@"Servers" subtitle:p[@"name"]?:identifier actions:@[@{@"title":@"Server list",@"icon":@"globe",@"action":^{[weak showServers:identifier tab:3];}},@{@"title":@"Automatically join a server",@"icon":@"play",@"action":^{[weak openInstanceRoute:@"profile-autojoin" identifier:identifier];}},@{@"title":@"Multiplayer / LAN",@"icon":@"wifi",@"action":^{[weak showMultiplayer:3 identifier:identifier];}}] back:^{[weak.routes popTab:3];}];[self.routes push:page tab:3];
}
- (void)showMultiplayer:(NSInteger)tab identifier:(NSString*)identifier{
    if(self.busy)return;DriftLiveMultiplayer*service=[DriftLiveMultiplayer new];self.multiplayerService=service;BaseAuthenticator*auth=BaseAuthenticator.current;DriftProfileConfigViewController*page=[service pageWithPlayer:auth.authData[@"username"] dark:self.themeDark];__weak typeof(self)weak=self;
    service.didReturn=^{[weak.routes popTab:tab];weak.multiplayerService=nil;};service.didOpenServers=^{[weak showServers:identifier tab:tab];};[self.routes push:page tab:tab];
}
- (void)showServers:(NSString*)identifier tab:(NSInteger)tab{
    if(self.busy)return;DriftLiveServers*service=[DriftLiveServers new];DriftProfileConfigViewController*page=[service pageForProfile:identifier dark:self.themeDark];if(!page){[self alert:@"The instance directory or server file is unavailable."];return;}self.serverService=service;__weak typeof(self)weak=self;
    service.canEdit=^BOOL{return weak&&!weak.busy;};service.didChange=^{[weak refresh];};service.didReturn=^{[weak.routes popTab:tab];weak.serverService=nil;};service.didOpenDetail=^(UIViewController*p){[weak.routes push:p tab:tab];};service.didReturnDetail=^{[weak.routes popTab:tab];};[self.routes push:page tab:tab];
}
- (void)showInstanceActions:(NSString *)identifier{
    NSDictionary *profile=[PLProfiles.current.profiles[identifier] copy];if(!profile)return;
    NSString *store=PLProfiles.current.profilePath,*root=DriftRootDirectory();__weak typeof(self) weak=self;
    BOOL (^current)(void)=^BOOL{return [PLProfiles.current.profilePath isEqual:store]&&[DriftRootDirectory() isEqual:root]&&[PLProfiles.current.profiles[identifier] isEqual:profile];};
    UIAlertController*a=[UIAlertController alertControllerWithTitle:profile[@"name"]?:identifier message:@"Instance actions" preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Rename instance" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){if(current())[weak openInstanceRoute:@"profile-version" identifier:identifier];}]];
    [a addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Instance artwork",nil) style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){
        if(!current()||weak.busy)return;
        UIAlertController *picker=[UIAlertController alertControllerWithTitle:NSLocalizedString(@"Instance artwork",nil) message:NSLocalizedString(@"Choose an icon. Your game directory, version and files stay unchanged.",nil) preferredStyle:UIAlertControllerStyleAlert];
        NSArray *choices=@[@[@"default",@"Use default artwork"],@[@"grass",@"Grass block"],@[@"fabric",@"Fabric"],@[@"forge",@"Forge"],@[@"blue",@"Crystal"],@[@"amber",@"Sun"],@[@"purple",@"Adventure"]];
        for(NSArray *choice in choices){
            [picker addAction:[UIAlertAction actionWithTitle:NSLocalizedString(choice[1],nil) style:UIAlertActionStyleDefault handler:^(UIAlertAction *y){
                if(!current()||weak.busy)return;NSMutableDictionary *updated=[profile mutableCopy];
                if([choice[0] isEqual:@"default"])[updated removeObjectForKey:@"driftArtwork"];else updated[@"driftArtwork"]=choice[0];
                NSError *error=nil;if(![PLProfiles.current replaceProfileNamed:identifier expected:profile replacement:updated newName:identifier error:&error]){[weak alert:error.localizedDescription?:@"Could not save artwork."];return;}
                [weak refresh];[weak.instances showProfileIdentifier:identifier];
            }]];
        }
        [picker addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel",nil) style:UIAlertActionStyleCancel handler:nil]];[weak presentViewController:picker animated:YES completion:nil];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Duplicate instance…" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){if(current())[weak duplicateProfile:identifier expected:profile store:store root:root];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Delete instance…" style:UIAlertActionStyleDestructive handler:^(UIAlertAction*x){if(!current())return;UIAlertController*confirm=[UIAlertController alertControllerWithTitle:@"Remove instance?" message:@"Remove this profile from Air. Its existing files and world saves will remain on disk." preferredStyle:UIAlertControllerStyleAlert];[confirm addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[confirm addAction:[UIAlertAction actionWithTitle:@"Remove profile" style:UIAlertActionStyleDestructive handler:^(UIAlertAction*y){if(!current()||weak.busy)return;NSError*e=nil;if(![PLProfiles.current removeProfileNamed:identifier expected:profile error:&e]){[weak alert:e.localizedDescription];return;}[weak refresh];[weak.routes resetTab:3];[weak.instances showProfileIdentifier:PLProfiles.current.selectedProfileName];}]];[weak presentViewController:confirm animated:YES completion:nil];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)duplicateProfile:(NSString *)identifier expected:(NSDictionary *)profile store:(NSString*)store root:(NSString*)root{
    UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Duplicate instance" message:@"Create an independent instance with its own directory. Copy game data (mods, configurations, worlds, packs and server list), or start with only the same launcher settings." preferredStyle:UIAlertControllerStyleAlert];[a addTextFieldWithConfigurationHandler:^(UITextField*f){f.text=[NSString stringWithFormat:@"%@ copy",profile[@"name"]?:identifier];}];__weak typeof(self) weak=self;
    __weak UIAlertController*weakAlert=a;void(^duplicate)(BOOL)=^(BOOL copyData){NSString*name=[weakAlert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];[weak createDuplicate:name profile:profile identifier:identifier store:store root:root copyData:copyData];};
    [a addAction:[UIAlertAction actionWithTitle:@"Settings only" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){duplicate(NO);}]];[a addAction:[UIAlertAction actionWithTitle:@"Copy game data" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){duplicate(YES);}]];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)createDuplicate:(NSString*)name profile:(NSDictionary*)profile identifier:(NSString*)identifier store:(NSString*)store root:(NSString*)root copyData:(BOOL)copyData{
    BOOL(^valid)(void)=^BOOL{return [PLProfiles.current.profilePath isEqual:store]&&[DriftRootDirectory() isEqual:root]&&[PLProfiles.current.profiles[identifier] isEqual:profile]&&!PLProfiles.current.profiles[name];};
    if(self.busy||!name.length||name.length>100||!root.length||!valid()){[self alert:@"The instance changed or the new name is unavailable."];return;}
    NSString*source=amePCLVersionGameDirAbsolute(profile,nil).stringByResolvingSymlinksInPath;
    if(copyData&&(!source.length||(![source isEqual:root]&&![source hasPrefix:[root stringByAppendingString:@"/"]])||![[NSFileManager.defaultManager attributesOfItemAtPath:source error:nil][NSFileType] isEqual:NSFileTypeDirectory])){[self alert:@"The source directory is outside the active game root."];return;}
    self.profileActionBusy=YES;[self refresh];
    NSString*relative=[@"custom_gamedir" stringByAppendingPathComponent:NSUUID.UUID.UUIDString],*target=[root stringByAppendingPathComponent:relative];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        NSFileManager*fm=NSFileManager.defaultManager;NSError*error=nil;
        BOOL created=![fm fileExistsAtPath:target]&&[target.stringByResolvingSymlinksInPath isEqual:target]&&[fm createDirectoryAtPath:target withIntermediateDirectories:YES attributes:nil error:&error],ok=created;
        if(ok&&copyData){
            NSArray*names=@[@"mods",@"config",@"defaultconfigs",@"saves",@"resourcepacks",@"shaderpacks",@"datapacks",@"kubejs",@"scripts",@"localization",@"patchouli_books",@"options.txt",@"optionsof.txt",@"optionsshaders.txt",@"hotbar.nbt",@"servers.dat",@"servers.dat_old"];
            // Copy only explicit game-data paths. Never clone the launcher root or its account/settings stores.
            for(NSString*entry in names){NSString*p=[source stringByAppendingPathComponent:entry];if(![fm fileExistsAtPath:p])continue;if(![p.stringByResolvingSymlinksInPath isEqual:p]){ok=NO;break;}NSDirectoryEnumerator*enumerator=[fm enumeratorAtPath:p];for(NSString*child in enumerator){NSString*file=[p stringByAppendingPathComponent:child];if(![file.stringByResolvingSymlinksInPath isEqual:file]){ok=NO;break;}}if(!ok)break;if(![fm copyItemAtPath:p toPath:[target stringByAppendingPathComponent:entry] error:&error]){ok=NO;break;}}
        }
        dispatch_async(dispatch_get_main_queue(),^{self.profileActionBusy=NO;
            if(!ok||!valid()){[self refresh];[self alert:error.localizedDescription?:@"The copy failed or the original instance changed. Nothing was published; original files remain intact."];return;}
            NSMutableDictionary*copy=[profile mutableCopy];copy[@"name"]=name;copy[@"gameDir"]=[@"./" stringByAppendingString:relative];copy[@"versionIsolation"]=@"1";copy[@"created"]=[NSDate date].description;[copy removeObjectForKey:@"lastPlayed"];
            NSError*saveError=nil;if(![PLProfiles.current insertNewProfile:copy withName:name error:&saveError]){[self refresh];[self alert:saveError.localizedDescription?:@"The copied files were retained but the profile was not published."];return;}[self refresh];[self.routes resetTab:3];[self.instances showProfileIdentifier:name];
        });
    });
}
- (void)showCreate:(DriftCatalogRecord *)record{
    DriftCreateInstanceViewController *vc=[self.creationService createControllerWithDark:self.themeDark version:record];__weak typeof(self) weak=self;
    vc.didRequestBack=^{if(!weak.creationService.busy)[weak.routes popTab:3];};
    __weak DriftCreateInstanceViewController *weakCreate=vc;vc.didRequestLoader=^(DriftCatalogRecord *r){if(!r.identifier.length){[weak alert:@"Choose the Minecraft version first."];return;}DriftLoaderPickerViewController *picker=[weak.creationService loaderPickerForVersion:r dark:weak.themeDark];picker.didReturn=^{[weak.routes popTab:3];};picker.didChoose=^(DriftLoaderChoice *choice){[weakCreate applyLoaderChoice:choice];[weak.routes popTab:3];};[weak.routes push:picker tab:3];};vc.didRequestImport=^{[weak pickModpack];};vc.didOpenTransfers=^{[weak showTransfers];};
    vc.didCreateProfile=^(NSString *identifier){[weak.routes resetTab:3];[weak refresh];[weak.instances showProfileIdentifier:identifier];if([ForgeProcessorExecutor jvmUsedThisProcess])[weak alert:@"Loader installed. Restart Air before launching, because the installer already used the Java runtime."];};[self.routes push:vc tab:3];
}
- (void)pickModpack{
    if(self.busy||self.modpackPicker)return;UTType *mrpack=[UTType typeWithFilenameExtension:@"mrpack"];NSArray *types=mrpack?@[UTTypeZIP,mrpack]:@[UTTypeZIP,UTTypeData];UIDocumentPickerViewController *picker=[[UIDocumentPickerViewController alloc]initForOpeningContentTypes:types asCopy:YES];picker.delegate=self;self.modpackPicker=picker;[self presentViewController:picker animated:YES completion:nil];
}
- (BOOL)avatarAccountIsCurrent:(NSString *)identifier{
    BaseAuthenticator *account=BaseAuthenticator.current;return identifier.length&&[identifier isEqual:getPrefObject(@"internal.selected_account")]&&[identifier isEqual:account.authData[@"accountId"]]&&!self.accountService.busy;
}
- (BOOL)avatarEditIsCurrent:(NSString *)token{
    return token.length&&[self.avatarEditToken isEqual:token]&&[self avatarAccountIsCurrent:self.avatarEditID];
}
- (void)finishAvatarEdit{
    self.avatarEditID=nil;self.avatarEditToken=nil;self.avatarPhotoPicker=nil;self.avatarFilePicker=nil;self.avatarCrop=nil;self.avatarIdentity=nil;self.avatarRequestToken=nil;
    [self.accountService refreshAccounts];[self refresh];
}
- (void)editAvatar:(NSString *)identifier action:(NSString *)action{
    if(self.busy||self.presentedViewController||![self avatarAccountIsCurrent:identifier])return;
    self.avatarEditID=identifier;NSString *token=NSUUID.UUID.UUIDString;self.avatarEditToken=token;
    __weak typeof(self) weak=self;
    if([action isEqual:@"reset"]){
        UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Reset avatar?" message:@"Remove your custom image and restore the account artwork." preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:^(UIAlertAction *x){[weak finishAvatarEdit];}]];
        [a addAction:[UIAlertAction actionWithTitle:@"Reset" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){if([weak avatarEditIsCurrent:token]){[[AvatarManager sharedManager] removeAvatarForAccount:identifier];BOOL remains=[[AvatarManager sharedManager] hasCustomAvatarForAccount:identifier];[weak finishAvatarEdit];if(remains)[weak alert:@"The custom avatar could not be removed."];}else [weak finishAvatarEdit];}]];
        [self presentViewController:a animated:YES completion:nil];return;
    }
    UIViewController *picker=nil;
    if([action isEqual:@"photo"]){
        PHPickerConfiguration *config=[[PHPickerConfiguration alloc]init];config.filter=PHPickerFilter.imagesFilter;config.selectionLimit=1;self.avatarPhotoPicker=[[PHPickerViewController alloc]initWithConfiguration:config];self.avatarPhotoPicker.delegate=self;picker=self.avatarPhotoPicker;
    }else if([action isEqual:@"file"]){
        self.avatarFilePicker=[[UIDocumentPickerViewController alloc]initForOpeningContentTypes:@[UTTypeImage] asCopy:YES];self.avatarFilePicker.delegate=self;picker=self.avatarFilePicker;
    }
    if(!picker){[self finishAvatarEdit];return;}picker.presentationController.delegate=self;[self presentViewController:picker animated:YES completion:nil];
}
- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results{
    if(picker!=self.avatarPhotoPicker)return;NSString *token=self.avatarEditToken;NSItemProvider *provider=results.firstObject.itemProvider;self.avatarPhotoPicker=nil;
    [picker dismissViewControllerAnimated:YES completion:^{
        if(![self avatarEditIsCurrent:token]||![provider canLoadObjectOfClass:UIImage.class]){[self finishAvatarEdit];return;}
        [provider loadObjectOfClass:UIImage.class completionHandler:^(id object,NSError *error){dispatch_async(dispatch_get_main_queue(),^{if(![self.avatarEditToken isEqual:token])return;[self cropAvatar:[object isKindOfClass:UIImage.class]?object:nil token:token];});}];
    }];
}
- (void)cropAvatar:(UIImage *)image token:(NSString *)token{
    if(![self avatarEditIsCurrent:token]||!image||image.size.width<1||image.size.height<1){[self finishAvatarEdit];[self alert:@"The image or selected account is unavailable."];return;}
    DriftAvatarCropViewController *crop=[[DriftAvatarCropViewController alloc]initWithImage:image dark:self.themeDark];crop.modalPresentationStyle=UIModalPresentationFormSheet;crop.modalInPresentation=YES;self.avatarCrop=crop;__weak typeof(self) weak=self;__weak DriftAvatarCropViewController *weakCrop=crop;
    crop.didCancel=^{[weakCrop dismissViewControllerAnimated:YES completion:^{[weak finishAvatarEdit];}];};
    crop.didChoose=^(UIImage *result){
        if(![weak avatarEditIsCurrent:token]){[weakCrop dismissViewControllerAnimated:YES completion:^{[weak finishAvatarEdit];[weak alert:@"The selected account changed."];}];return;}
        NSString *identifier=weak.avatarEditID;
        [[AvatarManager sharedManager] saveAvatarForAccount:identifier image:result withCompletion:^(BOOL success,NSError *error){[weakCrop dismissViewControllerAnimated:YES completion:^{[weak finishAvatarEdit];if(!success)[weak alert:error.localizedDescription?:@"Could not save avatar."];}];}];
    };
    [self presentViewController:crop animated:YES completion:nil];
}
- (void)presentationControllerDidDismiss:(UIPresentationController *)presentationController{
    if(presentationController.presentedViewController==self.avatarPhotoPicker||presentationController.presentedViewController==self.avatarFilePicker)[self finishAvatarEdit];
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller{if(controller==self.modpackPicker)self.modpackPicker=nil;else if(controller==self.avatarFilePicker)[self finishAvatarEdit];else if(controller==self.jarPicker)self.jarPicker=nil;}
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls{
    if(controller==self.jarPicker){self.jarPicker=nil;NSURL*url=urls.firstObject;if(!url||self.busy)return;dispatch_async(dispatch_get_main_queue(),^{if(controller.presentingViewController)[controller dismissViewControllerAnimated:YES completion:^{[self confirmJarURL:url];}];else [self confirmJarURL:url];});return;}
    if(controller==self.avatarFilePicker){NSString *token=self.avatarEditToken;self.avatarFilePicker=nil;NSURL *url=urls.firstObject;
        BOOL scoped=[url startAccessingSecurityScopedResource];UIImage *image=url?[UIImage imageWithContentsOfFile:url.path]:nil;if(scoped)[url stopAccessingSecurityScopedResource];
        // The system document picker dismisses itself. Present only after it leaves.
        dispatch_async(dispatch_get_main_queue(),^{if(controller.presentingViewController)[controller dismissViewControllerAnimated:YES completion:^{[self cropAvatar:image token:token];}];else [self cropAvatar:image token:token];});return;
    }
    if(controller!=self.modpackPicker)return;self.modpackPicker=nil;NSURL *url=urls.firstObject;if(!url||![@[@"zip",@"mrpack"] containsObject:url.pathExtension.lowercaseString]){[self alert:@"Choose a .zip or .mrpack archive."];return;}if(!self.busy)[self reviewModpack:[self.creationService reviewControllerWithDark:self.themeDark localURL:url]];
}
- (void)reviewRemote:(DriftCatalogRecord *)record release:(DriftAssetRelease *)release{[self reviewModpack:[self.creationService reviewControllerWithDark:self.themeDark record:record release:release]];}
- (void)reviewModpack:(DriftModpackReviewViewController *)vc{
    __weak typeof(self) weak=self;vc.didRequestBack=^{if(!weak.creationService.busy){[weak.creationService discardReviewedModpack];[weak.routes popTab:3];}};vc.didOpenTransfers=^{[weak showTransfers];};vc.didImport=^{[weak.routes resetTab:3];[weak refresh];};[self.routes push:vc tab:3];
}
- (void)showSettings:(NSString *)route{[self.routes resetTab:4];[self.settings showSettingsRoute:route];}
- (void)specialSetting:(NSString *)route field:(NSDictionary *)field{
    if(self.busy)return;if([route isEqual:@"about-announcements"]){[self showFeed:YES tab:4];return;}if([route isEqual:@"isolation-wizard"]){[self showIsolationWizardFromTab:4];return;}if([route isEqual:@"licenses"]){[self showLicenses];return;}if([route isEqual:@"build-info"]){[self showBuildInfo];return;}if([route isEqual:@"game-directory"]){[self showGameDirectories];return;}if([route isEqual:@"ai-providers"]){[self.routes resetTab:2];[self.ai showProviders];}else if([route isEqual:@"ai"])[self.routes resetTab:2];else {
        if(!self.specialSettings){self.specialSettings=[DriftLiveSpecialSettings new];self.specialSettings.host=self;self.specialSettings.dark=self.themeDark;__weak typeof(self)weak=self;self.specialSettings.didOpenPage=^(UIViewController*page){[weak.routes push:page tab:4];};self.specialSettings.didReturnPage=^{[weak.routes popTab:4];};self.specialSettings.canChange=^BOOL{return weak&&!weak.busy;};self.specialSettings.didChange=^{[weak.settings refreshSettings];[weak refreshWallpaper];[weak refresh];};}
        if(![self.specialSettings openRoute:route field:field])[self unbound:route];
    }
}
- (void)showGameDirectories{
    if(self.busy)return;self.directoriesService=[DriftLiveDirectories new];DriftProfileConfigViewController*page=[self.directoriesService pageWithDark:self.themeDark];__weak typeof(self)weak=self;
    self.directoriesService.canChange=^BOOL{return weak&&!weak.busy;};self.directoriesService.didReturn=^{[weak.routes popTab:4];weak.directoriesService=nil;};
    self.directoriesService.didChange=^{[weak.routes resetTab:3];[weak.routes resetTab:1];[weak.routes resetTab:0];[weak selectDestination:4];[weak.settings refreshSettings];[weak refresh];};[self.routes push:page tab:4];
}
- (NSArray*)jitFields{
    NSDictionary*field=nil;for(NSDictionary*f in DriftSettingsFields())if([f[@"id"] isEqual:@"debug.jit_enabler"]){field=f;break;}
    NSArray*values=field[@"options"],*labels=field[@"labels"];NSMutableArray*options=[NSMutableArray array];for(NSUInteger i=0;i<values.count;i++)[options addObject:@{@"value":values[i],@"label":labels[i]}];
    NSString*key=AMEJITConfiguredEnablerKey(),*guidanceKey=AMEJITConfiguredEnablerGuidanceKey(),*method=AMEJITConfiguredEnablerDisplayName()?:key;
    NSString*guidance=guidanceKey.length?localize(guidanceKey,nil):[NSString stringWithFormat:@"Connect using %@ when Air requests JIT during launch. Return to Air and check the status. Opening an enabler alone does not prove acceleration is active.",method];
    return @[@{@"key":@"method",@"title":@"JIT method",@"kind":@"picker",@"value":key,@"options":options},@{@"key":@"status",@"title":@"Current status",@"kind":@"read",@"value":[DriftLaunchCoordinator jitLabel]},@{@"key":@"guidance",@"title":guidance?:@"Follow the selected enabler's instructions.",@"kind":@"read",@"value":@""},@{@"key":@"check",@"title":@"Check current status",@"kind":@"route",@"value":@"Check"}];
}
- (void)showJITSetup{
    if(self.busy)return;DriftProfileConfigViewController*page=[[DriftProfileConfigViewController alloc]initWithTitle:@"Set up JIT" dark:self.themeDark];
    [page applyName:@"Existing JIT workflow" fields:[self jitFields]];__weak typeof(self)weak=self;__weak DriftProfileConfigViewController*weakPage=page;
    page.didReturn=^{[weak.routes popTab:0];};
    page.didOpenRoute=^(NSString*r){if([r isEqual:@"check"])[weakPage applyName:@"Existing JIT workflow" fields:[weak jitFields]];};
    page.writeValue=^(NSString*k,NSString*v,void(^reply)(NSString*)){if(weak.busy||![k isEqual:@"method"]){reply(@"Wait until the current operation finishes.");return;}NSDictionary*picker=[weak jitFields].firstObject;BOOL valid=NO;for(NSDictionary*o in picker[@"options"])if([o[@"value"] isEqual:v])valid=YES;if(!valid){reply(@"Unsupported JIT method.");return;}setPrefObject(@"debug.jit_enabler",v);if(![AMEJITConfiguredEnablerKey() isEqual:v]){reply(@"Could not save method.");return;}[weakPage applyName:@"Existing JIT workflow" fields:[weak jitFields]];[weak refresh];reply(nil);};
    [self.routes push:page tab:0];
}
- (void)showHomeRuntimes{
    if(self.busy)return;self.homeSpecialSettings=[DriftLiveSpecialSettings new];self.homeSpecialSettings.host=self;self.homeSpecialSettings.dark=self.themeDark;__weak typeof(self)weak=self;
    self.homeSpecialSettings.didOpenPage=^(UIViewController*page){[weak.routes push:page tab:0];};
    self.homeSpecialSettings.didReturnPage=^{[weak.routes popTab:0];};
    self.homeSpecialSettings.canChange=^BOOL{return weak&&!weak.busy;};
    self.homeSpecialSettings.didChange=^{[weak.settings refreshSettings];[weak refresh];};
    [self.homeSpecialSettings openRoute:@"runtimes" field:@{}];
}
- (void)showJIT{
    __weak typeof(self) weak=self;DriftRootActionsPage *page=[[DriftRootActionsPage alloc]initWithDark:self.themeDark title:@"JIT" subtitle:[DriftLaunchCoordinator jitLabel] actions:@[@{@"title":@"Set up JIT",@"icon":@"lightning",@"action":^{[weak showJITSetup];}},@{@"title":@"Manage runtimes",@"icon":@"terminal",@"action":^{[weak showHomeRuntimes];}},@{@"title":@"Check status",@"icon":@"refresh",@"action":^{[weak alert:[DriftLaunchCoordinator jitLabel]];}}] back:^{[weak.routes popTab:0];}];[self.routes push:page tab:0];
}
- (void)showIsolationWizardFromTab:(NSInteger)tab{
    if(self.busy)return;PLProfiles*store=PLProfiles.current;NSString*path=store.profilePath,*root=DriftRootDirectory();NSMutableDictionary*recommendations=[NSMutableDictionary dictionary];NSMutableArray*fields=[NSMutableArray array];__weak typeof(self)weak=self;
    for(NSString*identifier in [store.profiles.allKeys sortedArrayUsingSelector:@selector(localizedStandardCompare:)]){
        NSDictionary*profile=[store.profiles[identifier] copy];NSString*vid=profile[@"lastVersionId"];AmeVIExplicitState explicit=ameVIExplicitStateForProfile(profile);BOOL hit=vid.length&&ameVISniffShouldSuggestIsolation(vid);NSString*state=explicit==AmeVIExplicitStateIsolated?@"Isolated":explicit==AmeVIExplicitStateShared?@"Shared":hit?@"Recommend isolated":@"Automatic";
        if(explicit==AmeVIExplicitStateAuto&&hit)recommendations[identifier]=profile;
        [fields addObject:@{@"key":identifier,@"title":profile[@"name"]?:identifier,@"kind":@"read",@"value":state}];
    }
    if(recommendations.count)[fields addObject:@{@"key":@"apply",@"title":@"Apply recommended isolation",@"kind":@"route",@"value":[NSString stringWithFormat:@"%lu",(unsigned long)recommendations.count]}];
    [fields addObject:@{@"key":@"dismiss",@"title":@"Do not show this automatically again",@"kind":@"route",@"value":@"Dismiss"}];
    DriftProfileConfigViewController*page=[[DriftProfileConfigViewController alloc]initWithTitle:@"Version isolation wizard" dark:self.themeDark];[page applyName:@"Recommendations are based on existing version folders. Applying them changes preferences only; no files are moved or deleted." fields:fields];__weak DriftProfileConfigViewController*weakPage=page;
    page.didReturn=^{[weak.routes popTab:tab];};
    page.didOpenRoute=^(NSString*r){
        if([r isEqual:@"dismiss"]){ameVIWizardMarkDontShowAgain();[weak.routes popTab:tab];return;}
        if(![r isEqual:@"apply"]||weak.busy||![path isEqual:PLProfiles.current.profilePath]||![root isEqual:DriftRootDirectory()])return;
        UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Apply recommendations?" message:@"Only existing automatically isolated profiles will be marked Explicitly Isolated. No game files will be copied or deleted." preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
        [a addAction:[UIAlertAction actionWithTitle:@"Apply" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){
            if(weak.busy||![path isEqual:PLProfiles.current.profilePath]||![root isEqual:DriftRootDirectory()])return;NSUInteger applied=0;
            for(NSString*k in recommendations){NSDictionary*old=recommendations[k];if(![PLProfiles.current.profiles[k] isEqual:old]||ameVIExplicitStateForProfile(old)!=AmeVIExplicitStateAuto||!ameVISniffShouldSuggestIsolation(old[@"lastVersionId"]))continue;NSMutableDictionary*next=[old mutableCopy];ameVISetExplicitStateForProfile(next,AmeVIExplicitStateIsolated);if(![amePCLVersionGameDirAbsolute(old,nil).stringByResolvingSymlinksInPath isEqual:amePCLVersionGameDirAbsolute(next,nil).stringByResolvingSymlinksInPath])continue;NSError*error=nil;if([PLProfiles.current replaceProfileNamed:k expected:old replacement:next newName:k error:&error])applied++;}
            [weak.routes popTab:tab];[weak refresh];[weak alert:[NSString stringWithFormat:@"Applied %lu of %lu recommendations. All game files were preserved.",(unsigned long)applied,(unsigned long)recommendations.count]];
        }]];[weakPage presentViewController:a animated:YES completion:nil];
    };[self.routes push:page tab:tab];
}
- (void)presentStartupIsolationReminder{
    if(!ameVIWizardShouldPresent()||self.busy||self.viewIfLoaded.window.rootViewController!=self)return;
    if(self.presentedViewController){__weak typeof(self)weak=self;dispatch_after(dispatch_time(DISPATCH_TIME_NOW,3*NSEC_PER_SEC),dispatch_get_main_queue(),^{if(!weak.presentedViewController)[weak presentStartupIsolationReminder];});return;}
    UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Version isolation" message:@"Review recommendations for your existing instances. No files will be changed automatically." preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self)weak=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Review" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[weak showIsolationWizardFromTab:3];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Skip for now" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Don't show again" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){ameVIWizardMarkDontShowAgain();}]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)reloadNativeLanguage{
    if(self.busy){self.appearanceRebuildQueued=YES;return;}[self rebuildAppearance];
}
- (void)showBuildInfo{
    NSDictionary*info=NSBundle.mainBundle.infoDictionary;NSString*version=info[@"CFBundleShortVersionString"]?:@"Unknown",*build=info[@"CFBundleVersion"]?:@"Unknown";
    DriftProfileConfigViewController*page=[[DriftProfileConfigViewController alloc]initWithTitle:@"Build information" dark:self.themeDark];
    [page applyName:@"Air Minecraft Java launcher" fields:@[@{@"key":@"version",@"title":@"Installed version",@"kind":@"read",@"value":version},@{@"key":@"build",@"title":@"Build",@"kind":@"read",@"value":build},@{@"key":@"os",@"title":@"System version",@"kind":@"read",@"value":UIDevice.currentDevice.systemVersion},@{@"key":@"glass",@"title":@"Liquid Glass",@"kind":@"read",@"value":AMEGlassStyleUsesLiquidGlass()?@"Active":@"Native fallback"}]];__weak typeof(self)weak=self;page.didReturn=^{[weak.routes popTab:4];};[self.routes push:page tab:4];
}
- (void)showLicenses{
    NSString*folder=[NSBundle.mainBundle.resourcePath stringByAppendingPathComponent:@"licenses/jna"];NSMutableArray*actions=[NSMutableArray array];__weak typeof(self)weak=self;
    for(NSString*name in @[@"LICENSE.txt",@"Apache-2.0.txt",@"NOTICE.txt",@"libffi-LICENSE.txt"]){
        NSString*path=[folder stringByAppendingPathComponent:name];if(![NSFileManager.defaultManager fileExistsAtPath:path])continue;
        [actions addObject:@{@"title":name,@"icon":@"info",@"action":^{NSString*body=[NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];if(!body.length){[weak alert:@"License text is unavailable."];return;}NSAttributedString*text=[[NSAttributedString alloc]initWithString:body attributes:@{NSForegroundColorAttributeName:DriftColor(DriftText,weak.themeDark,NO),NSFontAttributeName:[UIFont systemFontOfSize:14]}];DriftArticleViewController*article=[[DriftArticleViewController alloc]initWithTitle:name subtitle:@"Bundled third-party license" body:text linkTitle:nil dark:weak.themeDark];article.didReturn=^{[weak.routes popTab:4];};[weak.routes push:article tab:4];}}];
    }
    DriftRootActionsPage*page=[[DriftRootActionsPage alloc]initWithDark:self.themeDark title:@"Licenses" subtitle:actions.count?@"Third-party notices included in this build.":@"No license files were found in this build." actions:actions back:^{[weak.routes popTab:4];}];[self.routes push:page tab:4];
}
- (void)showFeed:(BOOL)announcements{[self showFeed:announcements tab:0];}
- (void)showFeed:(BOOL)announcements tab:(NSInteger)tab{
    if(self.busy)return;DriftLiveFeed*service=[DriftLiveFeed new];DriftFeedViewController*page=[service pageForAnnouncements:announcements dark:self.themeDark];__weak typeof(self)weak=self;
    service.didReturn=^{[weak.routes popTab:tab];};
    service.didOpenDetail=^(UIViewController*detail){[weak.routes push:detail tab:tab];};
    service.didReturnDetail=^{[weak.routes popTab:tab];};[self.routes push:page tab:tab];
}
- (void)pickJar{
    if(self.busy||self.presentedViewController)return;UTType*type=[UTType typeWithFilenameExtension:@"jar"]?:UTTypeData;self.jarPicker=[[UIDocumentPickerViewController alloc]initForOpeningContentTypes:@[type] asCopy:YES];self.jarPicker.delegate=self;self.jarPicker.allowsMultipleSelection=NO;[self presentViewController:self.jarPicker animated:YES completion:nil];
}
- (void)confirmJarURL:(NSURL*)url{
    if(self.busy||![url.pathExtension.lowercaseString isEqual:@"jar"])return;UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Execute this JAR?" message:[NSString stringWithFormat:@"%@ can run Java code inside Air and access files allowed by the app. Only run files you trust.",url.lastPathComponent] preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self)weak=self;[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Execute" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){if(!weak.busy)[weak.launch launchJarAtURL:url];}]];[self presentViewController:a animated:YES completion:nil];
}
- (void)showTools{
    __weak typeof(self) weak=self;DriftRootActionsPage *page=[[DriftRootActionsPage alloc]initWithDark:self.themeDark title:@"Launcher tools" subtitle:@"" actions:@[@{@"title":@"Execute JAR",@"icon":@"terminal",@"action":^{[weak pickJar];}},@{@"title":@"Home customization",@"icon":@"palette",@"action":^{[weak showSettings:@"appearance"];}},@{@"title":@"Minecraft news",@"icon":@"news",@"action":^{[weak showFeed:NO];}},@{@"title":@"Announcements",@"icon":@"info",@"action":^{[weak showFeed:YES];}},@{@"title":@"Multiplayer / LAN",@"icon":@"globe",@"action":^{[weak showMultiplayer:0 identifier:PLProfiles.current.selectedProfileName];}}] back:^{[weak.routes popTab:0];}];[self.routes push:page tab:0];
}
- (void)alert:(NSString *)message{UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Air" message:message preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];UIViewController *presenter=self;while(presenter.presentedViewController)presenter=presenter.presentedViewController;[presenter presentViewController:a animated:YES completion:nil];}
- (void)unbound:(NSString *)route{
    // This candidate is not installed as the application root until every
    // app-owned route has a real service binding. Never silently claim success.
    [self alert:[NSString stringWithFormat:@"Native route not yet connected: %@",route?:@"unknown"]];
}
@end
