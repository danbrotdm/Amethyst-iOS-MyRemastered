#import "DriftShellViewController.h"
#import "DriftAppearance.h"
#import "DriftNavigationView.h"
#import "DriftHomeView.h"
#import "DriftDownloadCenterViewController.h"
#import "DriftInstancesViewController.h"
#import "DriftCatalogViewController.h"
#import "DriftDownloadTabViewController.h"
#import "DriftSettingsViewController.h"
#import "DriftAccountsViewController.h"
#import "DriftAIViewController.h"
#import "DriftResourceManagerViewController.h"

@interface DriftShellViewController ()
@property(nonatomic,strong) NSMutableDictionary<NSNumber *,UIViewController *> *destinations;
@property(nonatomic,strong) DriftNavigationView *navigation;
@property(nonatomic,strong) UIImageView *backdrop;
@property(nonatomic,strong) CAGradientLayer *gradient;
@property(nonatomic,strong) UIViewController *activeController;
@property(nonatomic,readwrite) NSInteger selectedIndex;
@property(nonatomic,readwrite) DriftLayout currentLayout;
@property(nonatomic,copy) NSArray<NSString *> *titles;
@property(nonatomic) BOOL liquid,dark;
@end

@implementation DriftShellViewController
- (instancetype)initWithTitles:(NSArray<NSString *> *)titles liquid:(BOOL)liquid dark:(BOOL)dark{
    NSParameterAssert(titles.count==5);
    if((self=[super initWithNibName:nil bundle:nil])){
        _titles=titles.copy;_liquid=liquid;_dark=dark;
        _destinations=[NSMutableDictionary dictionary];_selectedIndex=0;
    }return self;
}
- (void)viewDidLoad{
    [super viewDidLoad];
    self.overrideUserInterfaceStyle=(self.dark || self.selectedIndex==0)?UIUserInterfaceStyleDark:UIUserInterfaceStyleLight;
    self.view.backgroundColor=DriftColor(DriftBackground,self.dark,YES);
    self.backdrop=[UIImageView new];self.backdrop.contentMode=UIViewContentModeScaleAspectFill;
    self.backdrop.clipsToBounds=YES;
    NSString *path=[NSBundle.mainBundle pathForResource:@"DriftLandscape" ofType:@"jpg"];
    self.backdrop.image=path?[UIImage imageWithContentsOfFile:path]:nil;
    [self.view addSubview:self.backdrop];
    self.gradient=[CAGradientLayer layer];[self.view.layer addSublayer:self.gradient];
    self.navigation=[[DriftNavigationView alloc] initWithTitles:self.titles liquid:self.liquid dark:YES];
    __weak typeof(self) weakSelf=self;self.navigation.didSelect=^(NSInteger index){if(!weakSelf.canSelectTab||weakSelf.canSelectTab(index))[weakSelf selectDestination:index];else weakSelf.navigation.selectedIndex=weakSelf.selectedIndex;};
    [self.view addSubview:self.navigation];
    [self selectDestination:self.selectedIndex];
}
- (BOOL)allDestinationsRegistered{return self.destinations.count==5;}
- (void)registerDestination:(UIViewController *)controller atIndex:(NSInteger)index{
    NSParameterAssert(index>=0&&index<5&&controller!=nil);
    NSParameterAssert(!controller.parentViewController);
    NSParameterAssert(!self.destinations[@(index)]);
    self.destinations[@(index)]=controller;
    if(self.isViewLoaded && index==self.selectedIndex) [self selectDestination:index];
}
- (UIViewController *)visibleDestination{return self.activeController;}
- (BOOL)replaceDestination:(UIViewController *)controller atIndex:(NSInteger)index{
    if(!controller||index<0||index>=5||!self.destinations[@(index)]|| (controller.parentViewController&&controller!=self.activeController))return NO;
    for(NSNumber *key in self.destinations)if(key.integerValue!=index&&self.destinations[key]==controller)return NO;
    self.destinations[@(index)]=controller;if(self.isViewLoaded&&index==self.selectedIndex)return [self selectDestination:index];return YES;
}
- (BOOL)selectDestination:(NSInteger)index{
    UIViewController *next=self.destinations[@(index)];if(!next)return NO;
    if(!self.isViewLoaded){self.selectedIndex=index;return YES;}
    if(self.activeController!=next){
        UIViewController *old=self.activeController;
        [old willMoveToParentViewController:nil];[old.view removeFromSuperview];[old removeFromParentViewController];
        [self addChildViewController:next];[self.view insertSubview:next.view belowSubview:self.navigation];
        [next didMoveToParentViewController:self];self.activeController=next;
    }
    self.selectedIndex=index;self.navigation.selectedIndex=index;
    BOOL home=index==0&&[next.view isKindOfClass:DriftHomeView.class];
    self.overrideUserInterfaceStyle=(self.dark||home)?UIUserInterfaceStyleDark:UIUserInterfaceStyleLight;
    [self.navigation setLiquid:self.liquid dark:self.dark||home];[self.view setNeedsLayout];
    if(self.didSelectTab)self.didSelectTab(index);
    return YES;
}
- (void)applyLiquid:(BOOL)liquid dark:(BOOL)dark{
    self.liquid=liquid;self.dark=dark;
    BOOL home=self.selectedIndex==0&&[self.activeController.view isKindOfClass:DriftHomeView.class];
    self.overrideUserInterfaceStyle=(dark||home)?UIUserInterfaceStyleDark:UIUserInterfaceStyleLight;
    [self.navigation setLiquid:liquid dark:dark||home];
    [self.view setNeedsLayout];
}
- (void)setScenicImage:(UIImage *)image{[self loadViewIfNeeded];self.backdrop.image=image;}
- (DriftCutout)cutoutForWidth:(CGFloat)width{
    UIWindow *window=self.view.window;UIWindowScene *scene=window.windowScene;
    if(!scene||!UIInterfaceOrientationIsLandscape(scene.interfaceOrientation)||window.screen!=UIScreen.mainScreen||UIDevice.currentDevice.userInterfaceIdiom!=UIUserInterfaceIdiomPhone)return DriftCutoutUnknown;
    id<UICoordinateSpace> fixed=scene.screen.fixedCoordinateSpace;CGRect portrait=fixed.bounds;
    if(CGRectGetHeight(portrait)<=CGRectGetWidth(portrait)||fabs(CGRectGetHeight(portrait)-width)>2)return DriftCutoutUnknown;
    CGPoint top=[fixed convertPoint:CGPointMake(CGRectGetMidX(portrait),CGRectGetMinY(portrait)) toCoordinateSpace:self.view];
    CGPoint bottom=[fixed convertPoint:CGPointMake(CGRectGetMidX(portrait),CGRectGetMaxY(portrait)) toCoordinateSpace:self.view];
    if(bottom.x-top.x>width*.75)return DriftCutoutLeft;
    if(top.x-bottom.x>width*.75)return DriftCutoutRight;
    return DriftCutoutUnknown;
}
- (void)viewDidLayoutSubviews{
    [super viewDidLayoutSubviews];
    CGRect b=self.view.bounds;UIEdgeInsets s=self.view.safeAreaInsets;
    BOOL home=self.selectedIndex==0&&[self.activeController.view isKindOfClass:DriftHomeView.class];
    DriftLayout layout=DriftMakeLayout(b.size.width,b.size.height,(DriftInsets){s.top,s.left,s.bottom,s.right},[self cutoutForWidth:b.size.width],home);
    self.currentLayout=layout;
    self.view.backgroundColor=DriftColor(DriftBackground,self.dark,home);
    self.backdrop.hidden=!home;self.backdrop.frame=b;self.gradient.frame=b;
    self.gradient.startPoint=CGPointZero;self.gradient.endPoint=layout.landscape?CGPointMake(1,0):CGPointMake(0,1);
    UIColor *base=DriftColor(DriftBackground,YES,YES);
    if(home){
        if(layout.landscape){
            self.gradient.colors=@[(id)[base colorWithAlphaComponent:.91].CGColor,(id)[base colorWithAlphaComponent:.68].CGColor,(id)[base colorWithAlphaComponent:.30].CGColor];
            self.gradient.locations=@[@0,@.38,@1];
        }else{
            self.gradient.colors=@[(id)[base colorWithAlphaComponent:.27].CGColor,(id)[base colorWithAlphaComponent:.02].CGColor,(id)[base colorWithAlphaComponent:.46].CGColor,(id)[base colorWithAlphaComponent:.91].CGColor,(id)base.CGColor];
            self.gradient.locations=@[@0,@.14,@.29,@.53,@.75];
        }
    }else{self.gradient.colors=@[(id)DriftColor(DriftRaisedSurface,self.dark,NO).CGColor,(id)DriftColor(DriftBackground,self.dark,NO).CGColor];self.gradient.locations=@[@0,@.6];}
    [self.navigation setDriftLayout:layout];
    UIView *v=self.activeController.view;
    if([v isKindOfClass:DriftHomeView.class])[(DriftHomeView *)v setDriftLayout:layout];
    else {
        DriftRect r=layout.content;v.frame=CGRectMake(r.x,r.y,r.w,r.h);
        if([self.activeController isKindOfClass:DriftDownloadCenterViewController.class]){
            [(DriftDownloadCenterViewController *)self.activeController setDriftContentWidth:r.w];
            [v layoutIfNeeded];
        }else if([self.activeController isKindOfClass:DriftInstancesViewController.class]){
            [(DriftInstancesViewController *)self.activeController setDriftContentWidth:r.w];
            [v layoutIfNeeded];
        }else if([self.activeController isKindOfClass:DriftCatalogViewController.class]){
            [(DriftCatalogViewController *)self.activeController setDriftContentWidth:r.w];
            [v layoutIfNeeded];
        }else if([self.activeController isKindOfClass:DriftDownloadTabViewController.class]){
            [(DriftDownloadTabViewController *)self.activeController setDriftContentWidth:r.w];
            [v layoutIfNeeded];
        }else if([self.activeController isKindOfClass:DriftResourceManagerViewController.class]){
            [(DriftResourceManagerViewController *)self.activeController setDriftContentWidth:r.w];
            [v layoutIfNeeded];
        }else if([self.activeController isKindOfClass:DriftAIViewController.class]){
            [(DriftAIViewController *)self.activeController setDriftContentWidth:r.w];
            [v layoutIfNeeded];
        }else if([self.activeController isKindOfClass:DriftAccountsViewController.class]){
            [(DriftAccountsViewController *)self.activeController setDriftContentWidth:r.w];
            [v layoutIfNeeded];
        }else if([self.activeController isKindOfClass:DriftSettingsViewController.class]){
            [(DriftSettingsViewController *)self.activeController setDriftContentWidth:r.w];
            [v layoutIfNeeded];
        }
    }
    [self.view bringSubviewToFront:self.navigation];
}
- (BOOL)shouldAutorotate{return YES;}
- (UIStatusBarStyle)preferredStatusBarStyle{return (self.selectedIndex==0&&[self.activeController.view isKindOfClass:DriftHomeView.class])||self.dark?UIStatusBarStyleLightContent:UIStatusBarStyleDarkContent;}
- (BOOL)prefersStatusBarHidden{return self.currentLayout.landscape;}
@end
