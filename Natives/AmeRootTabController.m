//
//  AmeRootTabController.m
//  ★ [ROOTTAB] 见头文件注释。
//
//  ★ 第 3 版(正经结构,和音乐 / LiveContainer / SideStore 同构):
//    根 = UITabBarController,5 个标签【各自是真页面】,统统交给 UIKit:
//      · 触摸:UIKit 自己管(不再手工塞视图、不再关交互 —— 上一版的坑)
//      · 生命周期:真子控制器 ⇒ viewWillAppear 等回调正常(修「JIT 一直检测中」)
//      · 横竖屏 / 安全区:UIKit 自己算
//    第 2 版把主页当"底衬"手工塞 subview ⇒ 触摸被容器吞、生命周期不走、JIT 不刷新,
//    用户实测一次性报了三个 bug —— 那条路已废弃。
//
#import "AmeRootTabController.h"
#import "LauncherRootViewController.h"
#import "LauncherRightPanelViewController.h"
#import "BackgroundManager.h"
#import "LauncherPreferences.h"
#import "PLAirLayoutPolicy.h"
#import <objc/message.h>
#import <math.h>
#import "utils.h"   // ★ [I18N] localize()
#import "ios_uikit_bridge.h"   // ★ [GAME-LANDSCAPE] 游戏方向锁状态查询(AmeGameLandscapeLockActive)
#import "DownloadViewController.h"
#import "VersionManagerViewController.h"
// ★ [TAB-INST-REVERT] 「实例」标签改回单页 ⇒ 本文件不再需要 LauncherCardLayoutViewController.h
//   (E1InstancesPanelView 不在这里实例化;类仍保留在 LauncherCardLayoutViewController.{h,m})。
#import "LauncherPreferencesViewController.h"
#import "AI/AISessionListViewController.h"
// ★ [MP-RESTORE] 联机入口
#import "TerracottaViewController.h"

NSString * const AmeTabTappedNotification = @"AmeTabTapped";   // ★ [ROOTTAB]

NSString * const PLAirRefinedLayoutDidChangeNotification = @"PLAirRefinedLayoutDidChange";

@interface PLAirRefinedController (Selection)
- (void)refreshRailSelection;
- (void)layoutForTabIndex:(NSUInteger)index;
@end

@interface AmeRootTabController () <UITabBarControllerDelegate>
@property(nonatomic, weak) PLAirRefinedController *refinedHost;
@property(nonatomic, readwrite) BOOL refinedLayoutActive;
@property(nonatomic, readwrite) BOOL refinedLaunchPanelVisible;
@end

// ★ [TAB-INST-REVERT] 已删除分段容器 InstancesTabViewController:「实例」标签(index 3)
//   恢复为单页 VersionManagerViewController(与 [TAB-CROSSTALK] 之前一致,带它自己的导航栈/返回键行为)。
//   E1 实例网格 E1InstancesPanelView 保留在 LauncherCardLayoutViewController.{h,m},
//   但当前无活宿主(全仓无人调 e1ShowInstancesPage)⇒ 不在「主页」或「实例」标签下占任何位置。

#pragma mark - ★ [TAB-OVERLAP] 零时长标签过渡(保证任一时刻只有一个页面视图)

/// ★ [TAB-OVERLAP] 让 UIKit 的标签切换【瞬时完成】,不做交叉淡入淡出。
/// 背景:系统默认的标签过渡是“容器快照淡入淡出”——过渡期间 from 页与 to 页同时存在。
/// 用户“连续快速点不同底栏按钮”时,前一次的过渡还没收尾、后一次已经叠上,
/// 于是两屏快照同时留在容器里 ⇒ 看到的就是“画面重叠 / 残影”。
/// 这里返回一个 0 时长的过渡器:旧页立刻移除、新页立刻挂上、随即 completeTransition,
/// 结构上任何时刻只有一个页面视图 ⇒ 连点也不可能重叠。
/// 只用公开 API;不动选中态、不动页面生命周期、不禁点。
@interface AmeTabInstantAnimator : NSObject <UIViewControllerAnimatedTransitioning>
@end

@implementation AmeTabInstantAnimator

- (NSTimeInterval)transitionDuration:(nullable id<UIViewControllerContextTransitioning>)transitionContext {
    return 0.0;
}

- (void)animateTransition:(id<UIViewControllerContextTransitioning>)transitionContext {
    UIView *container = transitionContext.containerView;
    UIViewController *fromVC = [transitionContext viewControllerForKey:UITransitionContextFromViewControllerKey];
    UIViewController *toVC   = [transitionContext viewControllerForKey:UITransitionContextToViewControllerKey];

    UIView *toView   = [transitionContext viewForKey:UITransitionContextToViewKey]   ?: (toVC ? toVC.view : nil);
    UIView *fromView = [transitionContext viewForKey:UITransitionContextFromViewKey] ?: (fromVC ? fromVC.view : nil);

    if (toView) {
        toView.frame = [transitionContext finalFrameForViewController:toVC];
        toView.alpha = 1.0;
        [container addSubview:toView];
    }
    if (fromView && fromView.superview == container) {
        [fromView removeFromSuperview];    // ★ 关键:旧页立刻撤,不留快照 ⇒ 不可能重叠
    }
    // 标签栏本身也是容器的兄弟视图:新页加到最上层后把它抬回来,别被内容盖住。
    for (UIView *sv in container.subviews) {
        if ([sv isKindOfClass:[UITabBar class]]) {
            [container bringSubviewToFront:sv];
        }
    }
    [transitionContext completeTransition:YES];
}

@end

@implementation AmeRootTabController
@synthesize refinedLayoutActive = _refinedLayoutActive;
@synthesize refinedLaunchPanelVisible = _refinedLaunchPanelVisible;

- (void)setSelectedIndex:(NSUInteger)selectedIndex {
    if (self.refinedLayoutActive && selectedIndex < self.viewControllers.count) [self.refinedHost layoutForTabIndex:selectedIndex];
    [super setSelectedIndex:selectedIndex];
    [self.refinedHost refreshRailSelection];
    [self.refinedHost.viewIfLoaded setNeedsLayout];
}

- (void)setSelectedViewController:(UIViewController *)selectedViewController {
    NSUInteger next = [self.viewControllers indexOfObjectIdenticalTo:selectedViewController];
    if (self.refinedLayoutActive && next < self.viewControllers.count) [self.refinedHost layoutForTabIndex:next];
    [super setSelectedViewController:selectedViewController];
    [self.refinedHost refreshRailSelection];
    [self.refinedHost.viewIfLoaded setNeedsLayout];
}

- (void)setRefinedLaunchPanelVisible:(BOOL)visible {
    if (_refinedLaunchPanelVisible == visible) return;
    _refinedLaunchPanelVisible = visible;
    [[NSNotificationCenter defaultCenter] postNotificationName:PLAirRefinedLayoutDidChangeNotification object:self];
}

- (void)setRefinedLayoutActive:(BOOL)active {
    if (_refinedLayoutActive == active) return;
    _refinedLayoutActive = active;
    SEL selector = NSSelectorFromString(@"setTabBarHidden:animated:");
    if ([self respondsToSelector:selector]) {
        ((void (*)(id, SEL, BOOL, BOOL))objc_msgSend)(self, selector, active, NO);
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:PLAirRefinedLayoutDidChangeNotification object:self];
}

/// 页面统一包进导航控制器:页面里若自己 push/present 也能正常工作
static UIViewController *AmeWrapInNav(UIViewController *vc) {
    if (!vc) return [[UIViewController alloc] init];
    if ([vc isKindOfClass:[UINavigationController class]]) return vc;
    return [[UINavigationController alloc] initWithRootViewController:vc];
}

+ (instancetype)tabControllerWithHomeViewController:(UIViewController *)home {
    AmeRootTabController *tbc = [[AmeRootTabController alloc] init];

    // ★ [I18N] 5 项:主页 · 下载 · AI · 实例 · 设置（★ 已按用户指示删掉「多人游戏」）
    // 标题经 localize 现取（键名 tab.*，四语同步在 Localizable.strings）；语言切换时
    // SceneDelegate 会重建根 UI，这里的标题自然跟新。
    NSArray<NSDictionary *> *items = @[
        @{@"t": localize(@"tab.home", @"主页"),      @"i": @"house.fill"},
        @{@"t": localize(@"tab.download", @"下载"),  @"i": @"arrow.down.circle.fill"},
        @{@"t": localize(@"tab.ai", @"AI"),          @"i": @"sparkles"},
        @{@"t": localize(@"tab.instances", @"实例"), @"i": @"square.stack.3d.up.fill"},
        @{@"t": localize(@"tab.settings", @"设置"),  @"i": @"gearshape.fill"},
    ];

    NSMutableArray<UIViewController *> *vcs = [NSMutableArray arrayWithCapacity:items.count];
    for (NSInteger i = 0; i < (NSInteger)items.count; i++) {
        UIViewController *content = nil;
        switch (i) {
            case 0: content = home ?: [[UIViewController alloc] init]; break;   // 主页 = 启动器现有全部界面
            // ★ [ROOTTAB-FIX] 下载 = 【下载实例】(DownloadViewController:版本/模组/光影/资源包…七标签),
            //   ★ 不包导航控制器 —— 包了会多一条导航栏,把内容整体压低(用户报"下载实例界面还是有点低")。
            case 1: content = [[DownloadViewController alloc] init]; break;
            case 2: content = [[AISessionListViewController alloc] init]; break;
            case 3: content = [[VersionManagerViewController alloc] init]; break;   // ★ [TAB-INST-REVERT] 实例标签 = 版本管理单页(恢复原状,无分段)
            case 4: content = [[LauncherPreferencesViewController alloc] init]; break;
            default: content = [[UIViewController alloc] init]; break;
        }

        // ★ [ROOTTAB-FIX] tabBarItem 必须设在【内容 VC】上:导航控制器会用它 push 栈顶页面的
        //   item 覆盖自己那个 —— 上一版设在 nav 上 ⇒ 第 3 个标签显示成了"会话列表"。
        content.tabBarItem = [[UITabBarItem alloc] initWithTitle:items[i][@"t"]
                                                          image:[UIImage systemImageNamed:items[i][@"i"]]
                                                  selectedImage:nil];
        content.tabBarItem.tag = i;
        content.tabBarItem.accessibilityLabel = items[i][@"t"];

        UIViewController *vc = AmeWrapInNav(content);   // ★ 全部包 nav:页面内要 push 子流程(见 RootVC:719 注释)
        [vcs addObject:vc];
    }
    tbc.viewControllers = vcs;
    tbc.selectedIndex = 0;
    tbc.delegate = tbc;

    // ★ 不设 UITabBarAppearance:设了就盖掉 iOS 26 系统玻璃
    return tbc;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    // 标签控制器自己的 view 透明(否则会盖出一片黑);壁纸由 window 与各页面负责
    self.view.backgroundColor = [UIColor clearColor];
}

#pragma mark - ★ [GAME-LANDSCAPE] 启动/游戏中锁横屏（根控制器层）

// 本类就是 App 的 window.rootViewController（SceneDelegate 装根），启动器各页住在它下面。
// 窗口场景方向 = 根控制器链的交集 ⇒ 这里收窄是「启动中」这段时间锁横屏的**决定性**一层。
// unlock 时返回 [super ...]（与改动前逐字一致：iPhone=allButUpsideDown / iPad=all），不改变原行为。
- (BOOL)shouldAutorotate {
    if (AmeGameLandscapeLockActive()) return NO;   // ★ [GAME-LANDSCAPE]
    return [super shouldAutorotate];
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    if (AmeGameLandscapeLockActive()) return UIInterfaceOrientationMaskLandscape;   // ★ [GAME-LANDSCAPE]
    return [super supportedInterfaceOrientations];
}

#pragma mark - UITabBarControllerDelegate

- (void)tabBarController:(UITabBarController *)tabBarController
 didSelectViewController:(UIViewController *)viewController {
    NSInteger idx = [tabBarController.viewControllers indexOfObject:viewController];
    if (idx == NSNotFound) return;
    [self.refinedHost refreshRailSelection];
    [self.refinedHost.viewIfLoaded setNeedsLayout];
    NSLog(@"[ROOTTAB] tap index=%ld", (long)idx);
    // 广播给关心导航的老代码(LauncherMenuViewController 等);页面本身由 UIKit 负责切
    [[NSNotificationCenter defaultCenter] postNotificationName:AmeTabTappedNotification
                                                       object:nil
                                                     userInfo:@{@"index": @(idx)}];
}

#pragma mark - ★ [TAB-OVERLAP] 底栏切换过渡

/// ★ [TAB-OVERLAP] 标签切换用 0 时长过渡(见 AmeTabInstantAnimator):
/// 连点底栏不同按钮时不再有“上一张快照未撤、下一张已上”的窗口 ⇒ 不重叠。
- (id<UIViewControllerAnimatedTransitioning>)tabBarController:(UITabBarController *)tabBarController
        animationControllerForTransitionFromViewController:(UIViewController *)fromViewController
                                          toViewController:(UIViewController *)toViewController {
    return [[AmeTabInstantAnimator alloc] init];
}

@end

#pragma mark - Refined landscape shell

@interface PLAirRefinedController ()
@property(nonatomic, strong, readwrite) AmeRootTabController *tabs;
@property(nonatomic, strong) LauncherRightPanelViewController *launchPanel;
@property(nonatomic, strong) UIView *rail;
@property(nonatomic, strong) UIView *center;
@property(nonatomic, strong) UIView *centerBacking;
@property(nonatomic, strong) UIView *railBacking;
@property(nonatomic, strong) UIView *panelBacking;
@property(nonatomic, strong) UIView *panelContainer;
@property(nonatomic, copy) NSArray<UIButton *> *railButtons;
@end

// The glass rim may disable clipping on its host to render a shadow.
// Keep that host separate from the permanent rounded content boundary.
static UIView *PLAirInstallGlassBacking(UIView *container) {
    UIView *backing = [[UIView alloc] initWithFrame:container.bounds];
    backing.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    backing.userInteractionEnabled = NO;
    for (UIView *surface in @[container, backing]) {
        surface.layer.cornerRadius = 22;
        surface.layer.cornerCurve = kCACornerCurveContinuous;
        surface.clipsToBounds = YES;
    }
    [container insertSubview:backing atIndex:0];
    return backing;
}

@implementation PLAirRefinedController

+ (BOOL)isSupported {
    // Public iOS 18 API; older systems retain their native tab layout.
    return [AmeRootTabController instancesRespondToSelector:NSSelectorFromString(@"setTabBarHidden:animated:")];
}

- (instancetype)initWithHome:(UIViewController *)home {
    self = [super init];
    if (self) {
        _launchPanel = [[LauncherRightPanelViewController alloc] init];
        _launchPanel.refinedLauncherPanel = YES;
        // Inject before building the tabs: UIKit may load the selected child immediately.
        ((LauncherRootViewController *)home).sharedRightPanelController = _launchPanel;
        _tabs = [AmeRootTabController tabControllerWithHomeViewController:home];
        _tabs.refinedHost = self;
    }
    return self;
}

- (void)loadView {
    self.view = [[UIView alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.view.backgroundColor = [UIColor clearColor];

    self.rail = [[UIView alloc] initWithFrame:CGRectZero];
    self.center = [[UIView alloc] initWithFrame:self.view.bounds];
    self.panelContainer = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 170, 360)];
    self.railBacking = PLAirInstallGlassBacking(self.rail);
    self.centerBacking = PLAirInstallGlassBacking(self.center);
    self.panelBacking = PLAirInstallGlassBacking(self.panelContainer);
    self.rail.hidden = YES;
    self.centerBacking.hidden = YES;
    self.panelContainer.hidden = YES;
    [self.view addSubview:self.center];
    [self.view addSubview:self.rail];
    [self.view addSubview:self.panelContainer];

    // Correct controller containment: never move UIKit's internal tab views.
    [self addChildViewController:self.tabs];
    self.tabs.view.frame = self.center.bounds;
    self.tabs.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.center addSubview:self.tabs.view];
    [self.tabs didMoveToParentViewController:self];

    // Exactly one panel, including in portrait. Hidden container has a legal size,
    // so existing download/JIT/launch constraints and observers stay intact.
    [self addChildViewController:self.launchPanel];
    self.launchPanel.view.frame = self.panelContainer.bounds;
    self.launchPanel.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.panelContainer addSubview:self.launchPanel.view];
    [self.launchPanel didMoveToParentViewController:self];

    NSArray<NSString *> *icons = @[@"house", @"arrow.down.to.line", @"sparkles", @"square.stack.3d.up", @"gearshape"];
    NSMutableArray<UIButton *> *buttons = [NSMutableArray arrayWithCapacity:icons.count];
    for (NSUInteger i = 0; i < icons.count; i++) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
        button.tag = i;
        UIImageSymbolConfiguration *symbol = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightRegular scale:UIImageSymbolScaleSmall];
        UINavigationController *nav = (UINavigationController *)self.tabs.viewControllers[i];
        button.accessibilityLabel = nav.viewControllers.firstObject.tabBarItem.accessibilityLabel ?: nav.tabBarItem.title;
        UIImageView *glyph = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:icons[i] withConfiguration:symbol]];
        glyph.contentMode = UIViewContentModeScaleAspectFit;
        UILabel *caption = [[UILabel alloc] init];
        caption.text = button.accessibilityLabel;
        caption.textAlignment = NSTextAlignmentCenter;
        caption.font = [UIFont systemFontOfSize:10 weight:UIFontWeightSemibold];
        caption.adjustsFontSizeToFitWidth = YES;
        caption.minimumScaleFactor = 0.72;
        caption.tag = 12012;
        UIStackView *content = [[UIStackView alloc] initWithArrangedSubviews:@[glyph, caption]];
        content.axis = UILayoutConstraintAxisVertical;
        content.alignment = UIStackViewAlignmentCenter;
        content.spacing = 3;
        content.userInteractionEnabled = NO;
        content.translatesAutoresizingMaskIntoConstraints = NO;
        [button addSubview:content];
        [NSLayoutConstraint activateConstraints:@[
            [content.centerXAnchor constraintEqualToAnchor:button.centerXAnchor],
            [content.centerYAnchor constraintEqualToAnchor:button.centerYAnchor],
            [content.widthAnchor constraintEqualToAnchor:button.widthAnchor constant:-4],
            [caption.widthAnchor constraintEqualToAnchor:content.widthAnchor],
            [glyph.widthAnchor constraintEqualToConstant:20],
            [glyph.heightAnchor constraintEqualToConstant:20]
        ]];
        button.layer.cornerRadius = 18;
        button.clipsToBounds = YES;
        button.layer.cornerCurve = kCACornerCurveContinuous;
        [button addTarget:self action:@selector(railTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.rail addSubview:button];
        [buttons addObject:button];
    }
    self.railButtons = buttons;
    [self refreshRailSelection];
    [self refreshCardAppearance];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshCardAppearance)
        name:@"BackgroundUIEffectChanged" object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshCardAppearance)
        name:@"LauncherAppearanceChanged" object:nil];
}

- (void)refreshCardAppearance {
    if (!self.isViewLoaded) return;
    for (UIView *card in @[self.railBacking, self.centerBacking, self.panelBacking]) {
        [[BackgroundManager sharedManager] applyEffectToView:card];
    }
    [self refreshRailSelection];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)railTapped:(UIButton *)button {
    NSUInteger index = (NSUInteger)button.tag;
    if (index >= self.tabs.viewControllers.count) return;
    BOOL reselected = self.tabs.selectedIndex == index;
    self.tabs.selectedIndex = index;
    UIViewController *vc = self.tabs.selectedViewController;
    if (reselected && [vc isKindOfClass:[UINavigationController class]]) {
        [(UINavigationController *)vc popToRootViewControllerAnimated:NO];
    }
    if (index == 0) {
        // Home's own nested account page is not a navigation-stack entry.
        [[NSNotificationCenter defaultCenter] postNotificationName:@"ShowHomePage" object:nil];
    }
    [self.tabs tabBarController:self.tabs didSelectViewController:vc];
    [self refreshRailSelection];
}

- (void)refreshRailSelection {
    UIColor *accent = accentColor() ?: [UIColor systemBlueColor];
    for (UIButton *button in self.railButtons) {
        BOOL selected = (NSUInteger)button.tag == self.tabs.selectedIndex;
        button.selected = NO; // The rail draws selection with its own tint and background.
        button.tintColor = selected ? accent : [UIColor secondaryLabelColor];
        button.backgroundColor = selected ? [accent colorWithAlphaComponent:0.18] : [UIColor clearColor];
        UILabel *caption = (UILabel *)[button viewWithTag:12012];
        caption.textColor = selected ? [UIColor labelColor] : [UIColor secondaryLabelColor];
        button.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
    }
}

- (PLAirNotchSide)physicalNotchSideForWidth:(CGFloat)width {
    UIWindow *window = self.view.window;
    UIWindowScene *scene = window.windowScene;
    if (!scene || !UIInterfaceOrientationIsLandscape(scene.interfaceOrientation) ||
        window.screen != UIScreen.mainScreen || ![[UIDevice.currentDevice.model lowercaseString] containsString:@"iphone"])
        return PLAirNotchUnknown;
    // Confirm this is a full-width screen, not an external display or a windowed
    // surface. The fixed screen coordinate space is always portrait-up.
    id<UICoordinateSpace> fixed = scene.screen.fixedCoordinateSpace;
    CGRect portrait = fixed.bounds;
    if (CGRectGetHeight(portrait) <= CGRectGetWidth(portrait) ||
        fabs(CGRectGetHeight(portrait) - width) > 2) return PLAirNotchUnknown;
    CGPoint top = [fixed convertPoint:CGPointMake(CGRectGetMidX(portrait), CGRectGetMinY(portrait))
                   toCoordinateSpace:self.view];
    CGPoint bottom = [fixed convertPoint:CGPointMake(CGRectGetMidX(portrait), CGRectGetMaxY(portrait))
                      toCoordinateSpace:self.view];
    return PLAirNotchSideFromFixedSpace(top.x, bottom.x, width);
}

- (void)viewWillLayoutSubviews {
    [super viewWillLayoutSubviews];
    [self layoutForTabIndex:self.tabs.selectedIndex];
}

- (void)layoutForTabIndex:(NSUInteger)index {
    CGRect b = self.view.bounds;
    UIEdgeInsets sa = self.view.safeAreaInsets;
    CGFloat w = CGRectGetWidth(b), h = CGRectGetHeight(b);
    PLAirNotchSide notch = [self physicalNotchSideForWidth:w];
    PLAirRefinedGeometry g = PLAirRefinedLayoutForTab(w, h, sa.top, sa.bottom, sa.left, sa.right, notch, 0); // Drift Home has one integrated launch area.
    // Do not display three panels over a temporarily unresolved scene orientation.
    BOOL active = g.active && self.view.window && UIInterfaceOrientationIsLandscape(self.view.window.windowScene.interfaceOrientation);
    BOOL changed = active != self.tabs.refinedLayoutActive;
    for (UINavigationController *nav in self.tabs.viewControllers) {
        if (![nav isKindOfClass:UINavigationController.class]) continue;
        UITabBarItem *item = nav.viewControllers.firstObject.tabBarItem;
        NSString *label = item.accessibilityLabel;
        if (!label.length) continue;
        NSString *title = label; // native tab bar owns compact text layout
        if (![item.title isEqualToString:title]) item.title = title;
    }
    if (!active) {
        [self.launchPanel setRefinedPanelVisible:NO];
        self.tabs.refinedLaunchPanelVisible = NO;
        self.rail.hidden = YES;
        self.panelContainer.hidden = YES;
        self.centerBacking.hidden = YES;
        self.center.frame = b;
        self.tabs.view.frame = self.center.bounds;
        if (changed) [self.tabs setRefinedLayoutActive:NO];
        return;
    }

    self.rail.frame = CGRectMake(g.left, g.top, g.railWidth, g.height);
    self.center.frame = CGRectMake(g.centerX, g.top, g.centerWidth, g.height);
    // Keep the hidden controller at its previous valid size, not a 0x0 frame.
    self.tabs.view.frame = self.center.bounds;
    [self.tabs.view setNeedsLayout];
    if (g.showPanel) {
        self.panelContainer.frame = CGRectMake(g.panelX, g.top, g.panelWidth, g.height);
        self.launchPanel.view.frame = self.panelContainer.bounds;
        [self.launchPanel setRefinedPanelVisible:YES];
    } else {
        [self.launchPanel setRefinedPanelVisible:NO];
    }
    self.panelContainer.hidden = !g.showPanel;
    if (changed) {
        self.rail.hidden = NO;
        self.centerBacking.hidden = index == 0;
        [self.tabs setRefinedLayoutActive:YES];
    }
    self.centerBacking.hidden = index == 0;
    self.tabs.refinedLaunchPanelVisible = g.showPanel;
    CGFloat slot = (g.height - 12) / MAX(1, self.railButtons.count);
    CGFloat buttonHeight = MAX(44, MIN(60, slot - 2));
    for (NSUInteger i = 0; i < self.railButtons.count; i++) {
        self.railButtons[i].frame = CGRectMake(4, 6 + i * slot + (slot - buttonHeight) / 2, g.railWidth - 8, buttonHeight);
    }
    [self refreshRailSelection];
}

- (void)viewSafeAreaInsetsDidChange {
    [super viewSafeAreaInsetsDidChange];
    [self.view setNeedsLayout];
}

- (void)viewWillTransitionToSize:(CGSize)size withTransitionCoordinator:(id<UIViewControllerTransitionCoordinator>)coordinator {
    [super viewWillTransitionToSize:size withTransitionCoordinator:coordinator];
    // Re-evaluate after rotation even when width and the two system insets are
    // identical (180-degree landscape rotation).
    [coordinator animateAlongsideTransition:^(id<UIViewControllerTransitionCoordinatorContext> context) {
        [self.view setNeedsLayout];
        [self.view layoutIfNeeded];
    } completion:^(id<UIViewControllerTransitionCoordinatorContext> context) {
        [self.view setNeedsLayout];
    }];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self.view setNeedsLayout];
}

- (BOOL)shouldAutorotate { return [self.tabs shouldAutorotate]; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return [self.tabs supportedInterfaceOrientations]; }
- (UIViewController *)childViewControllerForStatusBarStyle { return self.tabs; }
- (UIViewController *)childViewControllerForStatusBarHidden { return self.tabs; }

@end
