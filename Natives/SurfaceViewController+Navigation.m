#import "CustomControlsViewController.h"
#import "LauncherPreferences.h"
#import "LauncherPreferencesViewController.h"
#import "PLProfiles.h"
#import "SurfaceViewController.h"
#import "GameMenuOverlayView.h"
#import "Drift/DriftGameQuickMenuView.h"
#import "DriftLiveSpecialSettings.h"
#import "Drift/DriftAppearance.h"
#import "glfw_keycodes.h"
#import "TrackedTextField.h"
#import "utils.h"
#import "ScreenUtils.h"
// ★ [MP-RESTORE] 联机恢复
#import "MultiplayerViewController.h"
#import "MultiplayerManager.h"
#import "TerracottaViewController.h"
#import <objc/runtime.h>

// 暴露 class extension 中的私有属性，供 category 使用
@interface SurfaceViewController()
@property(nonatomic) TrackedTextField *inputTextField;
@property(nonatomic) BOOL toggleHidden;
- (void)updateControlHiddenState:(BOOL)hide;
@end

// category 不能存储 ivar，用 associated object 实现 menuDimView
static const void *kAirControlsSessionKey = &kAirControlsSessionKey;
static const void *kMenuDimViewKey = &kMenuDimViewKey;

@interface SurfaceViewController(Navigation)
// FCL 风格菜单的背景遮罩（半透明黑色，点击关闭菜单）
@property(nonatomic) UIView *menuDimView;
@end

@implementation SurfaceViewController(Navigation)

- (void)setMenuDimView:(UIView *)menuDimView {
    objc_setAssociatedObject(self, kMenuDimViewKey, menuDimView, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (UIView *)menuDimView {
    return objc_getAssociatedObject(self, kMenuDimViewKey);
}

- (void)initCategory_Navigation {
    // FCL 安卓风格：菜单从底部弹出，游戏画面不缩小
    // 参照 FCL GameMenu.java / GameMenuView.kt 的底部弹出菜单样式
    self.menuArray = @[
        @"game.menu.force_close",          // 强制关闭
        @"game.menu.log_output",            // 日志输出
        @"game.menu.custom_controls",       // 按键布局编辑
        // ★ [MP-RESTORE] 恢复「联机 / 多人游戏」菜单项（原 index 3 ⇒ 其后各项 index +1）
        @"game.menu.multiplayer",           // 联机（陶瓦联机 Terracotta，右上角可切 ZeroTier）
        @"game.menu.toggle_stats",          // FPS/内存显示开关
        @"game.menu.toggle_controls",       // 隐藏/显示控制按钮
        @"game.menu.toggle_virtual_mouse",  // 虚拟鼠标开关
        @"game.menu.toggle_keyboard",       // 游戏内键盘
        @"game.menu.resolution",            // 分辨率调整
        @"Settings",                        // 设置
        @"Game window"                      // adaptive / immersive
    ];

    DriftGameQuickMenuView *menu=[[DriftGameQuickMenuView alloc]initWithFrame:CGRectZero];
    menu.hidden=YES;self.menuView=menu;
    __weak typeof(self) weakMenuHost=self;
    menu.actionHandler=^(NSInteger action){[weakMenuHost didSelectMenuItem:(int)action];[weakMenuHost airUpdateQuickValues];};
    menu.closeHandler=^{[weakMenuHost dismissMenu];};
    [self.view addSubview:menu];
    // FCL 风格：半透明背景遮罩（点击关闭菜单）
    self.menuDimView = [[UIView alloc] initWithFrame:self.view.bounds];
    self.menuDimView.backgroundColor = [UIColor colorWithRed:0 green:0 blue:0 alpha:0.16];
    self.menuDimView.alpha = 0;
    self.menuDimView.hidden = YES;
    UITapGestureRecognizer *dimTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismissMenu)];
    dimTap.cancelsTouchesInView = YES;
    [self.menuDimView addGestureRecognizer:dimTap];
    [self.view addSubview:self.menuDimView];
    // 确保菜单在遮罩之上
    [self.view bringSubviewToFront:self.menuView];

    // FCL/ZL2 风格悬浮按钮 + FPS/内存显示
    GameMenuOverlayView *overlay = [[GameMenuOverlayView alloc] initWithParentView:self.view];
    __weak typeof(self) weakSelf = self;
    overlay.onMenuButtonTapped = ^{
        [weakSelf toggleMenu];
    };
    overlay.onUtilityAction=^(NSInteger action){
        int key=action==0?GLFW_KEY_T:action==1?GLFW_KEY_E:GLFW_KEY_ESCAPE;
        CallbackBridge_nativeSendKey(key,0,1,0);CallbackBridge_nativeSendKey(key,0,0,0);
    };
    self.gameMenuOverlay = overlay;
}

/// 切换菜单显示状态（悬浮按钮点击触发）
- (void)toggleMenu {
    if (self.menuView.hidden) {
        [self showMenu];
    } else {
        [self dismissMenu];
    }
}

- (CGRect)airQuickMenuFrame {
    DriftGameGeometry g=[self airGameGeometry];CGRect viewport=CGRectMake(g.viewport.x,g.viewport.y,g.viewport.w,g.viewport.h);
    CGFloat w=MIN(426,MAX(160,viewport.size.width-16)),h=MIN(355,MAX(100,viewport.size.height-16));
    CGFloat x=g.railSide==DriftCutoutLeft?CGRectGetMinX(viewport)+8:g.railSide==DriftCutoutRight?CGRectGetMaxX(viewport)-w-8:CGRectGetMidX(viewport)-w/2;
    return CGRectMake(x,CGRectGetMidY(viewport)-h/2,w,h);
}
- (void)airUpdateQuickValues {
    if(![self.menuView isKindOfClass:DriftGameQuickMenuView.class])return;
    GameMenuOverlayView *overlay=(GameMenuOverlayView *)self.gameMenuOverlay;
    NSString *mode=self.airAdaptiveWindow?@"Adaptive":@"Immersive";
    if(self.airAdaptiveWindow!=getPrefBool(@"video.game_window_adaptive"))mode=@"Next launch";
    NSDictionary *values=@{@5:(self.toggleHidden||self.ctrlView.hidden)?@"Off":@"On",@4:overlay.statsLabelVisible?@"On":@"Off",@6:virtualMouseEnabled?@"On":@"Off",@10:mode,@8:[NSString stringWithFormat:@"%.0f%%",getPrefFloat(@"video.resolution")],@0:@"›"};
    [(DriftGameQuickMenuView *)self.menuView updateValues:values];
}
- (void)showMenu {
    self.menuView.frame=[self airQuickMenuFrame];[self airUpdateQuickValues];
    self.menuDimView.frame=self.view.bounds;self.menuDimView.hidden=NO;self.menuView.hidden=NO;
    [self.view bringSubviewToFront:self.menuDimView];[self.view bringSubviewToFront:self.menuView];
    self.menuView.alpha=0;self.menuView.transform=CGAffineTransformMakeScale(.98,.98);
    [UIView animateWithDuration:.18 animations:^{self.menuDimView.alpha=1;self.menuView.alpha=1;self.menuView.transform=CGAffineTransformIdentity;} completion:^(BOOL finished){
        [self setNeedsUpdateOfHomeIndicatorAutoHidden];[self setNeedsUpdateOfScreenEdgesDeferringSystemGestures];[self setNeedsStatusBarAppearanceUpdate];
    }];
}
- (void)dismissMenu {
    [UIView animateWithDuration:.16 animations:^{self.menuDimView.alpha=0;self.menuView.alpha=0;} completion:^(BOOL finished){
        self.menuView.hidden=YES;self.menuDimView.hidden=YES;
        [self setNeedsUpdateOfHomeIndicatorAutoHidden];[self setNeedsUpdateOfScreenEdgesDeferringSystemGestures];[self setNeedsStatusBarAppearanceUpdate];
    }];
}
- (void)actionWindowMode{
    [self dismissMenu];
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Game window" message:@"Adaptive fits the game around the display cutout. Immersive uses the entire screen. Changes apply the next time Minecraft starts." preferredStyle:UIAlertControllerStyleActionSheet];
    for(NSNumber *adaptive in @[@YES,@NO]){
        NSString *title=adaptive.boolValue?@"Adaptive":@"Immersive";
        if(adaptive.boolValue==getPrefBool(@"video.game_window_adaptive"))title=[@"✓ " stringByAppendingString:title];
        [alert addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){setPrefBool(@"video.game_window_adaptive",adaptive.boolValue);}]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    alert.popoverPresentationController.sourceView=self.view;
    alert.popoverPresentationController.sourceRect=CGRectMake(CGRectGetMidX(self.view.bounds),CGRectGetMidY(self.view.bounds),1,1);
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)setupCategory_Navigation {
    // FCL 风格：完全删除原来的右侧滑动调出菜单的方式
    // 不再注册 UIScreenEdgePanGestureRecognizer，菜单通过悬浮按钮触发
    // 保留空方法体，因为 SurfaceViewController.m 中通过 performSelector 调用
}

- (void)actionForceClose {
    UIAlertController* alert = [UIAlertController alertControllerWithTitle:nil
        message:localize(@"game.menu.confirm.force_close", nil)
        preferredStyle:UIAlertControllerStyleAlert];

    UIAlertAction* cancelAction = [UIAlertAction actionWithTitle:localize(@"Cancel", nil) style:UIAlertActionStyleDefault handler:nil];
    [alert addAction:cancelAction];

    UIAlertAction* okAction = [UIAlertAction actionWithTitle:localize(@"OK", nil) style:UIAlertActionStyleDestructive handler:^(UIAlertAction * action) {
        // ★ [MP-RESTORE] 联机恢复：强制关闭前清理联机资源（否则残留 SOCKS5 代理/端口转发/
        //   ZeroTier 网络/AMETHYST_SOCKS5_PROXY/PLProfiles.serverIp ⇒ "存档关闭后端口仍在"）。
        @try {
            [[MultiplayerManager sharedManager] stopAllMultiplayerServices];
            NSLog(@"[ForceClose] Multiplayer resources cleaned up");
        } @catch (NSException *e) {
            NSLog(@"[ForceClose] Exception while cleaning up multiplayer resources: %@", e);
        }

        // FCL 风格：直接退出，不再做缩小动画
        if (fatalExitGroup == nil) {
            exit(0);
        } else {
            dispatch_group_leave(fatalExitGroup);
        }
    }];
    [alert addAction:okAction];

    [self presentViewController:alert animated:YES completion:nil];
}

- (void)actionOpenCustomControls {
    [self dismissMenu];
    // Keep the active control views intact while editing. Loading files or
    // switching profiles cannot drop a held in-game button mid-session.
    DriftLiveSpecialSettings *settings=[DriftLiveSpecialSettings new];
    UINavigationController *nav=[UINavigationController new];
    nav.navigationBarHidden=YES;nav.modalPresentationStyle=UIModalPresentationFullScreen;nav.modalInPresentation=YES;
    settings.host=nav;settings.dark=YES;
    objc_setAssociatedObject(self,kAirControlsSessionKey,settings,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak typeof(self)weakSelf=self;__weak UINavigationController *weakNav=nav;
    settings.didOpenPage=^(UIViewController *page){
        UIViewController *container=[UIViewController new];container.view.backgroundColor=DriftColor(DriftBackground,YES,NO);
        [container addChildViewController:page];page.view.translatesAutoresizingMaskIntoConstraints=NO;[container.view addSubview:page.view];UILayoutGuide*g=container.view.safeAreaLayoutGuide;
        [NSLayoutConstraint activateConstraints:@[[page.view.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:10],[page.view.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-10],[page.view.topAnchor constraintEqualToAnchor:g.topAnchor constant:6],[page.view.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-6]]];
        [page didMoveToParentViewController:container];if(weakNav.viewControllers.count)[weakNav pushViewController:container animated:YES];else [weakNav setViewControllers:@[container] animated:NO];
    };
    __block BOOL changed=NO;
    settings.didChange=^{changed=YES;};
    settings.didReturnPage=^{if(weakNav.viewControllers.count>1){[weakNav popViewControllerAnimated:YES];return;}[weakNav dismissViewControllerAnimated:YES completion:^{if(weakSelf){objc_setAssociatedObject(weakSelf,kAirControlsSessionKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);if(changed){UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Controls saved" message:@"The new layout loads when you next start Minecraft. Your current session stays intact." preferredStyle:UIAlertControllerStyleAlert];[alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];[weakSelf presentViewController:alert animated:YES completion:nil];}}}];};
    [settings openRoute:@"controls-editor" field:@{}];[self presentViewController:nav animated:YES completion:nil];
}

- (void)actionOpenPreferences {
    [self dismissMenu];
    LauncherPreferencesViewController *vc = [[LauncherPreferencesViewController alloc] init];
    [self presentViewController:vc animated:YES completion:nil];
}

/// 游戏内打开联机界面（陶瓦联机，与 HMCL/FCL/ZL2 互通）
///
/// 对标 FCL 流程：启动游戏后通过悬浮球菜单进入联机界面，
/// 选择当房主（创建世界→开放局域网→输入端口→生成邀请码）
/// 或当房客（输入邀请码→加入网络→MC 多人游戏直连 127.0.0.1:25565）。
///
/// ★ [MP-RESTORE] 入口恢复（原 index 3）：当房主（创建世界→开放局域网→输入端口→生成邀请码）
/// 或当房客（输入邀请码→加入网络→MC 多人游戏直连 127.0.0.1:25565）。
- (void)actionOpenMultiplayer {
    [self dismissMenu];
    TerracottaViewController *vc = [[TerracottaViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    [self presentViewController:nav animated:YES completion:nil];
}

/// FCL 风格：隐藏/显示控制按钮（对应 FCL hide_all 开关）
- (void)actionToggleControls {
    self.toggleHidden = !self.toggleHidden;
    [self updateControlHiddenState:self.toggleHidden];
}

/// FCL 风格：切换虚拟鼠标（对应 FCL 鼠标分组 / ZL2 ControlMouse）
- (void)actionToggleVirtualMouse {
    if (!isGrabbing) {
        virtualMouseEnabled = !virtualMouseEnabled;
        self.mousePointerView.hidden = !virtualMouseEnabled;
        setPrefBool(@"control.virtmouse_enable", virtualMouseEnabled);
        [self setNeedsUpdateOfPrefersPointerLocked];
    }
}

/// FCL 风格：打开/关闭游戏内键盘（对应 FCL open_quick_input / ZL2 input_method）
- (void)actionToggleKeyboard {
    if (self.inputTextField.isFirstResponder) {
        [self.inputTextField resignFirstResponder];
        self.inputTextField.alpha = 1.0f;
    } else {
        [self.inputTextField becomeFirstResponder];
        self.inputTextField.text = @" ";
    }
}

/// FCL/ZL2 风格：调整游戏分辨率（对应 FCL window_scale / ZL2 resolutionRatio）
- (void)actionAdjustResolution {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:localize(@"game.menu.resolution", nil)
                                                                   message:localize(@"game.menu.resolution.message", nil)
                                                            preferredStyle:UIAlertControllerStyleActionSheet];

    NSArray *options = @[@25, @50, @75, @100, @125, @150];
    NSInteger currentValue = (NSInteger)getPrefFloat(@"video.resolution");
    for (NSNumber *value in options) {
        NSString *title = [NSString stringWithFormat:@"%ld%%", (long)value.intValue];
        if (value.intValue == currentValue) {
            title = [NSString stringWithFormat:@"✓ %@", title];
        }
        [alert addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            setPrefFloat(@"video.resolution", value.floatValue);
            [self updateSavedResolution];
        }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:localize(@"Cancel", nil) style:UIAlertActionStyleCancel handler:nil]];

    // iPad 适配
    alert.popoverPresentationController.sourceView = self.view;
    alert.popoverPresentationController.sourceRect = CGRectMake(self.view.bounds.size.width / 2, self.view.bounds.size.height / 2, 1, 1);

    [self presentViewController:alert animated:YES completion:nil];
}

- (void)actionOpenNavigationMenu {
    // FCL 风格：游戏内自定义按键的 SPECIALBTN_MENU 也触发底部弹出菜单
    [self toggleMenu];
}

- (UIRectEdge)preferredScreenEdgesDeferringSystemGestures {
    if (!self.menuView.hidden) {
        return 0;
    }
    return UIRectEdgeBottom | UIRectEdgeRight;
}

- (BOOL)prefersHomeIndicatorAutoHidden {
    return self.menuView.hidden &&
        getPrefBool(@"debug.debug_hide_home_indicator");
}

- (BOOL)prefersStatusBarHidden {
    return self.menuView.hidden;
}

- (void)didSelectMenuItem:(int)item {
    // ★ [MP-RESTORE] case 下标与 menuArray 一一对应（已恢复原 index 3 = 联机/多人游戏）。
    switch (item) {
        case 0: // 强制关闭
            [self actionForceClose];
            break;
        case 1: // 日志输出
            [self.logOutputView actionToggleLogOutput];
            break;
        case 2: // 按键布局编辑
            [self actionOpenCustomControls];
            break;
        case 3: // 联机（陶瓦联机 Terracotta，右上角可切 ZeroTier）
            [self actionOpenMultiplayer];
            break;
        case 4: // FPS/内存显示开关
            if ([self.gameMenuOverlay isKindOfClass:[GameMenuOverlayView class]]) {
                [(GameMenuOverlayView *)self.gameMenuOverlay toggleStatsLabel];
            }
            break;
        case 5: // 隐藏/显示控制按钮
            [self actionToggleControls];
            break;
        case 6: // 虚拟鼠标开关
            [self actionToggleVirtualMouse];
            break;
        case 7: // 游戏内键盘
            [self actionToggleKeyboard];
            break;
        case 8: // 分辨率调整
            [self actionAdjustResolution];
            break;
        case 9: // 设置
            [self actionOpenPreferences];
            break;
        case 10:
            [self actionWindowMode];
            break;
    }
}

- (void)viewWillTransitionToSize_Navigation:(CGRect)frame {
    self.menuView.frame=[self airQuickMenuFrame];
    self.menuDimView.frame=CGRectMake(0,0,frame.size.width,frame.size.height);
}

@end
