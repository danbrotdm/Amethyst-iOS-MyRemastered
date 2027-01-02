// Isolated visual-test app. Fixture data never ships in Air.
#import <UIKit/UIKit.h>
#import "../../Natives/Drift/DriftShellViewController.h"
#import "../../Natives/Drift/DriftHomeView.h"
#import "../../Natives/Drift/DriftNavigationView.h"
#import "../../Natives/Drift/DriftAppearance.h"
#import "../../Natives/Drift/DriftDownloadCenterViewController.h"
#import "../../Natives/Drift/DriftInstancesViewController.h"
#import "../../Natives/Drift/DriftCatalogViewController.h"
#import "../../Natives/Drift/DriftDownloadTabViewController.h"
#import "../../Natives/Drift/DriftCreateInstanceViewController.h"
#import "../../Natives/Drift/DriftSettingsViewController.h"
#import "../../Natives/Drift/DriftAccountsViewController.h"
#import "../../Natives/Drift/DriftAIViewController.h"
#import "../../Natives/Drift/DriftLaunchProgressViewController.h"
#import "../../Natives/Drift/DriftResourceManagerViewController.h"
#import "../../Natives/Drift/DriftLoaderPickerViewController.h"
#import "../../Natives/Drift/DriftAvatarCropViewController.h"
#import "../../Natives/Drift/DriftFeedViewController.h"
#import "../../Natives/Drift/DriftTouchCanvasViewController.h"
#import "../../Natives/Drift/DriftControlsLibraryViewController.h"
#import "../../Natives/Drift/DriftGameQuickMenuView.h"
DriftTouchCanvasViewController*DriftControlFixture(void);
void DriftCheckControlCanvas(DriftTouchCanvasViewController*);
DriftFeedViewController*DriftFeedFixture(void);
void DriftCheckFeed(DriftFeedViewController*);
DriftAvatarCropViewController *DriftAvatarFixture(void);
void DriftCheckAvatar(DriftAvatarCropViewController *);

void DriftCheckNavigation(DriftNavigationView *,DriftLayout);
void DriftCheckHome(DriftHomeView *,DriftLayout);
void DriftCheckDownloads(DriftDownloadCenterViewController *);
void DriftCheckProfileLibrary(void);
void DriftCheckRouteStack(void);
void DriftCheckProfilePublication(void);
DriftResourceManagerViewController *DriftResourceFixture(void);
void DriftCheckResources(DriftResourceManagerViewController *,BOOL);
DriftLoaderPickerViewController *DriftLoaderFixture(void);
void DriftCheckLoader(DriftLoaderPickerViewController *,BOOL);
void DriftCheckInstances(DriftInstancesViewController *);
void DriftCheckCatalogData(void);
void DriftCheckCatalog(DriftCatalogViewController *);
void DriftCheckAssetReview(DriftDownloadTabViewController *);
DriftCreateInstanceViewController *DriftCreationFixture(void);
DriftModpackReviewViewController *DriftModpackFixture(void);
void DriftCheckCreation(DriftCreateInstanceViewController *);
void DriftCheckModpackReview(DriftModpackReviewViewController *);
DriftSettingsViewController *DriftSettingsFixture(void);
void DriftCheckSettings(DriftSettingsViewController *);
DriftAccountsViewController *DriftAccountsFixture(void);
void DriftCheckAccounts(DriftAccountsViewController *,BOOL);
DriftAIViewController *DriftAIFixture(void);
void DriftCheckAI(DriftAIViewController *,NSString *);
void DriftCheckCatalogNavigation(DriftDownloadTabViewController *,DriftCatalogViewController *,DriftDownloadCenterViewController *);
static DriftNavigationView *FindNav(UIView *view){
    if([view isKindOfClass:DriftNavigationView.class])return (DriftNavigationView *)view;
    for(UIView *v in view.subviews){DriftNavigationView *found=FindNav(v);if(found)return found;}return nil;
}
static DriftProfileSummary *Profile(NSString *name,NSString *subtitle,NSString *icon){
    DriftProfileSummary *p=[DriftProfileSummary new];p.identifier=name;p.name=name;p.subtitle=subtitle;p.icon=[icon isEqual:@"weave"]?DriftLoaderArtwork(@"fabric"):DriftMinecraftArtwork(@"release");
    if([icon isEqual:@"weave"])p.tileColor=[UIColor colorWithRed:.60 green:.43 blue:.28 alpha:1];
    return p;
}
static void WriteTestFile(NSString *name, NSString *value) {
    NSString *folder=NSSearchPathForDirectoriesInDomains(NSDocumentDirectory,NSUserDomainMask,YES).firstObject;
    NSError *error=nil;
    if(![[NSFileManager defaultManager] createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:&error] ||
       ![value writeToFile:[folder stringByAppendingPathComponent:name] atomically:YES encoding:NSUTF8StringEncoding error:&error])
        NSLog(@"Drift test write %@ failed: %@",name,error);
    else NSLog(@"Drift test %@: %@",name,value);
}
@interface DriftTestDelegate : UIResponder<UIApplicationDelegate>
@end
@implementation DriftTestDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    for(NSString *type in @[@"release",@"snapshot"]){
        NSString *path=[NSBundle.mainBundle pathForResource:type ofType:@"png" inDirectory:@"DriftMinecraftTestIcons"];
        UIImage *image=path?[UIImage imageWithContentsOfFile:path]:nil;
        if(image)DriftSetMinecraftArtwork(type,image);
    }
    DriftSetVersionArtworkManifest(@[@{@"id":@"26.4",@"type":@"release"},@{@"id":@"26.5-snapshot",@"type":@"snapshot"},@{@"id":@"1.21.1",@"type":@"release"},@{@"id":@"1.20.4",@"type":@"release"}]);
    WriteTestFile(@"stage.txt",@"application launched");
    return YES;
}
- (UISceneConfiguration *)application:(UIApplication *)application configurationForConnectingSceneSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    UISceneConfiguration *config=[[UISceneConfiguration alloc] initWithName:@"Default Configuration" sessionRole:session.role];
    config.delegateClass=NSClassFromString(@"DriftTestScene");
    return config;
}
@end
@interface DriftGameplayMenuFixture : UIViewController
@property(nonatomic) DriftGameQuickMenuView *menu;
@end
@implementation DriftGameplayMenuFixture
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];CGRect b=self.view.bounds;CGFloat w=MIN(426,MAX(0,b.size.width-16)),h=MIN(355,MAX(0,b.size.height-16));
    self.menu.frame=CGRectMake(8,CGRectGetMidY(b)-h/2,w,h);
}
@end
@interface DriftTestScene : UIResponder<UIWindowSceneDelegate>
@property(nonatomic,strong) UIWindow *window;
@property(nonatomic,strong) DriftShellViewController *shell;
@property(nonatomic,strong) DriftHomeView *home;
@property(nonatomic,strong) DriftDownloadCenterViewController *downloads;
@property(nonatomic,strong) DriftInstancesViewController *instances;
@property(nonatomic,strong) DriftCatalogViewController *catalog;
@property(nonatomic,strong) DriftDownloadTabViewController *downloadTab;
@property(nonatomic,strong) DriftCreateInstanceViewController *creation;
@property(nonatomic,strong) DriftModpackReviewViewController *modpack;
@property(nonatomic,strong) DriftSettingsViewController *settings;
@property(nonatomic,strong) DriftAccountsViewController *accounts;
@property(nonatomic,strong) DriftAIViewController *ai;
@property(nonatomic,strong) DriftLaunchProgressViewController *launchPage;
@property(nonatomic,strong) DriftResourceManagerViewController *resourcePage;
@property(nonatomic) BOOL showResources,showResourceDetail,showLoader,showLoaderVersion;
@property(nonatomic,strong) DriftLoaderPickerViewController *loaderPage;
@property(nonatomic,strong) DriftAvatarCropViewController *avatarPage;
@property(nonatomic,strong) DriftFeedViewController *feedPage;
@property(nonatomic,strong) DriftTouchCanvasViewController*controlPage;
@property(nonatomic,strong) DriftControlsLibraryViewController*libraryPage;
@property(nonatomic,strong) DriftGameQuickMenuView*gameMenu;
@property(nonatomic,copy) NSString *aiScreen;
@property(nonatomic) BOOL showLaunch,showDownloads,showInstances,showInstanceDetail,showCatalog,showAssetReview,showCreate,showModpack,showSettings,showSettingsPanel,showAccounts,showAccountsAdd;
@property(nonatomic) NSInteger attempts;
@property(nonatomic) UIInterfaceOrientation desired;
@end
@implementation DriftTestScene
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options{
    if(![scene isKindOfClass:UIWindowScene.class])return;
    WriteTestFile(@"stage.txt",@"window scene connected");
    UIWindowScene *ws=(UIWindowScene *)scene;
    NSString *orientation=NSProcessInfo.processInfo.environment[@"DRIFT_TEST_ORIENTATION"];
    self.desired=[orientation isEqual:@"landscape-left"]?UIInterfaceOrientationLandscapeLeft:[orientation isEqual:@"landscape-right"]?UIInterfaceOrientationLandscapeRight:UIInterfaceOrientationPortrait;
    self.window=[[UIWindow alloc] initWithWindowScene:ws];
    self.shell=[[DriftShellViewController alloc] initWithTitles:@[@"Home",@"Downloads",@"AI",@"Instances",@"Settings"] liquid:YES dark:YES];
    self.home=[[DriftHomeView alloc] initWithLiquid:YES];
    DriftHomeState *state=[DriftHomeState new];
    state.selected=Profile(@"Vanilla",@"26.4 · Installed",@"grassblock");
    state.recents=@[Profile(@"Fabric",@"1.21.1 · Fabric · Yesterday",@"weave"),Profile(@"Vanilla 1.20.4",@"1.20.4 · Vanilla · Earlier",@"grassblock")];
    state.launchTitle=@"Play";state.launchEnabled=YES;state.jitTitle=@"JIT ready";state.jitReady=YES;state.runtime=@"Java 21";
    [self.home applyState:state];
    NSString *mode=NSProcessInfo.processInfo.environment[@"DRIFT_TEST_SCREEN"];self.showLaunch=[mode isEqual:@"launch-progress"];self.showAccountsAdd=[mode isEqual:@"accounts-add"];self.showAccounts=self.showAccountsAdd||[mode isEqual:@"accounts"];
    UIViewController *vc=[UIViewController new];vc.view=self.home;if([mode isEqual:@"controls-editor"]){self.controlPage=DriftControlFixture();[self.shell registerDestination:self.controlPage atIndex:0];}else if([mode hasPrefix:@"controls-library"]){
        self.libraryPage=[[DriftControlsLibraryViewController alloc]initWithDark:YES];NSMutableArray*items=[NSMutableArray array];NSArray*names=@[@"minimal",@"classic",@"combat",@"builder",@"controller"];NSArray*titles=@[@"Minimal",@"Classic D-pad",@"Combat",@"Builder",@"Controller only"];
        for(NSUInteger i=0;i<names.count;i++){NSString*n=[NSString stringWithFormat:@"air-%@.json",names[i]];NSString*path=[NSBundle.mainBundle pathForResource:n.stringByDeletingPathExtension ofType:@"json" inDirectory:@"controlmap"];NSData*d=[NSData dataWithContentsOfFile:path];NSDictionary*m=d?[NSJSONSerialization JSONObjectWithData:d options:0 error:nil]:nil;if(m)[items addObject:@{@"name":n,@"preset":@YES,@"map":m,@"title":titles[i],@"subtitle":@"Touch layout"}];}
        [self.libraryPage applyItems:items active:@"air-minimal.json" leftHanded:NO autoHide:YES];[self.libraryPage applyControllerDeadzone:8 sensitivity:100];[self.shell registerDestination:self.libraryPage atIndex:0];
    }else if([mode isEqual:@"gameplay-menu"]){
        DriftGameplayMenuFixture *page=[DriftGameplayMenuFixture new];UIImageView*background=[[UIImageView alloc]initWithImage:[UIImage imageNamed:@"DriftLandscape.jpg"]];background.contentMode=UIViewContentModeScaleAspectFill;background.clipsToBounds=YES;background.frame=page.view.bounds;background.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[page.view addSubview:background];self.gameMenu=[DriftGameQuickMenuView new];self.gameMenu.frame=CGRectInset(page.view.bounds,10,10);page.menu=self.gameMenu;[page.view addSubview:self.gameMenu];[self.gameMenu updateValues:@{@5:@"On",@4:@"Off",@10:@"Adaptive",@8:@"100%"}];[self.shell registerDestination:page atIndex:0];
    }else if([mode isEqual:@"news"]){self.feedPage=DriftFeedFixture();[self.shell registerDestination:self.feedPage atIndex:0];}else if([mode isEqual:@"avatar-crop"]){self.avatarPage=DriftAvatarFixture();[self.shell registerDestination:self.avatarPage atIndex:0];}else if(self.showAccounts){self.accounts=DriftAccountsFixture();[self.shell registerDestination:self.accounts atIndex:0];}else if(self.showLaunch){self.launchPage=[[DriftLaunchProgressViewController alloc]initWithDark:YES];[self.launchPage applyProfile:@"Vanilla" version:@"26.4" phase:@"Checking local files" progress:.72 verified:NO jitReady:YES cancellable:YES];[self.shell registerDestination:self.launchPage atIndex:0];}else [self.shell registerDestination:vc atIndex:0];
    self.downloads=[[DriftDownloadCenterViewController alloc]initWithDark:YES];
    DriftDownloadRecord *transfer=[DriftDownloadRecord new];transfer.identifier=@"fixture-transfer";transfer.name=@"Minecraft 26.4";transfer.status=@"Downloading";transfer.detail=@"65 MB / 100 MB";transfer.progress=.65;transfer.active=YES;transfer.canPause=YES;transfer.canCancel=YES;
    NSMutableArray *history=[NSMutableArray array];for(NSString *name in @[@"Java 21",@"Fabric Loader",@"Resource pack"]){DriftDownloadRecord *r=[DriftDownloadRecord new];r.identifier=name;r.name=name;r.status=@"Completed";r.successful=YES;[history addObject:r];}
    [self.downloads applyTransfers:@[transfer] history:history];
    NSString *screen=NSProcessInfo.processInfo.environment[@"DRIFT_TEST_SCREEN"];
    self.showAssetReview=[screen isEqualToString:@"asset-review"];
    self.showCatalog=self.showAssetReview||[screen isEqualToString:@"catalog"];
    if(self.showCatalog){
        self.catalog=[[DriftCatalogViewController alloc]initWithDark:YES liquid:YES];
        self.catalog.fetch=^(DriftCatalogRequest *request,DriftCatalogReply reply){reply([DriftCatalogRecord versions:@[@{@"id":@"26.4",@"type":@"release"},@{@"id":@"26.5-snapshot",@"type":@"snapshot"},@{@"id":@"1.21.1",@"type":@"release"}] query:request.query filter:request.versionFilter],NO,nil);};
        self.downloadTab=[[DriftDownloadTabViewController alloc]initWithCatalog:self.catalog center:self.downloads];
        [self.shell registerDestination:self.downloadTab atIndex:1];
    }else [self.shell registerDestination:self.downloads atIndex:1];
    self.showDownloads=[NSProcessInfo.processInfo.environment[@"DRIFT_TEST_SCREEN"] isEqualToString:@"downloads"];
    self.instances=[[DriftInstancesViewController alloc]initWithDark:YES picker:NO];
    NSTimeInterval now=[NSDate date].timeIntervalSince1970;
    NSDictionary *fixture=@{
        @"vanilla-profile":@{@"name":@"Vanilla",@"lastVersionId":@"26.4",@"lastPlayed":@(now-300)},
        @"fabric-profile":@{@"name":@"Fabric",@"lastVersionId":@"fabric-loader-0.16.0-1.21.1",@"lastPlayed":@(now-86400),@"javaVersion":@21},
        @"old-profile":@{@"name":@"Vanilla 1.20.4",@"lastVersionId":@"1.20.4",@"lastPlayed":@(now-3*86400)}
    };
    [self.instances applyLibrary:[[DriftProfileLibrary alloc]initWithProfiles:fixture selectedIdentifier:@"vanilla-profile"]];
    NSString *testScreen=NSProcessInfo.processInfo.environment[@"DRIFT_TEST_SCREEN"];
    self.showLoaderVersion=[testScreen isEqual:@"loader-version"];self.showLoader=self.showLoaderVersion||[testScreen isEqual:@"loader-picker"];
    self.showResourceDetail=[testScreen isEqual:@"resource-detail"];self.showResources=self.showResourceDetail||[testScreen isEqual:@"resources"];
    self.showCreate=[testScreen isEqual:@"create-review"];self.showModpack=[testScreen isEqual:@"modpack-review"];
    if(self.showLoader){self.loaderPage=DriftLoaderFixture();[self.shell registerDestination:self.loaderPage atIndex:3];}
    else if(self.showResources){self.resourcePage=DriftResourceFixture();[self.shell registerDestination:self.resourcePage atIndex:3];}
    else if(self.showCreate){self.creation=DriftCreationFixture();[self.shell registerDestination:self.creation atIndex:3];}
    else if(self.showModpack){self.modpack=DriftModpackFixture();[self.shell registerDestination:self.modpack atIndex:3];}
    else [self.shell registerDestination:self.instances atIndex:3];
    self.showInstanceDetail=[testScreen isEqualToString:@"instance-detail"];
    self.showInstances=self.showInstanceDetail||[testScreen isEqualToString:@"instances"];
    if([@[@"ai",@"ai-chat",@"ai-provider"] containsObject:testScreen]){self.aiScreen=testScreen;self.ai=DriftAIFixture();[self.shell registerDestination:self.ai atIndex:2];[self.shell selectDestination:2];}
    self.showSettingsPanel=[testScreen isEqual:@"settings-panel"];self.showSettings=self.showSettingsPanel||[testScreen isEqual:@"settings"];
    if(self.showSettings){self.settings=DriftSettingsFixture();[self.shell registerDestination:self.settings atIndex:4];[self.shell selectDestination:4];}
    else if(self.showInstances||self.showCreate||self.showModpack||self.showResources||self.showLoader)[self.shell selectDestination:3];
    else if(self.showDownloads||self.showCatalog)[self.shell selectDestination:1];
    self.window.rootViewController=self.shell;[self.window makeKeyAndVisible];
    WriteTestFile(@"stage.txt",@"window visible");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{[self captureWhenReady];});
}
- (void)captureWhenReady{
    UIWindowScene *ws=self.window.windowScene;
    if(ws.interfaceOrientation!=self.desired && self.attempts++<12){
        if(@available(iOS 16.0,*)){
            [self.shell setNeedsUpdateOfSupportedInterfaceOrientations];
            UIWindowSceneGeometryPreferencesIOS *prefs=[[UIWindowSceneGeometryPreferencesIOS alloc] initWithInterfaceOrientations:(1<<self.desired)];
            [ws requestGeometryUpdateWithPreferences:prefs errorHandler:^(NSError *e){NSLog(@"Drift geometry: %@",e);}];
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC/2),dispatch_get_main_queue(),^{[self captureWhenReady];});return;
    }
    WriteTestFile(@"stage.txt",@"validating orientation and native layout");
    NSString *result=@"ok";
    @try{
        if(ws.interfaceOrientation!=self.desired)@throw [NSException exceptionWithName:@"Orientation" reason:@"Requested geometry unavailable" userInfo:nil];
        [self.window layoutIfNeeded];[self.shell.view layoutIfNeeded];
        DriftLayout layout=self.shell.currentLayout;
        if(!FindNav(self.shell.view))@throw [NSException exceptionWithName:@"Navigation" reason:@"Missing production nav" userInfo:nil];
        DriftCheckNavigation(FindNav(self.shell.view),layout);
        DriftCheckProfileLibrary();DriftCheckCatalogData();DriftCheckRouteStack();DriftCheckProfilePublication();
        if(self.showDownloads){if(self.shell.selectedIndex!=1)@throw [NSException exceptionWithName:@"DownloadRoute" reason:@"Destination not selected" userInfo:nil];DriftCheckDownloads(self.downloads);}
        else if(self.avatarPage){DriftCheckAvatar(self.avatarPage);}
        else if(self.controlPage){DriftCheckControlCanvas(self.controlPage);}
        else if(self.libraryPage){if(self.libraryPage.view.subviews.count<4)@throw [NSException exceptionWithName:@"ControlLibrary" reason:@"Missing library UI" userInfo:nil];}
        else if(self.gameMenu){if(self.gameMenu.bounds.size.width<=0||self.gameMenu.subviews.count<4)@throw [NSException exceptionWithName:@"QuickMenu" reason:@"Missing game menu UI" userInfo:nil];}
        else if(self.feedPage){DriftCheckFeed(self.feedPage);}
        else if(self.showLaunch){if(self.shell.visibleDestination!=self.launchPage)@throw [NSException exceptionWithName:@"LaunchRoute" reason:@"Native launch progress not visible" userInfo:nil];}
        else if(self.aiScreen){DriftCheckAI(self.ai,self.aiScreen);[self.ai.view layoutIfNeeded];}
        else if(self.showAccounts){DriftCheckAccounts(self.accounts,self.showAccountsAdd);[self.accounts.view layoutIfNeeded];}
        else if(self.showSettings){DriftCheckSettings(self.settings);if(self.showSettingsPanel)[self.settings showSettingsRoute:@"settings-video"];[self.settings.view layoutIfNeeded];}
        else if(self.showLoader){DriftCheckLoader(self.loaderPage,self.showLoaderVersion);[self.loaderPage.view layoutIfNeeded];}
        else if(self.showResources){DriftCheckResources(self.resourcePage,self.showResourceDetail);[self.resourcePage.view layoutIfNeeded];}
        else if(self.showCreate)DriftCheckCreation(self.creation);
        else if(self.showModpack)DriftCheckModpackReview(self.modpack);
        else if(self.showCatalog){if(self.shell.selectedIndex!=1)@throw [NSException exceptionWithName:@"CatalogRoute" reason:@"Destination not selected" userInfo:nil];DriftCheckCatalog(self.catalog);DriftCheckCatalogNavigation(self.downloadTab,self.catalog,self.downloads);if(self.showAssetReview)DriftCheckAssetReview(self.downloadTab);}
        else if(self.showInstances){if(self.shell.selectedIndex!=3)@throw [NSException exceptionWithName:@"InstanceRoute" reason:@"Destination not selected" userInfo:nil];DriftCheckInstances(self.instances);if(self.showInstanceDetail&&![self.instances showProfileIdentifier:@"fabric-profile"])@throw [NSException exceptionWithName:@"InstanceRoute" reason:@"Unable to show detail" userInfo:nil];[self.instances.view layoutIfNeeded];}
        else DriftCheckHome(self.home,layout);
        WriteTestFile(@"stage.txt",@"native layout assertions passed; ready for simulator screenshot");
    }@catch(NSException *e){result=e.reason?:@"native visual check failed";}
    WriteTestFile(@"result.txt",result);
}
@end
int main(int argc,char **argv){@autoreleasepool{return UIApplicationMain(argc,argv,nil,NSStringFromClass(DriftTestDelegate.class));}}
