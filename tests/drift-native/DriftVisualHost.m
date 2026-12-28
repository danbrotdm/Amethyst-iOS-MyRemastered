// Isolated visual-test app. Fixture data never ships in Air.
#import <UIKit/UIKit.h>
#import "../../Natives/Drift/DriftShellViewController.h"
#import "../../Natives/Drift/DriftHomeView.h"
#import "../../Natives/Drift/DriftNavigationView.h"
#import "../../Natives/Drift/DriftAppearance.h"

void DriftCheckNavigation(DriftNavigationView *,DriftLayout);
void DriftCheckHome(DriftHomeView *,DriftLayout);
static DriftNavigationView *FindNav(UIView *view){
    if([view isKindOfClass:DriftNavigationView.class])return (DriftNavigationView *)view;
    for(UIView *v in view.subviews){DriftNavigationView *found=FindNav(v);if(found)return found;}return nil;
}
static DriftProfileSummary *Profile(NSString *name,NSString *subtitle,NSString *icon){
    DriftProfileSummary *p=[DriftProfileSummary new];p.identifier=name;p.name=name;p.subtitle=subtitle;p.icon=DriftIcon(icon,[icon isEqual:@"weave"]);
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
    WriteTestFile(@"stage.txt",@"application launched");
    return YES;
}
- (UISceneConfiguration *)application:(UIApplication *)application configurationForConnectingSceneSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    UISceneConfiguration *config=[[UISceneConfiguration alloc] initWithName:@"Default Configuration" sessionRole:session.role];
    config.delegateClass=NSClassFromString(@"DriftTestScene");
    return config;
}
@end
@interface DriftTestScene : UIResponder<UIWindowSceneDelegate>
@property(nonatomic,strong) UIWindow *window;
@property(nonatomic,strong) DriftShellViewController *shell;
@property(nonatomic,strong) DriftHomeView *home;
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
    UIViewController *vc=[UIViewController new];vc.view=self.home;[self.shell registerDestination:vc atIndex:0];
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
        DriftCheckNavigation(FindNav(self.shell.view),layout);DriftCheckHome(self.home,layout);
        WriteTestFile(@"stage.txt",@"native layout assertions passed; ready for simulator screenshot");
    }@catch(NSException *e){result=e.reason?:@"native visual check failed";}
    WriteTestFile(@"result.txt",result);
}
@end
int main(int argc,char **argv){@autoreleasepool{return UIApplicationMain(argc,argv,nil,NSStringFromClass(DriftTestDelegate.class));}}
