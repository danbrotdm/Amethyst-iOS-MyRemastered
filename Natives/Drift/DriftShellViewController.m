#import "DriftShellViewController.h"
#import "DriftAppearance.h"
#import "DriftVisualPolicy.h"
#include <stdlib.h>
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
#import <AVFoundation/AVFoundation.h>

@interface DriftShellViewController ()
@property(nonatomic,strong) NSMutableDictionary<NSNumber *,UIViewController *> *destinations;
@property(nonatomic,strong) DriftNavigationView *navigation;
@property(nonatomic,strong) UIImageView *backdrop;
@property(nonatomic,strong) CAGradientLayer *gradient;
@property(nonatomic,strong) UIImage *defaultScenic;
@property(nonatomic,strong) UIVisualEffectView *wallpaperBlur;
@property(nonatomic,strong) AVQueuePlayer *wallpaperPlayer;
@property(nonatomic,strong) AVPlayerLooper *wallpaperLooper;
@property(nonatomic,strong) AVPlayerLayer *wallpaperLayer;
@property(nonatomic,copy) NSURL *wallpaperURL;
@property(nonatomic) BOOL customWallpaper;
@property(nonatomic) CGFloat wallpaperOpacity;
@property(nonatomic,strong) UIImage *sampledWallpaper;
@property(nonatomic) CGFloat sampledAspect, sampledTop, sampledFocus, sampledBottom;
@property(nonatomic,strong) UIViewController *activeController;
@property(nonatomic,readwrite) NSInteger selectedIndex;
@property(nonatomic,readwrite) DriftLayout currentLayout;
@property(nonatomic,copy) NSArray<NSString *> *titles;
@property(nonatomic) BOOL liquid,dark;
@end

static int DriftCompareDouble(const void *a,const void *b){double x=*(const double *)a,y=*(const double *)b;return (x>y)-(x<y);}
static void DriftWallpaperAlphas(UIImage *image,CGFloat aspect,CGFloat *top,CGFloat *focus,CGFloat *bottom){
    if(!image||!image.size.width||!image.size.height||aspect<=0){*top=.62;*focus=.62;*bottom=.79;return;}
    const size_t side=48;size_t count=side*side;unsigned char pixels[48*48*4]={0};
    UIGraphicsImageRendererFormat *format=[UIGraphicsImageRendererFormat defaultFormat];format.scale=1;format.opaque=YES;
    CGSize canvas=CGSizeMake(side,side);UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:canvas format:format];
    UIImage *sample=[renderer imageWithActions:^(UIGraphicsImageRendererContext *context){
        [DriftColor(DriftBackground,YES,YES) setFill];UIRectFill(CGRectMake(0,0,side,side));
        CGFloat imageAspect=image.size.width/image.size.height;CGFloat rw=side,rh=side;
        if(imageAspect>aspect)rw=side*imageAspect/aspect;else rh=side*aspect/imageAspect;
        [image drawInRect:CGRectMake((side-rw)/2,(side-rh)/2,rw,rh)];
    }];
    CGColorSpaceRef color=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);CGContextRef ctx=CGBitmapContextCreate(pixels,side,side,8,side*4,color,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big);CGColorSpaceRelease(color);
    if(!ctx||!sample.CGImage){if(ctx)CGContextRelease(ctx);*top=.62;*focus=.62;*bottom=.79;return;}
    CGContextDrawImage(ctx,CGRectMake(0,0,side,side),sample.CGImage);CGContextRelease(ctx);
    // Use the 95th percentile of all cropped samples, conservatively covering
    // titles and controls anywhere in either orientation without dimming every image by default.
    double required[48*48];for(size_t i=0;i<count;i++)required[i]=DriftScrimAlpha(pixels[i*4],pixels[i*4+1],pixels[i*4+2],.23);
    qsort(required,count,sizeof(double),DriftCompareDouble);double alpha=required[(size_t)((count-1)*.95)];
    *top=alpha;*focus=MAX(.38,alpha);*bottom=MAX(.79,alpha);
}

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
    self.defaultScenic=path?[UIImage imageWithContentsOfFile:path]:nil;self.backdrop.image=self.defaultScenic;
    [self.view addSubview:self.backdrop];
    self.wallpaperBlur=[[UIVisualEffectView alloc]initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleRegular]];self.wallpaperBlur.hidden=YES;self.wallpaperBlur.userInteractionEnabled=NO;[self.view addSubview:self.wallpaperBlur];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(wallpaperActivityChanged) name:UIApplicationDidBecomeActiveNotification object:nil];[NSNotificationCenter.defaultCenter addObserver:self selector:@selector(pauseWallpaper) name:UIApplicationWillResignActiveNotification object:nil];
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
        if(old&&self.view.window&&!UIAccessibilityIsReduceMotionEnabled()){next.view.alpha=.92;[UIView animateWithDuration:.18 animations:^{next.view.alpha=1;}];}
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
- (void)setScenicImage:(UIImage *)image{[self loadViewIfNeeded];self.defaultScenic=image;if(!self.customWallpaper)self.backdrop.image=image;}
- (void)applyCustomBackground:(UIImage*)image videoURL:(NSURL*)videoURL opacity:(CGFloat)opacity blur:(CGFloat)blur{
    [self loadViewIfNeeded];self.customWallpaper=image!=nil||videoURL!=nil;self.wallpaperOpacity=MAX(.15,MIN(.95,opacity));self.wallpaperBlur.alpha=MAX(0,MIN(1,blur));self.wallpaperBlur.hidden=!self.customWallpaper||blur<=0;
    self.backdrop.image=image?:self.defaultScenic;
    BOOL same=videoURL&&[self.wallpaperURL isEqual:videoURL];
    if(!same){[self.wallpaperPlayer pause];[self.wallpaperLayer removeFromSuperlayer];self.wallpaperLayer=nil;self.wallpaperLooper=nil;self.wallpaperPlayer=nil;self.wallpaperURL=nil;
        if(videoURL.isFileURL){self.wallpaperURL=videoURL;self.wallpaperPlayer=[AVQueuePlayer new];self.wallpaperPlayer.muted=YES;self.wallpaperLooper=[AVPlayerLooper playerLooperWithPlayer:self.wallpaperPlayer templateItem:[AVPlayerItem playerItemWithURL:videoURL]];self.wallpaperLayer=[AVPlayerLayer playerLayerWithPlayer:self.wallpaperPlayer];self.wallpaperLayer.videoGravity=AVLayerVideoGravityResizeAspectFill;[self.backdrop.layer addSublayer:self.wallpaperLayer];}}
    [self wallpaperActivityChanged];[self.view setNeedsLayout];
}
- (void)pauseWallpaper{[self.wallpaperPlayer pause];}
- (void)wallpaperActivityChanged{if(self.viewIfLoaded.window&&UIApplication.sharedApplication.applicationState==UIApplicationStateActive)[self.wallpaperPlayer play];else [self.wallpaperPlayer pause];}
- (void)viewDidAppear:(BOOL)animated{[super viewDidAppear:animated];[self wallpaperActivityChanged];}
- (void)viewWillDisappear:(BOOL)animated{[super viewWillDisappear:animated];[self.wallpaperPlayer pause];}
- (void)dealloc{[NSNotificationCenter.defaultCenter removeObserver:self];[self.wallpaperPlayer pause];}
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
    self.backdrop.hidden=!home&&!self.customWallpaper;self.backdrop.frame=b;self.wallpaperBlur.frame=b;self.wallpaperLayer.frame=b;self.gradient.frame=b;
    self.gradient.startPoint=CGPointZero;self.gradient.endPoint=CGPointMake(0,1);
    UIColor *base=DriftColor(DriftBackground,YES,YES);
    if(self.customWallpaper&&!home){
        UIColor*overlay=DriftColor(DriftBackground,self.dark,NO);
        CGFloat opacity=MAX(self.wallpaperOpacity,self.dark?.62:.80);
        self.gradient.colors=@[(id)[overlay colorWithAlphaComponent:opacity].CGColor,(id)[overlay colorWithAlphaComponent:MIN(.96,opacity+.1)].CGColor];self.gradient.locations=@[@0,@1];
    }else if(home){
        if(self.customWallpaper){
            CGFloat aspect=b.size.height>0?b.size.width/b.size.height:1;
            UIImage *image=self.wallpaperURL?nil:self.backdrop.image;
            if(self.sampledWallpaper!=image||fabs(self.sampledAspect-aspect)>.01||self.sampledFocus<=0){
                self.sampledWallpaper=image;self.sampledAspect=aspect;CGFloat top=0,focus=0,bottom=0;DriftWallpaperAlphas(image,aspect,&top,&focus,&bottom);self.sampledTop=top;self.sampledFocus=focus;self.sampledBottom=bottom;
            }
            CGFloat top=self.sampledTop,focus=self.sampledFocus,bottom=MAX(self.sampledBottom,self.wallpaperOpacity);
            CGFloat scenic=MIN(focus,MAX(.12,top*.48));
            if(layout.landscape){self.gradient.colors=@[(id)[base colorWithAlphaComponent:top].CGColor,(id)[base colorWithAlphaComponent:focus].CGColor,(id)[base colorWithAlphaComponent:focus].CGColor,(id)[base colorWithAlphaComponent:bottom].CGColor];self.gradient.locations=@[@0,@.18,@.46,@1];}
            else{CGFloat titleStop=layout.shortDevice?.22:.34;self.gradient.colors=@[(id)[base colorWithAlphaComponent:top].CGColor,(id)[base colorWithAlphaComponent:top].CGColor,(id)[base colorWithAlphaComponent:(layout.shortDevice?focus:scenic)].CGColor,(id)[base colorWithAlphaComponent:focus].CGColor,(id)[base colorWithAlphaComponent:bottom].CGColor];self.gradient.locations=@[@0,@.14,@(MAX(.16,titleStop-.07)),@(titleStop),@1];}
        }else if(layout.landscape){
            self.gradient.colors=@[(id)[base colorWithAlphaComponent:.14].CGColor,(id)[base colorWithAlphaComponent:.22].CGColor,(id)[base colorWithAlphaComponent:.39].CGColor,(id)[base colorWithAlphaComponent:.63].CGColor,(id)[base colorWithAlphaComponent:.88].CGColor];
            self.gradient.locations=@[@0,@.14,@.29,@.56,@1];
        }else{
            self.gradient.colors=@[(id)[base colorWithAlphaComponent:.22].CGColor,(id)[base colorWithAlphaComponent:.03].CGColor,(id)[base colorWithAlphaComponent:.40].CGColor,(id)[base colorWithAlphaComponent:.88].CGColor,(id)base.CGColor];
            self.gradient.locations=@[@0,@.14,@.29,@.57,@.78];
        }
    }else{self.gradient.colors=@[(id)DriftColor(DriftRaisedSurface,self.dark,NO).CGColor,(id)DriftColor(DriftBackground,self.dark,NO).CGColor];self.gradient.locations=@[@0,@.6];}
    CGFloat glassTint=home&&self.customWallpaper?MIN(.82,MAX(.48,.48+(self.sampledTop-.23)*.86)):-1;
    [self.navigation setBackdropContrast:glassTint];[self.navigation setDriftLayout:layout];
    // Existing UIKit glass and wallpaper settings remain authoritative; the scrim
    // beneath the controls is what adapts to the sampled image.

    UIView *v=self.activeController.view;
    if([v isKindOfClass:DriftHomeView.class]){[(DriftHomeView *)v setBackdropContrast:glassTint];[(DriftHomeView *)v setDriftLayout:layout];}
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
