#import "config.h"
#import "utils.h"
#import "LauncherPreferences.h"
#import "PLPreferences.h"
#import "PLProfiles.h"
#import "UIKit+hook.h"
#import <CoreFoundation/CoreFoundation.h>
#import <os/proc.h>
#import <mach/mach.h>
#import <mach/task_info.h>
#import <TargetConditionals.h>
#import "PLAirMemoryPolicy.h"
#include <errno.h>
#include <stdlib.h>

static PLPreferences* pref;

void loadPreferences(BOOL reset) {
    assert(getenv("POJAV_HOME"));
    if (reset) {
        [pref reset];
    } else {
        pref = [[PLPreferences alloc] initWithAutomaticMigrator];
    }
}

void toggleIsolatedPref(BOOL forceEnable) {
    // 总是基于当前 POJAV_GAME_DIR 重新计算 instancePath。
    // POJAV_GAME_DIR 是符号链接（指向 $POJAV_HOME/instances/<current>），
    // 切换游戏目录时 changeSelectionTo 已更新该符号链接的目标。
    // 之前用 `if (!pref.instancePath)` 缓存了第一次设置的旧路径，
    // 导致切换目录后仍读取旧实例的 launcher_preferences.plist，
    // 用户必须重启启动器才能让 instancePath 重新计算。这里改为每次都刷新。
    pref.instancePath = [NSString stringWithFormat:@"%s/launcher_preferences.plist", getenv("POJAV_GAME_DIR")];
    [pref toggleIsolationForced:forceEnable];
}

#pragma mark - Task141 launch memory

// Adapted from upstream trae/agent-CCVvQr's MEM-VA approach. The estimated
// process limit is informative; a fresh remaining-memory reading still bounds
// the heap, even after a previous launch or under new memory pressure.
static int ame173_safeHeapCeilingMB(int deviceMB) {
    uint64_t available = os_proc_available_memory();
    uint64_t availableMB = available >> 20;
#if TARGET_OS_SIMULATOR
    // The simulator host can report no app-specific memory limit.
    if (available == 0 && deviceMB >= AirMinimumHeapMB) {
        int ceiling = (int)((int64_t)deviceMB * 6 / 10);
        NSLog(@"[AirMemory] Simulator: no app-specific limit; using %d MiB ceiling", ceiling);
        return ceiling >= AirMinimumHeapMB ? ceiling : 0;
    }
#endif
    // On real devices, zero can mean that the app has exceeded its limit.
    // Do not substitute a physical-RAM estimate or impose a minimum heap here.
    task_vm_info_data_t vmInfo = {0};
    mach_msg_type_number_t vmCount = TASK_VM_INFO_COUNT;
    bool footprintKnown = task_info(mach_task_self(), TASK_VM_INFO,
        (task_info_t)&vmInfo, &vmCount) == KERN_SUCCESS && vmCount >= TASK_VM_INFO_REV1_COUNT;
    uint64_t footprintMB = footprintKnown ? (vmInfo.phys_footprint >> 20) : 0;
    int ceiling = airMemoryHeapCeilingMB(availableMB, footprintMB, footprintKnown, deviceMB);
    if (footprintKnown) {
        NSLog(@"[AirMemory] Estimated process limit=%llu MiB (remaining=%llu, footprint=%llu); safe heap ceiling=%d MiB",
              (unsigned long long)airMemoryEstimatedLimitMB(availableMB, footprintMB),
              (unsigned long long)availableMB, (unsigned long long)footprintMB, ceiling);
    } else {
        NSLog(@"[AirMemory] Remaining=%llu MiB (footprint unavailable); safe heap ceiling=%d MiB",
              (unsigned long long)availableMB, ceiling);
    }
    return ceiling;
}

int ame141_currentLaunchAllocMem(void) {
    uint64_t deviceMemoryMB = NSProcessInfo.processInfo.physicalMemory >> 20;
    int deviceMB = deviceMemoryMB > INT_MAX ? INT_MAX : (int)deviceMemoryMB;
    int64_t requestedMB;
    NSDictionary *profile=PLProfiles.current.selectedProfile;
    id autoOverride=profile[@"autoRam"];BOOL automatic=[autoOverride respondsToSelector:@selector(boolValue)]?[autoOverride boolValue]:getPrefBool(@"java.auto_ram");
    if (automatic) {
        // Flux 同款修复：jetsam 上限有两条抬升路径——越狱的
        // com.apple.private.memorystatus，以及带 profile 签名的
        // com.apple.developer.kernel.increased-memory-limit。只查前者会把正确
        // entitled 的包按无 entitlement 的 0.25 算，小堆在加载界面静默 GC 空转。
        BOOL raisedCeiling = getEntitlementValue(@"com.apple.private.memorystatus")
            || getEntitlementValue(@"com.apple.developer.kernel.increased-memory-limit");
        CGFloat autoRatio = raisedCeiling ? 0.5 : 0.25;
        requestedMB = (int64_t)roundf(deviceMB * autoRatio);
        NSLog(@"[Task141] launch memory from auto ratio %.2f x %dMB = %d MB", autoRatio, deviceMB, (int)requestedMB);
    } else {
        id memory=profile[@"allocatedMemory"];requestedMB=[memory respondsToSelector:@selector(longLongValue)]&&[memory longLongValue]>0?[memory longLongValue]:getPrefInt(@"java.allocated_memory");
        NSLog(@"[Task141] launch memory from preference java.allocated_memory = %lld MB", (long long)requestedMB);
    }
    // 调试/A-B 覆盖：AMETHYST_MEM_MB=<n> 直接指定 -Xmx，无需改设置页。
    const char *forcedMB = getenv("AMETHYST_MEM_MB");
    if (forcedMB && forcedMB[0]) {
        char *end = NULL;
        errno = 0;
        long long forced = strtoll(forcedMB, &end, 10);
        if (errno == 0 && end != forcedMB && *end == '\0' && forced > 0) {
            NSLog(@"[Task141] launch memory overridden by AMETHYST_MEM_MB: %lld MB -> %lld MB", (long long)requestedMB, forced);
            requestedMB = forced;
        }
    }
    int allocmem = airMemoryRequestedMB(requestedMB, deviceMB);

    // 只在超过设备安全堆顶时向下钳制（Air Task173）。
    // 绝不能把健康值压小：上一版 "物理内存 × 0.70 − 1024" 会把 iPhone X 上
    // 任何 > 953 MB 的设置硬压到 953 MB，反而制造内存不足。
    //
    // [fix/memorystatus-gate] 带 com.apple.private.memorystatus entitlement 的
    // 构建【不钳】：SurfaceViewController 的 updateJetsamControl 会用
    // memorystatus_control 把 jetsam 任务限额提到 allocmem + 1024（Air 同款，
    // 越狱设备实证可设：Air 日志 "Successfully set Jetsam task limit
    // (allocmem=1129 MB, limit=2153 MB)"）。此时钳制反而有害——用户按 Air
    // 习惯手动调大实例内存（如 1129MB）会被压回 ceiling，制造
    // limit 偏低的低顶。无 entitlement（限额提不上去，只能吃系统默认）时
    // 保持钳制作为安全网。
    const char *noClamp = getenv("AMETHYST_MEM_NO_CLAMP");
    bool canRaiseJetsamLimit = getEntitlementValue(@"com.apple.private.memorystatus");
    if (!(noClamp && noClamp[0] == '1') && !canRaiseJetsamLimit) {
        int ceiling = ame173_safeHeapCeilingMB(deviceMB);
        if (allocmem > ceiling) {
            NSLog(@"[Task173] launch memory %dMB exceeds safe ceiling %dMB -- clamping (preference on disk preserved)", allocmem, ceiling);
            allocmem = ceiling;
        }
    } else if (canRaiseJetsamLimit) {
        NSLog(@"[Task173] memorystatus entitlement present -- jetsam limit will be raised to %d MB (allocmem %d + 1024 native); heap clamp bypassed", allocmem + 1024, allocmem);
    }
    NSLog(@"[Task141] final launch memory = %d MB (device %d MB)", allocmem, deviceMB);
    return allocmem;
}

#pragma mark Download source migration

/// 一次性迁移：旧键 general.download_source → 新版 4 个分类镜像策略键
///
/// 迁移规则：
///   official            → 4 键全部 official_first（官方优先）
///   bmclapi / mcim      → 4 键全部 mirror_first（镜像优先）
///     （bmclapi 与 mcim 都是"走国内镜像"的用户意愿：bmclapi 覆盖文件/加载器、
///       mcim 覆盖资源搜索/下载，新模型中 PLMirrorCenter 已按资源类型把
///       mirror_first 映射到对应镜像体系，故统一保留"走镜像"意愿）
///
/// 执行条件：旧键存在 且 未迁移过（哨兵键 download.sourceMigrated）。
/// 说明：4 个新键在 PLPreferences defaults 中注册了默认值 official_first，
/// 加载后无法通过"键是否为 nil"区分默认值与用户设置，故用哨兵键保证一次性；
/// 哨兵也避免了"用户手动把新键改回 official_first 后，下次启动被旧键再次覆盖"。
///
/// 迁移完成后保留旧键不删（向后兼容：尚未切换到 PLMirrorCenter 的旧读取方仍可使用）。
void migrateDownloadSourcePreferences(void) {
    if ([getPrefObject(@"download.sourceMigrated") boolValue]) return;

    NSString *legacy = getPrefObject(@"general.download_source");
    if (![legacy isKindOfClass:[NSString class]] || legacy.length == 0) return;

    // bmclapi / mcim 均视为镜像意图，其余值（official / 未知）按官方优先处理
    BOOL mirrorFirst = [legacy isEqualToString:@"bmclapi"] || [legacy isEqualToString:@"mcim"];
    NSString *value = [legacy isEqualToString:@"auto"] ? @"auto" : (mirrorFirst ? @"mirror_first" : @"official_first");

    NSArray<NSString *> *newKeys = @[
        @"download.fileSource",
        @"download.assetSearchSource",
        @"download.assetDownloadSource",
        @"download.modLoaderSource"
    ];
    for (NSString *key in newKeys) {
        // Preserve an already selected per-category policy.
        NSString *current = getPrefObject(key);
        if (![current isEqualToString:@"official_first"] && ![current isEqualToString:@"mirror_first"]) {
            setPrefObject(key, value);
        }
    }
    setPrefObject(@"download.sourceMigrated", @YES);
    NSLog(@"[Preferences] Migrated general.download_source(%@) -> %@ for 4 mirror policy keys", legacy, value);
}

id getPrefObject(NSString *key) {
    return [pref getObject:key];
}
BOOL getPrefBool(NSString *key) {
    return [getPrefObject(key) boolValue];
}

#pragma mark - ★ [UI-LAYOUT-MIGRATE] / [TC-MOVEVIEW-MIGRATE] 统一解析函数

/// ★ [UI-LAYOUT-MIGRATE] UI 布局唯一解析函数。
/// 返回 @"vs"（标准，LauncherRootViewController）或 @"card"（卡片，LauncherCardLayoutViewController）。
/// 按【物理机型】判定，不读遗留的 general.ui_layout —— 该键的值已在启动最早期被
/// PLPreferences 迁移（iPhone 上的 card 主动写回 vs）。若今后确需读该键，请只在本
/// 函数内读，让所有调用方（SceneDelegate 等）走同一解析口径，避免"各读各的"。
NSString *ameResolveUILayout(void) {
    NSString *model = [[UIDevice currentDevice].model lowercaseString];
    BOOL isPad = [model containsString:@"ipad"];
    if (!isPad && !([model containsString:@"iphone"] || [model containsString:@"ipod"])) {
        // 未识别机型（模拟器）：idiom 兜底（此时 hook 尚未按机型分叉）。
        isPad = (UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPad);
    }
    return isPad ? @"card" : @"vs";
}

/// ★ [TC-MOVEVIEW-MIGRATE] 「视角摇晃/移动视角」唯一解析函数。
/// 该功能已移除：无论存量 control.mod_touch_moveview_enable 存什么，一律返回 NO。
/// 启动迁移（PLPreferences）已把库里的 enable 主动写回 disable；这里是运行期口径保证，
/// 防止迁移前已构造的会话 / 竞态 / 未落盘值漏网，并统一所有读取方。
BOOL ameResolveTouchMoveViewEnabled(void) {
    if (getPrefBool(@"control.mod_touch_moveview_enable")) {
        NSLog(@"[TC-MOVEVIEW] legacy control.mod_touch_moveview_enable=enable ignored at runtime (feature removed) -> disabled");
    }
    return NO;
}
float getPrefFloat(NSString *key) {
    return [getPrefObject(key) floatValue];
}
NSInteger getPrefInt(NSString *key) {
    return [getPrefObject(key) intValue];
}

void setPrefObject(NSString *key, id value) {
    [pref setObject:key value:value];
}
void setPrefBool(NSString *key, BOOL value) {
    setPrefObject(key, @(value));
}
void setPrefFloat(NSString *key, float value) {
    setPrefObject(key, @(value));
}
void setPrefInt(NSString *key, NSInteger value) {
    setPrefObject(key, @(value));
}
void setPrefString(NSString *key, NSString *value) {  // 新增
    setPrefObject(key, value);
}

void resetWarnings() {
    for (int i = 0; i < pref.globalPref[@"warnings"].count; i++) {
        NSString *key = pref.globalPref[@"warnings"].allKeys[i];
        pref.globalPref[@"warnings"][key] = @YES;
    }
}

#pragma mark Accent Color

/// 将 hex 字符串（如 "429CF5" 或 "#429CF5"）解析为 UIColor，失败返回 nil
static UIColor *colorFromHex(NSString *hex) {
    if (![hex isKindOfClass:[NSString class]] || hex.length == 0) return nil;
    NSString *clean = [hex stringByReplacingOccurrencesOfString:@"#" withString:@""];
    unsigned int rgb = 0;
    NSScanner *scanner = [NSScanner scannerWithString:clean];
    if (![scanner scanHexInt:&rgb]) return nil;
    return [UIColor colorWithRed:((rgb >> 16) & 0xFF) / 255.0
                           green:((rgb >> 8) & 0xFF) / 255.0
                            blue:(rgb & 0xFF) / 255.0
                           alpha:1.0];
}

UIColor *accentColor(void) {
    // 优先读取用户自定义主题强调色，未设置则回退到默认蓝 #429CF5
    NSString *hex = getPrefObject(@"general.accent_color");
    UIColor *custom = colorFromHex(hex);
    if (custom) return custom;
    // 默认蓝 RGB(0.26, 0.63, 0.96) = #429CF5
    return [UIColor colorWithRed:0.26 green:0.63 blue:0.96 alpha:1.0];
}

#pragma mark Safe area

CGRect getSafeArea(CGRect screenBounds) {
    UIEdgeInsets safeArea = UIEdgeInsetsFromString(getPrefObject(@"control.control_safe_area"));
    if (screenBounds.size.width < screenBounds.size.height) {
        safeArea = UIEdgeInsetsMake(safeArea.right, safeArea.top, safeArea.left, safeArea.bottom);
    }
    return UIEdgeInsetsInsetRect(screenBounds, safeArea);
}

void setSafeArea(CGSize screenSize, CGRect frame) {
    UIEdgeInsets safeArea;
    // TODO: make safe area consistent across opposite orientations?
    if (screenSize.width < screenSize.height) {
        safeArea = UIEdgeInsetsMake(
            frame.origin.x,
            screenSize.height - CGRectGetMaxY(frame),
            screenSize.width - CGRectGetMaxX(frame),
            frame.origin.y);
    } else {
        safeArea = UIEdgeInsetsMake(
            frame.origin.y,
            frame.origin.x,
            screenSize.height - CGRectGetMaxY(frame),
            screenSize.width - CGRectGetMaxX(frame));
    }
    setPrefObject(@"control.control_safe_area", NSStringFromUIEdgeInsets(safeArea));
}

UIEdgeInsets getDefaultSafeArea() {
    UIEdgeInsets safeArea = UIApplication.sharedApplication.windows.firstObject.safeAreaInsets;
    CGSize screenSize = UIScreen.mainScreen.bounds.size;
    if (screenSize.width < screenSize.height) {
        safeArea.left = safeArea.top;
        safeArea.right = safeArea.bottom;
    }
    safeArea.top = safeArea.bottom = 0;
    return safeArea;
}

#pragma mark Java runtime

// ★ [JRE-NEST] 判断一个目录是否是**可用的 JRE 根**。
//   iOS 的 JRE 没有 bin/java(打包时被删)，判据是 release + lib/server/libjvm.dylib。
static BOOL ameJREHomeLooksValid(NSString *dir) {
    if (dir.length == 0) return NO;
    NSFileManager *fm = NSFileManager.defaultManager;
    return [fm fileExistsAtPath:[dir stringByAppendingPathComponent:@"release"]] &&
           [fm fileExistsAtPath:[dir stringByAppendingPathComponent:@"lib/server/libjvm.dylib"]];
}

// ★ [JRE-NEST] 归一化层级：解包若“多套一层”(如 java-8-openjdk/jre8-…/lib/…)，
//   直接返回 java-8-openjdk 会得到死路径(目录在、libjvm 不在) ⇒ 运行期读不到 JRE。
//   这里向下探测一层并自动纠正；仍找不到就打印实际布局并返回 nil(明确报错，不静默)。
static NSString *ameNormalizeJREHome(NSString *dir) {
    if (ameJREHomeLooksValid(dir)) return dir;
    NSError *err = nil;
    NSArray<NSString *> *subs = [NSFileManager.defaultManager contentsOfDirectoryAtPath:dir error:&err];
    for (NSString *sub in subs) {
        NSString *cand = [dir stringByAppendingPathComponent:sub];
        BOOL isDir = NO;
        if ([NSFileManager.defaultManager fileExistsAtPath:cand isDirectory:&isDir] && isDir &&
            ameJREHomeLooksValid(cand)) {
            NSLog(@"★ [JRE-NEST] 归一化 JRE 层级: %@ -> %@", dir, cand);
            return cand;
        }
    }
    NSLog(@"★ [JRE-NEST] ERROR: %@ 缺 release / lib/server/libjvm.dylib，实际布局:", dir);
    for (NSString *s in subs) NSLog(@"★ [JRE-NEST]     %@", s);
    return nil;
}

NSString* getSelectedJavaHome(NSString* defaultJRETag, int minVersion) {
    NSDictionary *pref = getPrefObject(@"java.java_homes");
    NSDictionary<NSString *, NSString *> *selected = pref[@"0"];
    NSString *selectedVer = selected[defaultJRETag];
    if (minVersion > selectedVer.intValue) {
        NSArray *sortedVersions = [pref.allKeys valueForKeyPath:@"self.integerValue"];
        sortedVersions = [sortedVersions sortedArrayUsingSelector:@selector(compare:)];
        BOOL found = NO;
        for (NSNumber *version in sortedVersions) {
            if (version.intValue >= minVersion) {
                selectedVer = version.stringValue;
                found = YES;
                break;
            }
        }
        // 修复：原代码在找不到满足 minVersion 的 runtime 时 selectedVer 仍为初始值（如 "17"），
        // 导致 if (!selectedVer) 永远为假，静默降级到 Java 17 启动 26.x 等新版本时必然崩溃。
        if (!found) {
            NSLog(@"Error: requested Java >= %d was not installed! (available: %@)", minVersion, sortedVersions);
            return nil;
        }
    }

    id selectedDir = pref[selectedVer];
    if ([selectedDir isEqualToString:@"internal"]) {
        selectedDir = [NSString stringWithFormat:@"%@/java_runtimes/java-%@-openjdk", NSBundle.mainBundle.bundlePath, selectedVer];
    } else {
        selectedDir = [NSString stringWithFormat:@"%s/java_runtimes/%@", getenv("POJAV_HOME"), selectedDir];
    }

    if ([NSFileManager.defaultManager fileExistsAtPath:selectedDir]) {
        // ★ [JRE-NEST] 目录存在 ≠ 是可用的 JRE 根：探测真身(release+libjvm)并自动纠正一层嵌套。
        NSString *normalized = ameNormalizeJREHome(selectedDir);
        if (normalized) return normalized;
        NSLog(@"★ [JRE-NEST] selected runtime invalid: %@", selectedDir);
        return nil;
    } else {
        NSLog(@"Error: selected runtime for %@ does not exist: %@", defaultJRETag, selectedDir);
        return nil;
    }
}

#pragma mark Renderer

// 可选渲染器是否真的可用：对应的 dylib 必须已经打进 app 的 Frameworks 目录。
//
// 为什么需要这个判断：Mithril 的 libmithril.dylib 是预编译产物（需另外下载），
// MobileGL 的 libMobileGL.dylib 默认不构建（源码体积大、编译慢，属可选依赖）。
// 若把不存在的渲染器列进选择器，用户选中后 dlopen 失败，gl_bridge.m 的
// dlsym_EGL() 直接返回 false，启动器弹不出有意义的错误，排查成本很高。
// 因此按实际存在与否过滤：缺哪个 dylib 就不显示哪个选项。
static BOOL rendererLibraryExists(NSString *fileName) {
    if (fileName.length == 0) return NO;
    NSString *path = [NSBundle.mainBundle.bundlePath
        stringByAppendingPathComponent:[@"Frameworks" stringByAppendingPathComponent:fileName]];
    return [[NSFileManager defaultManager] fileExistsAtPath:path];
}

// 候选渲染器表：key / 显示名 / 对应的 dylib 文件（为空表示始终可用）。
// keys 与 names 由同一份表生成，避免两处手改导致下标错位。
static NSArray<NSDictionary *> *rendererCandidates(void) {
    return @[
        @{@"key": @"auto",
          @"name": localize(@"preference.title.renderer.debug.auto", nil),
          @"file": @""},
        @{@"key": @ RENDERER_NAME_GL4ES,
          @"name": localize(@"preference.title.renderer.debug.gl4es", nil),
          @"file": @ RENDERER_NAME_GL4ES},
        @{@"key": @ RENDERER_NAME_MTL_ANGLE,
          @"name": localize(@"preference.title.renderer.debug.angle", nil),
          @"file": @ RENDERER_NAME_MTL_ANGLE},
        @{@"key": @ RENDERER_NAME_MOBILEGLUES,
          @"name": localize(@"preference.title.renderer.debug.mg", nil),
          @"file": @ RENDERER_NAME_MOBILEGLUES},
        @{@"key": @ RENDERER_NAME_VK_ZINK,
          @"name": localize(@"preference.title.renderer.debug.zink", nil),
          @"file": @ RENDERER_NAME_VK_ZINK},
        @{@"key": @ RENDERER_NAME_LTW,
          @"name": localize(@"preference.title.renderer.debug.ltw", nil),
          @"file": @ RENDERER_NAME_LTW},
        @{@"key": @ RENDERER_NAME_VULKAN,
          @"name": localize(@"preference.title.renderer.debug.vulkan", nil),
          @"file": @ RENDERER_NAME_VULKAN},
        // Mithril (libmithril.dylib) 入口已停用：MobileGL 已可正常工作，
        // 不再需要维护 Mithril 这条转译路径（其 dylib 需单独预编译）。
        // @{@"key": @ RENDERER_NAME_MITHRIL,
        //   @"name": localize(@"preference.title.renderer.debug.mithril", nil),
        //   @"file": @ RENDERER_NAME_MITHRIL},
        @{@"key": @ RENDERER_NAME_MOBILEGL,
          @"name": localize(@"preference.title.renderer.debug.mobilegl", nil),
          @"file": @ RENDERER_NAME_MOBILEGL},
        @{@"key": @ RENDERER_NAME_MOBILEGL_GLES,
          @"name": localize(@"preference.title.renderer.debug.mobilegl_gles", nil),
          @"file": @ RENDERER_NAME_MOBILEGL_GLES},
        // SimpleFPEWrapper（独立选项）：固定管线 (GL 1.x) 仿真层，仅供 <= 1.16.x。
        // 与上面的叠加开关（video.sfpew_overlay）的区别：叠加是"选中某个 GLES 后端
        // 再被 SFPEW 顶替"，这里是直接把 SFPEW 选为渲染器，后端由
        // AMETHYST_SFPEW_BACKEND 指定（缺省 libmobileglues.dylib）。
        // 两者最终的环境变量形态一致，只是入口不同。
        @{@"key": @ RENDERER_NAME_SFPEW,
          @"name": localize(@"preference.title.renderer.debug.sfpew", nil),
          @"file": @ RENDERER_NAME_SFPEW},
        // Metal（metallum / MetalUniversal）：原生 Metal 后端，对应 dylib 为
        // libmetallum.dylib（由 metallum agent jar 在运行期解出到 App.app/Frameworks，
        // 见 utils.h RENDERER_NAME_METAL 与 JavaLauncher.m 置 AMETHYST_METAL=1 的分支）。
        // 刻意追加在表末：已有 profile / 全局偏好里存的 renderer 值（libxxx.dylib）
        // 在 pick 控件里按下标配对，插到中间会让这些已存值显示错位。
        @{@"key": @ RENDERER_NAME_METAL,
          @"name": localize(@"preference.title.renderer.debug.metal", nil),
          @"file": @ RENDERER_NAME_METAL},
        // ★ [RENDERER-GAP] 队友仓库（Gsjsjzhznsz/Air-Minecraft-iOS-Launcher）有而我们
        // 没有的渲染器入口。全部追加在表末：既有的 profile/全局偏好里存的渲染器值
        // （libxxx.dylib）在 pick 控件里按下标配对，追加在末尾不会让任何既有下标错位。
        // 这些 dylib 由 Makefile dep_* / CMake 目标构建，availableRendererCandidates()
        // 的存在性过滤会把缺失的隐藏 —— 构建失败/裁剪时不会显示一个点了就崩的选项。
        @{@"key": @ RENDERER_NAME_VGPU,
          @"name": localize(@"preference.title.renderer.debug.vgpu", nil),
          @"file": @ RENDERER_NAME_VGPU},
        @{@"key": @ RENDERER_NAME_VIRGL,
          @"name": localize(@"preference.title.renderer.debug.virgl", nil),
          @"file": @ RENDERER_NAME_VIRGL},
        // NG-GL4ES（"Krypton Wrapper"，ZL2 同款 gl4es——glslang+SPIRV-Cross 着色器
        // 管线，官方口径几乎全版本可跑）。同样追加在表末，理由同上。
        // dylib 由 Makefile 的 dep_nggl4es 目标随包构建（无条件，见 Makefile）。
        @{@"key": @ RENDERER_NAME_NGGL4ES,
          @"name": localize(@"preference.title.renderer.debug.nggl4es", nil),
          @"file": @ RENDERER_NAME_NGGL4ES},
        @{@"key": @ RENDERER_NAME_GL4ESZL2,
          @"name": localize(@"preference.title.renderer.debug.gl4eszl2", nil),
          @"file": @ RENDERER_NAME_GL4ESZL2}
    ];
}

// 当前选中的渲染器（可能已不在候选表里，见下方说明）
static NSString *currentRendererKey(void) {
    NSString *value = getPrefObject(@"video.renderer");
    return [value isKindOfClass:NSString.class] ? value : nil;
}

// 过滤规则：
//   1. dylib 不存在的候选不显示（Mithril 需另下载、MobileGL 默认不构建）
//   2. 但当前已选中的值永远保留 —— 否则用户选了某个渲染器、之后该 dylib 被移除
//      （例如换了个不含 MobileGL 的构建），设置页会失去这一项，pick 控件拿不到
//      对应下标，显示为空白或错选中第一项，用户无从察觉当前到底是什么渲染器。
static NSArray<NSDictionary *> *availableRendererCandidates(void) {
    NSString *current = currentRendererKey();
    NSMutableArray *result = [NSMutableArray array];
    for (NSDictionary *entry in rendererCandidates()) {
        NSString *file = entry[@"file"];
        NSString *key = entry[@"key"];
        if (file.length > 0 && !rendererLibraryExists(file) && ![key isEqualToString:current]) {
            continue;
        }
        [result addObject:entry];
    }
    return result;
}

NSArray* getRendererKeys(BOOL containsDefault) {
    NSMutableArray *array = [NSMutableArray array];
    for (NSDictionary *entry in availableRendererCandidates()) {
        [array addObject:entry[@"key"]];
    }
    if (containsDefault) {
        [array insertObject:@"(default)" atIndex:0];
    }
    return array;
}

NSArray* getRendererNames(BOOL containsDefault) {
    NSMutableArray *array = [NSMutableArray array];
    for (NSDictionary *entry in availableRendererCandidates()) {
        [array addObject:entry[@"name"]];
    }
    if (containsDefault) {
        [array insertObject:@"(default)" atIndex:0];
    }
    return array;
}
