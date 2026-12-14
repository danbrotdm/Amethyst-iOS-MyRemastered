#include <CommonCrypto/CommonDigest.h>
#include <sys/time.h>
#include <stdio.h>
#include <errno.h>
#import "PLDownloadProgressContract.h"

#import "authenticator/BaseAuthenticator.h"
#import "installer/modpack/ModpackAPI.h"
#import "AFNetworking.h"
#import "LauncherNavigationController.h"
#import "LauncherPreferences.h"
#import "MinecraftResourceDownloadTask.h"
#import "MinecraftResourceUtils.h"
#import "ModpackImportService.h"
#import "PLMirrorCenter.h"
#import "DownloadTaskManager.h"
#import "DownloadTaskItem.h"
#import "PLTaskStages.h"
#import "ios_uikit_bridge.h"
#import "utils.h"

NSString * const kMinecraftResourceDownloadBackgroundSessionIdentifier = @"com.air-devs.air.MinecraftResourceDownloadTask";

// 原版安装 6 步的阶段下标（与 PLTaskStagesVanilla() 一致，redesign-download-ui Phase 3 Task 3.1）
static const NSUInteger kMCStageIndexFetchManifest = 0;
static const NSUInteger kMCStageIndexVersionJSON = 1;
static const NSUInteger kMCStageIndexDownloadClient = 2;
static const NSUInteger kMCStageIndexLibraries = 3;
static const NSUInteger kMCStageIndexAssets = 4;
static const NSUInteger kMCStageIndexVerify = 5;

@interface MinecraftResourceDownloadTask ()
@property AFURLSessionManager* manager;
@property (nonatomic, copy) NSString *gameDirectory;
@property (atomic, strong, readwrite) DownloadTaskItem *currentDownloadTaskItem;
@property (nonatomic, copy) NSString *currentVersionId;
@property (nonatomic, assign) BOOL isObservingTaskProgress;
@property (nonatomic, assign) NSTimeInterval progressLastTime;
@property (nonatomic, assign) int64_t progressLastCompleted;
@property (nonatomic, copy) NSString *transferIdentifier;
@property (nonatomic, strong) dispatch_queue_t validationQueue;
@property (nonatomic, assign) BOOL terminalActionTaken;
- (void)cancelTransfersWithIdentifier:(NSString *)identifier;
- (void)notifyCancellationForProgress:(NSProgress *)owner;
- (NSURLSessionDownloadTask *)createDownloadTask:(NSString *)url size:(NSUInteger)size sha:(NSString *)sha altName:(NSString *)altName toPath:(NSString *)path retryCount:(NSInteger)retryCount success:(void (^)())success owner:(NSProgress *)owner logicalProgress:(NSProgress *)logicalProgress;

// ===== 阶段上报（redesign-download-ui Phase 3 Task 3.1）=====
// 仅 downloadVersion:（原版安装链路）启用阶段上报；整合包下载走 ModpackImportService 自行上报
@property (nonatomic, assign) BOOL stageReportingEnabled;
// 库文件/资源文件双维度计数（按下载目标路径分类；versions/ 下的 version JSON 不计入）
@property (nonatomic, assign) NSInteger libTotalFileCount;
@property (nonatomic, assign) NSInteger libCompletedFileCount;
@property (nonatomic, assign) NSInteger assetTotalFileCount;
@property (nonatomic, assign) NSInteger assetCompletedFileCount;

// Task 5.10：在线整合包 zip 下载完成后的统一导入入口（复用 ModpackImportService）
- (void)importDownloadedModpackPackage:(NSString *)packagePath;
@end

@implementation MinecraftResourceDownloadTask

+ (AFURLSessionManager *)sharedBackgroundSessionManager {
    // 参照 main 分支：使用前台 defaultSessionConfiguration 而非后台 backgroundSessionConfiguration。
    //
    // 为什么不用后台 URLSession：
    // 1. 后台会话由系统守护进程 nsurlsessiond 调度，会限流并发数、串行化任务，
    //    导致原版下载（数百个 asset + 数十个 library）极慢，"转圈不下载"。
    // 2. 后台会话的未完成任务会被系统持久化，失败/取消不干净时残留 task 卡住新下载。
    // 3. 前台会话 resume 即立即并发执行，适合启动器这种前台活跃下载场景。
    //
    // 保留单例模式（避免每次 init 都创建新会话），但使用前台配置。
    static AFURLSessionManager *manager = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration defaultSessionConfiguration];
        // Bound inactivity, not the total transfer duration: large active downloads can continue.
        configuration.timeoutIntervalForRequest = 45;
        // 参考 FCL（FoldCraftLauncher）和 ZalithLauncher2：高并发下载加速。
        // FCL 在 Java 端使用 OkHttp 的线程池并发下载，本项目对应在 NSURLSession
        // 层面提升 HTTPMaximumConnectionsPerHost。从 16 提升到 24，加速原版数百个
        // asset 的并发下载。注意 iOS 系统对单 host 实际并发有调度上限，过高的设置
        // 会被系统降级，24 是经验值。完整性仍由 SHA1 校验保证。
        configuration.HTTPMaximumConnectionsPerHost = 24;
        manager = [[AFURLSessionManager alloc] initWithSessionConfiguration:configuration];
    });
    return manager;
}

- (void)dealloc {
    if (self.isObservingTaskProgress && self.progress) {
        @try {
            [self.progress removeObserver:self forKeyPath:@"fractionCompleted"];
        } @catch (NSException *exception) {
            // ignore
        }
        self.isObservingTaskProgress = NO;
    }
}

- (instancetype)init {
    self = [super init];
    self.manager = [MinecraftResourceDownloadTask sharedBackgroundSessionManager];
    const char *gameDir = getenv("POJAV_GAME_DIR");
    self.gameDirectory = gameDir ? [@(gameDir) stringByResolvingSymlinksInPath] : nil;
    self.validationQueue = dispatch_queue_create("com.air-devs.air.download-validation", DISPATCH_QUEUE_SERIAL);
    self.fileList = [NSMutableArray new];
    self.progressList = [NSMutableArray new];
    // 阶段5修复：初始化失败文件列表（参照 FCL 的失败汇总机制）
    self.failedFiles = [NSMutableArray new];
    return self;
}

// 根据配置选择下载源并替换URL
- (NSString *)replaceURLWithDownloadSource:(NSString *)originalURL {
    return [self replaceURLWithDownloadSource:originalURL forceSource:nil];
}

/// 生成游戏文件的镜像候选列表（接入 PLMirrorCenter 镜像中心）
/// 候选包含原始（官方）URL 与 BMCLAPI 镜像 URL，已去重并按当前镜像策略排序；
/// 无法识别的主机仅返回原始 URL。镜像前缀映射统一收敛在 PLMirrorCenter，
/// 本类不再硬编码镜像根 URL。
- (NSArray<NSURL *> *)mirrorCandidatesForOriginalURL:(NSString *)originalURL {
    NSURL *url = [NSURL URLWithString:originalURL];
    if (!url) return @[];
    return [PLMirrorCenter candidateURLsForOriginalURL:url
                                          resourceType:PLMirrorResourceTypeGameFile];
}

/// 镜像源替换核心实现（接入 PLMirrorCenter，spec Task 4.2）。
/// 参考 FCL（FoldCraftLauncher）和 ZalithLauncher2：支持多镜像源 fallback。
/// @param originalURL 原始 URL
/// @param forceSource 强制使用的源（保留旧参数语义）：
///                    nil=按 PLMirrorCenter 当前策略取首选（策略内部含旧键回退）；
///                    @"official"=锁定官方原始 URL；
///                    @"bmclapi"=锁定 BMCLAPI 镜像候选（无镜像候选时回退原始 URL）；
///                    @"mcim"=沿用旧行为：MCIM 不覆盖 Mojang 系游戏文件，原样返回。
- (NSString *)replaceURLWithDownloadSource:(NSString *)originalURL forceSource:(nullable NSString *)forceSource {
    if (!originalURL) return originalURL;

    NSArray<NSURL *> *candidates = [self mirrorCandidatesForOriginalURL:originalURL];
    if (candidates.count == 0) return originalURL;

    if (forceSource.length == 0) {
        // nil → 按 PLMirrorCenter 策略取首选候选
        return candidates.firstObject.absoluteString ?: originalURL;
    }
    if ([forceSource isEqualToString:@"official"] || [forceSource isEqualToString:@"mcim"]) {
        // 官方源直连；mcim 沿用旧行为（游戏文件不走 MCIM 改写）
        return originalURL;
    }
    if ([forceSource isEqualToString:@"bmclapi"]) {
        // 锁定 BMCLAPI 镜像候选（候选中与原始 URL 不同的那一项）
        for (NSURL *candidate in candidates) {
            if (![candidate.absoluteString isEqualToString:originalURL]) {
                return candidate.absoluteString;
            }
        }
        return originalURL;
    }
    // 未知源值：按策略取首选
    return candidates.firstObject.absoluteString ?: originalURL;
}

// Add file to the queue
- (NSURLSessionDownloadTask *)createDownloadTask:(NSString *)url size:(NSUInteger)size sha:(NSString *)sha altName:(NSString *)altName toPath:(NSString *)path success:(void (^)())success {
    return [self createDownloadTask:url size:size sha:sha altName:altName toPath:path retryCount:0 success:success];
}

- (NSURLSessionDownloadTask *)createDownloadTask:(NSString *)url size:(NSUInteger)size sha:(NSString *)sha altName:(NSString *)altName toPath:(NSString *)path retryCount:(NSInteger)retryCount success:(void (^)())success {
    return [self createDownloadTask:url size:size sha:sha altName:altName toPath:path retryCount:retryCount
                            success:success owner:self.progress logicalProgress:nil];
}

- (NSURLSessionDownloadTask *)createDownloadTask:(NSString *)url size:(NSUInteger)size sha:(NSString *)sha altName:(NSString *)altName toPath:(NSString *)path retryCount:(NSInteger)retryCount success:(void (^)())success owner:(NSProgress *)owner logicalProgress:(NSProgress *)logicalProgress {
    if (!owner || owner != self.progress || owner.cancelled) return nil;
    if (![sha isKindOfClass:NSString.class]) sha = nil;
    if (![path isKindOfClass:NSString.class] || path.length == 0) {
        [self finishDownloadWithErrorString:@"Missing download destination"];
        return nil;
    }
    NSString *name = [altName isKindOfClass:NSString.class] ? altName : path.lastPathComponent;
    NSDictionary *existing = [NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];
    if ([[existing fileType] isEqualToString:NSFileTypeRegular] &&
        (!size || [existing fileSize] == size) &&
        [self checkSHA:sha forFile:path altName:altName]) {
        if (!logicalProgress) [self mc_recordStageFileStartedAtPath:path];
        [self mc_recordStageFileFinishedAtPath:path];
        if (success) success();
        if (logicalProgress && owner == self.progress && !owner.cancelled)
            logicalProgress.completedUnitCount = logicalProgress.totalUnitCount;
        return nil;
    }
    if (![self checkAccessWithDialog:YES]) {
        [self finishDownloadWithErrorString:localize(@"i18n_str_448", nil)];
        return nil;
    }
    if (![url isKindOfClass:NSString.class] || !url.length || !path.length) {
        [self finishDownloadWithErrorString:[NSString stringWithFormat:@"Missing download URL or path for %@", name ?: @"file"]];
        return nil;
    }

    NSArray<NSURL *> *candidates = [self mirrorCandidatesForOriginalURL:url];
    NSInteger maxRetry = self.maxRetryCount > 0 ? self.maxRetryCount : 3;
    NSInteger attemptCount = MAX((NSInteger)candidates.count, 1) * maxRetry;
    NSUInteger candidateIndex = candidates.count ? MIN((NSUInteger)(MAX(retryCount, 0) / maxRetry), candidates.count - 1) : 0;
    NSURL *requestURL = candidates.count ? candidates[candidateIndex] : [NSURL URLWithString:url];
    if (!requestURL.host.length || !([requestURL.scheme.lowercaseString isEqualToString:@"https"] ||
                                      [requestURL.scheme.lowercaseString isEqualToString:@"http"])) {
        [self finishDownloadWithErrorString:[NSString stringWithFormat:@"Invalid download URL for %@", name]];
        return nil;
    }

    // Reserve each logical file once, including unknown-size files. Never attach AF's raw
    // network progress directly: it reaches 100% before validation and is replaced on retry.
    NSProgress *fileProgress = logicalProgress;
    if (!fileProgress) {
        [self mc_recordStageFileStartedAtPath:path];
        int64_t weight = PLDownloadWeight(size);
        if (weight > INT64_MAX - owner.totalUnitCount) {
            [self finishDownloadWithErrorString:@"Download size exceeds progress accounting limit"];
            return nil;
        }
        fileProgress = [NSProgress new];
        fileProgress.totalUnitCount = weight;
        fileProgress.kind = NSProgressKindFile;
        owner.totalUnitCount += weight;
        self.textProgress.totalUnitCount = owner.totalUnitCount;
        [owner addChild:fileProgress withPendingUnitCount:weight];
        [self.progressList addObject:fileProgress];
        [self.fileList addObject:name ?: @"file"];
    } else {
        fileProgress.completedUnitCount = 0;
    }

    // Stage within the destination directory so publishing can use an atomic rename.
    // An HTTP error, cancelled or stale attempt must never overwrite the final file.
    NSString *stagingPath = [path.stringByDeletingLastPathComponent stringByAppendingPathComponent:
        [NSString stringWithFormat:@".air-download-%@.part", NSUUID.UUID.UUIDString]];
    NSURL *stagingURL = [NSURL fileURLWithPath:stagingPath];
    NSString *identifier = self.transferIdentifier;
    NSURLRequest *request = [NSURLRequest requestWithURL:requestURL cachePolicy:NSURLRequestUseProtocolCachePolicy timeoutInterval:45.0];
    __weak typeof(self) weakSelf = self;
    __block BOOL attemptFinished = NO;
    NSURLSessionDownloadTask *task = [self.manager downloadTaskWithRequest:request progress:^(NSProgress *networkProgress) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf || owner != strongSelf.progress || owner.cancelled) return;
        @synchronized(fileProgress) {
            if (!attemptFinished) {
                fileProgress.completedUnitCount = PLDownloadUnverifiedUnits(fileProgress.totalUnitCount, networkProgress.completedUnitCount);
            }
        }
    } destination:^NSURL *(NSURL *targetPath, NSURLResponse *response) {
        [NSFileManager.defaultManager createDirectoryAtPath:path.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:nil];
        return stagingURL;
    } completionHandler:^(NSURLResponse *response, NSURL *filePath, NSError *networkError) {
        @synchronized(fileProgress) { attemptFinished = YES; }
        // Retain the downloader until this task has reached a terminal callback.
        MinecraftResourceDownloadTask *strongSelf = self;
        // AFNetworking's completion may arrive on the main queue. File checks, disk
        // publication and the next metadata step run on this downloader's serial queue.
        dispatch_async(strongSelf.validationQueue, ^{
            if (owner != strongSelf.progress || owner.cancelled) {
                [NSFileManager.defaultManager removeItemAtURL:stagingURL error:nil];
                return;
            }

            NSError *error = networkError;
            NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)response).statusCode : 0;
            if (!error && (status < 200 || status >= 300)) {
                error = [NSError errorWithDomain:@"MinecraftResourceDownloadTask" code:status
                    userInfo:@{NSLocalizedDescriptionKey: [NSString stringWithFormat:@"HTTP %ld", (long)status]}];
            }
            if (!error) {
                NSDictionary *attrs = [NSFileManager.defaultManager attributesOfItemAtPath:stagingPath error:nil];
                // A zero-length file is valid only if its published checksum verifies it.
                BOOL invalidEmpty = [attrs fileSize] == 0 && sha.length == 0;
                if (!attrs || invalidEmpty || (size > 0 && [attrs fileSize] != size) ||
                    ![strongSelf checkSHA:sha forFile:stagingPath altName:name]) {
                    error = [NSError errorWithDomain:@"MinecraftResourceDownloadTask" code:2
                        userInfo:@{NSLocalizedDescriptionKey: @"Downloaded file failed size or integrity validation"}];
                }
            }

            // Recheck the run after validation, which can take time on large files.
            @synchronized(strongSelf) {
                if (owner != strongSelf.progress || owner.cancelled) {
                    [NSFileManager.defaultManager removeItemAtURL:stagingURL error:nil];
                    return;
                }
                if (!error && rename(stagingPath.fileSystemRepresentation, path.fileSystemRepresentation) != 0) {
                    int savedErrno = errno;
                    error = [NSError errorWithDomain:NSPOSIXErrorDomain code:savedErrno userInfo:nil];
                }
            }
            if (error) {
                [NSFileManager.defaultManager removeItemAtURL:stagingURL error:nil];
                if (retryCount + 1 < attemptCount) {
                    NSInteger nextRetry = retryCount + 1;
                    NSLog(@"[MCDL] Retry %@ (attempt %ld/%ld): %@", name, (long)(nextRetry + 1), (long)attemptCount, error.localizedDescription);
                    if (strongSelf.retryCallback) dispatch_async(dispatch_get_main_queue(), ^{
                        if (owner == strongSelf.progress && !owner.cancelled && strongSelf.retryCallback)
                            strongSelf.retryCallback(nextRetry, attemptCount);
                    });
                    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), strongSelf.validationQueue, ^{
                        if (owner != strongSelf.progress || owner.cancelled) return;
                        NSURLSessionDownloadTask *retry = [strongSelf createDownloadTask:url size:size sha:sha altName:altName toPath:path retryCount:nextRetry success:success owner:owner logicalProgress:fileProgress];
                        [retry resume];
                    });
                } else {
                    // An incomplete installation is not a successful installation.
                    // Keep the failed file uncompleted and terminate once, including batch files.
                    [strongSelf finishDownloadWithError:error file:name];
                    [strongSelf finishDownloadWithErrorString:[NSString stringWithFormat:localize(@"launcher.mcl.error_download", NULL), name, error.localizedDescription]];
                }
                return;
            }

            [strongSelf mc_recordStageFileFinishedAtPath:path];
            if (success) success();
            if (owner == strongSelf.progress && !owner.cancelled)
                fileProgress.completedUnitCount = fileProgress.totalUnitCount;
        });
    }];

    task.taskDescription = identifier;
    if (owner != self.progress || owner.cancelled) [task cancel];
    return task;
}

- (NSURLSessionDownloadTask *)createDownloadTask:(NSString *)url size:(NSUInteger)size sha:(NSString *)sha altName:(NSString *)altName toPath:(NSString *)path {
    return [self createDownloadTask:url size:size sha:sha altName:altName toPath:path success:nil];
}

- (void)downloadVersionMetadata:(NSDictionary *)version success:(void (^)())success {
    // Download base json
    NSString *versionStr = version[@"id"];
    if ([versionStr isEqualToString:@"latest-release"]) {
        versionStr = getPrefObject(@"internal.latest_version.release");
    } else if ([versionStr isEqualToString:@"latest-snapshot"]) {
        versionStr = getPrefObject(@"internal.latest_version.snapshot");
    }

    NSString *path = [NSString stringWithFormat:@"%1$@/versions/%2$@/%2$@.json", self.gameDirectory, versionStr];
    // Find it again to resolve latest-*
    version = (id)[MinecraftResourceUtils findVersion:versionStr inList:remoteVersionList];

    void(^completionBlock)(void) = ^{
        self.metadata = parseJSONFromFile(path);
        if (self.metadata[@"NSErrorObject"]) {
            [self finishDownloadWithErrorString:[self.metadata[@"NSErrorObject"] localizedDescription]];
            return;
        }
        if (self.metadata[@"inheritsFrom"]) {
            NSMutableDictionary *inheritsFromDict = parseJSONFromFile([NSString stringWithFormat:@"%1$@/versions/%2$@/%2$@.json", self.gameDirectory, self.metadata[@"inheritsFrom"]]);
            if (inheritsFromDict && !inheritsFromDict[@"NSErrorObject"]) {  // 添加错误字典检测
                // 修复：parseJSONFromFile 返回错误字典而非 nil，
                //   导致 inheritsFrom 父版本缺失时错误字典被当作 metadata
                [MinecraftResourceUtils processVersion:self.metadata inheritsFrom:inheritsFromDict];
                self.metadata = inheritsFromDict;
            } else {
                // 父版本不存在或损坏，报错
                [self finishDownloadWithErrorString:[NSString stringWithFormat:localize(@"i18n_str_446", nil), self.metadata[@"inheritsFrom"]]];
                return;
            }
        }
        [MinecraftResourceUtils tweakVersionJson:self.metadata];
        success();
    };

    if (!version) {
        // This is likely local version, check if json exists and has inheritsFrom
        NSMutableDictionary *json = parseJSONFromFile(path);
        if (json[@"NSErrorObject"]) {
            [self finishDownloadWithErrorString:[json[@"NSErrorObject"] localizedDescription]];
            return;
        } else if (json[@"inheritsFrom"]) {
            version = (id)[MinecraftResourceUtils findVersion:json[@"inheritsFrom"] inList:remoteVersionList];
            if (version) {
                path = [NSString stringWithFormat:@"%1$@/versions/%2$@/%2$@.json", self.gameDirectory, json[@"inheritsFrom"]];
            } else {
                // 阶段5修复（参照 FCL ModpackHelper.ensureCompleteVersion）：
                // findVersion 失败通常因为 remoteVersionList 尚未加载（整合包导入在后台线程，
                // 不经过 DownloadViewController 的清单加载流程）。
                // 此时检查父版本 JSON 是否已由 ensureParentVersionExists 预先下载：
                //   - 已存在 → 直接走 completionBlock，后续 libraries/assets 下载照常进行
                //   - 不存在 → 报错（启动器无法继续）
                NSString *parentJsonPath = [NSString stringWithFormat:@"%1$@/versions/%2$@/%2$@.json",
                                            self.gameDirectory, json[@"inheritsFrom"]];
                if ([NSFileManager.defaultManager fileExistsAtPath:parentJsonPath]) {
                    NSLog(@"[MCDL] remoteVersionList not loaded, but parent version JSON exists: %@", parentJsonPath);
                    completionBlock();
                    return;
                } else {
                    [self finishDownloadWithErrorString:[NSString stringWithFormat:localize(@"i18n_str_447", nil), json[@"inheritsFrom"]]];
                    return;
                }
            }
        } else {
            completionBlock();
            return;
        }
    }

    versionStr = version[@"id"];
    NSString *url = version[@"url"];
    NSString *sha = url.stringByDeletingLastPathComponent.lastPathComponent;
    NSUInteger size = [version[@"size"] unsignedLongLongValue];

    NSURLSessionDownloadTask *task = [self createDownloadTask:url size:size sha:sha altName:nil toPath:path success:completionBlock];
    [task resume];
}

#pragma mark - Minecraft installation

- (void)downloadAssetMetadataWithSuccess:(void (^)())success {
    NSDictionary *assetIndex = self.metadata[@"assetIndex"];
    if (!assetIndex) {
        success();
        return;
    }
    NSString *name = [NSString stringWithFormat:@"assets/indexes/%@.json", assetIndex[@"id"]];
    NSString *path = [self.gameDirectory stringByAppendingPathComponent:name];
    NSString *url = assetIndex[@"url"];
    NSString *sha = url.stringByDeletingLastPathComponent.lastPathComponent;
    NSUInteger size = [assetIndex[@"size"] unsignedLongLongValue];
    NSURLSessionDownloadTask *task = [self createDownloadTask:url size:size sha:sha altName:name toPath:path success:^{
        id index = parseJSONFromFile(path);
        if (![index isKindOfClass:NSDictionary.class] || ![index[@"objects"] isKindOfClass:NSDictionary.class]) {
            [self finishDownloadWithErrorString:[NSString stringWithFormat:@"Invalid asset index: %@", name]];
            return;
        }
        self.metadata[@"assetIndexObj"] = index;
        success();
    }];
    [task resume];
}

- (NSArray *)downloadClientLibraries {
    NSMutableArray *tasks = [NSMutableArray new];
    for (NSDictionary *library in self.metadata[@"libraries"]) {
        if (![library isKindOfClass:NSDictionary.class]) {
            [self finishDownloadWithErrorString:@"Invalid library entry in version metadata"];
            return nil;
        }
        NSString *name = [library[@"name"] isKindOfClass:NSString.class] ? library[@"name"] : nil;
        if ([library[@"skip"] respondsToSelector:@selector(boolValue)] && [library[@"skip"] boolValue]) {
            NSLog(@"[MCDL] Skipped library %@", name);
            continue;
        }

        NSDictionary *downloads = [library[@"downloads"] isKindOfClass:NSDictionary.class] ? library[@"downloads"] : nil;
        NSMutableDictionary *artifact = [downloads[@"artifact"] isKindOfClass:NSDictionary.class] ? [downloads[@"artifact"] mutableCopy] : nil;
        if (artifact == nil && [name containsString:@":"]) {
            NSLog(@"[MCDL] Unknown artifact object for %@, attempting to generate one", name);
            artifact = [[NSMutableDictionary alloc] init];
            NSString *repository = [library[@"url"] isKindOfClass:NSString.class] ? library[@"url"] : nil;
            NSString *prefix = repository.length ? [repository stringByReplacingOccurrencesOfString:@"http://" withString:@"https://"] : @"https://libraries.minecraft.net/";
            if (![prefix hasSuffix:@"/"]) prefix = [prefix stringByAppendingString:@"/"];
            NSArray *libParts = [name componentsSeparatedByString:@":"];
            // ★ [DEMINE] 原为 libParts[2] 直接下标：name 只有 1 个冒号(2 段，非标准 Maven
            //   三段坐标)时越界 NSRangeException 崩 App。缺段则跳过该库(不再生成 artifact)。
            if (libParts.count < 3) {
                NSLog(@"[DEMINE] skip artifact generation for non-3-part lib name: %@", name);
                continue;
            }
            artifact[@"path"] = [NSString stringWithFormat:@"%1$@/%2$@/%3$@/%2$@-%3$@.jar", [libParts[0] stringByReplacingOccurrencesOfString:@"." withString:@"/"], libParts[1], libParts[2]];
            artifact[@"url"] = [NSString stringWithFormat:@"%@%@", prefix, artifact[@"path"]];
            NSArray *checksums = [library[@"checksums"] isKindOfClass:NSArray.class] ? library[@"checksums"] : nil;
            if ([checksums.firstObject isKindOfClass:NSString.class]) artifact[@"sha1"] = checksums.firstObject;
        }

        NSString *relativePath = [artifact[@"path"] isKindOfClass:NSString.class] ? artifact[@"path"] : nil;
        if (!relativePath.length) {
            [self finishDownloadWithErrorString:[NSString stringWithFormat:@"Missing library path: %@", name ?: @"unknown"]];
            return nil;
        }
        NSString *path = [NSString stringWithFormat:@"%@/libraries/%@", self.gameDirectory, relativePath];
        NSString *sha = [artifact[@"sha1"] isKindOfClass:NSString.class] ? artifact[@"sha1"] : nil;
        NSUInteger size = [artifact[@"size"] respondsToSelector:@selector(unsignedLongLongValue)] ? [artifact[@"size"] unsignedLongLongValue] : 0;
        NSString *url = artifact[@"url"];

        NSURLSessionDownloadTask *task = [self createDownloadTask:url size:size sha:sha altName:name toPath:path success:nil];
        if (task) {
            [tasks addObject:task];
        } else if (self.progress.cancelled) {
            return nil;
        }
    }
    return tasks;
}

- (NSArray *)downloadClientAssets {
    NSMutableArray *tasks = [NSMutableArray new];
    NSDictionary *assets = self.metadata[@"assetIndexObj"];
    if (!assets) {
        return @[];
    }
    NSCharacterSet *nonHex = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdefABCDEF"] invertedSet];
    for (NSString *name in assets[@"objects"]) {
        NSDictionary *object = [assets[@"objects"][name] isKindOfClass:NSDictionary.class] ? assets[@"objects"][name] : nil;
        NSString *hash = [object[@"hash"] isKindOfClass:NSString.class] ? object[@"hash"] : nil;
        if (hash.length != 40 || [hash rangeOfCharacterFromSet:nonHex].location != NSNotFound) {
            [self finishDownloadWithErrorString:[NSString stringWithFormat:@"Invalid asset hash: %@", name]];
            return nil;
        }
        NSString *pathname = [NSString stringWithFormat:@"%@/%@", [hash substringToIndex:2], hash];
        NSUInteger size = [object[@"size"] respondsToSelector:@selector(unsignedLongLongValue)] ? [object[@"size"] unsignedLongLongValue] : 0;

        NSString *path;
        if ([assets[@"map_to_resources"] boolValue]) {
            path = [NSString stringWithFormat:@"%@/resources/%@", self.gameDirectory, name];
        } else {
            path = [NSString stringWithFormat:@"%@/assets/objects/%@", self.gameDirectory, pathname];
        }

        /* Special case for 1.19+
         * Since 1.19-pre1, setting the window icon on macOS invokes ObjC.
         * However, if an IOException occurs, it won't try to set.
         * We skip downloading the icon file to workaround this. */
        if ([name hasSuffix:@"/minecraft.icns"]) {
            [NSFileManager.defaultManager removeItemAtPath:path error:nil];
            continue;
        }

        NSString *url = [NSString stringWithFormat:@"https://resources.download.minecraft.net/%@", pathname];
        NSURLSessionDownloadTask *task = [self createDownloadTask:url size:size sha:hash altName:name toPath:path success:nil];
        if (task) {
            [tasks addObject:task];
        } else if (self.progress.cancelled) {
            return nil;
        }
    }
    return tasks;
}

- (void)downloadVersion:(NSDictionary *)version {
    self.currentVersionId = version[@"id"];
    // Initial KVO fires synchronously during prepareForDownload, before stages exist.
    self.stageReportingEnabled = NO;
    [self prepareForDownload];
    BOOL isDirectory = NO;
    if (!self.gameDirectory.length ||
        ![NSFileManager.defaultManager fileExistsAtPath:self.gameDirectory isDirectory:&isDirectory] || !isDirectory) {
        [self finishDownloadWithErrorString:@"The game directory is unavailable."];
        return;
    }

    // ===== 阶段上报初始化（redesign-download-ui Phase 3 Task 3.1）=====
    // 原版 6 步：获取版本清单→下载版本JSON→下载客户端→下载库文件→下载资源文件→验证完整性
    DownloadTaskManager *manager = [DownloadTaskManager sharedManager];
    NSString *taskId = self.currentDownloadTaskItem.taskId;
    [manager setTaskWithId:taskId stages:PLTaskStagesVanilla()];
    self.stageReportingEnabled = YES;
    self.currentDownloadTaskItem.autoPresentDetail = YES;
    // 阶段0 版本清单：版本对象由调用方（版本列表/预装流程）解析提供，直接标记完成
    [manager updateTaskWithId:taskId stageAtIndex:kMCStageIndexFetchManifest status:PLTaskStageStatusCompleted];
    // ★ [158-FIX] 阶段2「下载客户端」不再无条件标 Skipped。
    //   事实：客户端 jar 由 tweakVersionJson 追加为伪库条目
    //   （path=../versions/<id>/<id>.jar），随「下载库文件」阶段真实下载；
    //   旧代码这里恒标 Skipped ⇒ UI 永远渲染 ⊖（PLTaskProgressViewController
    //   把 Skipped 画成 minus.circle），被误读为「从未下载 / 恒为 -」（issue #158）。
    //   改为在拿到版本 JSON 后按 downloads.client 是否存在决定 Running / Skipped
    //   （见下方 downloadVersionMetadata 的 success 块）。
    // 阶段1 下载版本 JSON 进行中（不确定进度：JSON 较小无需百分比）
    [manager updateTaskWithId:taskId stageAtIndex:kMCStageIndexVersionJSON status:PLTaskStageStatusRunning];
    [manager updateTaskWithId:taskId stageAtIndex:kMCStageIndexVersionJSON progress:-1 message:nil];
    [manager updateTaskWithId:taskId currentStageIndex:kMCStageIndexVersionJSON];

    __weak MinecraftResourceDownloadTask *weakSelf = self;
    [self downloadVersionMetadata:version success:^{
        __strong MinecraftResourceDownloadTask *strongSelf = weakSelf;
        if (!strongSelf) return;
        [manager updateTaskWithId:taskId stageAtIndex:kMCStageIndexVersionJSON status:PLTaskStageStatusCompleted];
        // ★ [158-FIX] 阶段2「下载客户端」：该版本确有 downloads.client（原版/26.x 都有）时
        //   标为进行中——client.jar 由 tweakVersionJson 追加的伪库条目随「下载库文件」
        //   阶段一起落地，收尾循环（mc_finishAllStagesWithFailure:nil 把 Running→Completed）
        //   会把它升级为 Completed；只有当版本 JSON 确实没有客户端下载信息
        //   （如 inheritsFrom 骨架版本）时才保持 Skipped。
        //   这样「下载客户端」不会再永远停在 ⊖（issue #158 的「恒为 -」）。
        if (strongSelf.metadata[@"downloads"][@"client"] != nil) {
            [manager updateTaskWithId:taskId stageAtIndex:kMCStageIndexDownloadClient status:PLTaskStageStatusRunning];
            [manager updateTaskWithId:taskId stageAtIndex:kMCStageIndexDownloadClient progress:-1 message:nil];
        } else {
            [manager updateTaskWithId:taskId stageAtIndex:kMCStageIndexDownloadClient status:PLTaskStageStatusSkipped];
        }
        [strongSelf downloadAssetMetadataWithSuccess:^{
            NSArray *libTasks = [strongSelf downloadClientLibraries];
            NSArray *assetTasks = [strongSelf downloadClientAssets];
            if (strongSelf.progress.cancelled) return;
            // 阶段3/4：库文件与资源文件并发下载（progress 不确定，靠双维度文件计数推进）
            [manager updateTaskWithId:taskId stageAtIndex:kMCStageIndexLibraries status:PLTaskStageStatusRunning];
            [manager updateTaskWithId:taskId stageAtIndex:kMCStageIndexAssets status:PLTaskStageStatusRunning];
            [manager updateTaskWithId:taskId stageAtIndex:kMCStageIndexLibraries progress:-1 message:nil];
            [manager updateTaskWithId:taskId stageAtIndex:kMCStageIndexAssets progress:-1 message:nil];
            [manager updateTaskWithId:taskId currentStageIndex:kMCStageIndexLibraries];
            [strongSelf mc_reportStageFileCounts];
            // Consume the scheduling guard only after all logical files are registered.
            // Even an unknown-size file has a pending unit and must be resumed.
            [strongSelf.metadata removeObjectForKey:@"assetIndexObj"];
            strongSelf.progress.completedUnitCount += 1;
            [libTasks makeObjectsPerformSelector:@selector(resume)];
            [assetTasks makeObjectsPerformSelector:@selector(resume)];

            if (strongSelf.currentDownloadTaskItem && !strongSelf.progress.finished && !strongSelf.progress.cancelled) {
                [[DownloadTaskManager sharedManager] setTaskWithId:strongSelf.currentDownloadTaskItem.taskId
                                                              state:DownloadTaskStateDownloading];
            }
        }];
    }];
}

#pragma mark - Modpack installation

- (void)downloadModpackFromAPI:(ModpackAPI *)api detail:(NSDictionary *)modDetail atIndex:(NSUInteger)selectedVersion {
    self.stageReportingEnabled = NO; // 整合包阶段上报由 ModpackImportService 负责（Phase 5）
    // Task 5.10：zip 下载阶段以整合包身份展示（显示名/类型/图标），
    // 导入阶段由 ModpackImportService 注册 6 阶段整合包主任务承接。
    NSString *title = [modDetail[@"title"] isKindOfClass:[NSString class]] ? modDetail[@"title"] : nil;
    self.currentVersionId = title.length > 0 ? title : localize(@"i18n_str_118", nil);
    [self prepareForDownload];
    if (self.currentDownloadTaskItem) {
        self.currentDownloadTaskItem.resourceType = DownloadTaskResourceTypeModpack;
        NSString *iconURL = [modDetail[@"imageUrl"] isKindOfClass:[NSString class]] ? modDetail[@"imageUrl"] : nil;
        self.currentDownloadTaskItem.iconURL = iconURL.length > 0 ? iconURL : nil;
    }

    NSArray *urls = [modDetail[@"versionUrls"] isKindOfClass:NSArray.class] ? modDetail[@"versionUrls"] : nil;
    NSArray *sizes = [modDetail[@"versionSizes"] isKindOfClass:NSArray.class] ? modDetail[@"versionSizes"] : nil;
    NSArray *hashes = [modDetail[@"versionHashes"] isKindOfClass:NSArray.class] ? modDetail[@"versionHashes"] : nil;
    if (selectedVersion >= urls.count || ![urls[selectedVersion] isKindOfClass:NSString.class]) {
        [self finishDownloadWithErrorString:@"Selected modpack version has no download URL"];
        return;
    }
    NSString *url = urls[selectedVersion];
    id sizeValue = selectedVersion < sizes.count ? sizes[selectedVersion] : nil;
    NSUInteger size = [sizeValue respondsToSelector:@selector(unsignedLongLongValue)] ? [sizeValue unsignedLongLongValue] : 0;
    NSString *sha = selectedVersion < hashes.count && [hashes[selectedVersion] isKindOfClass:NSString.class] ? hashes[selectedVersion] : nil;
    // A unique temporary name avoids collisions and path separators in a downloaded title.
    NSString *packagePath = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSUUID.UUID.UUIDString stringByAppendingPathExtension:@"zip"]];

    NSURLSessionDownloadTask *task = [self createDownloadTask:url size:size sha:sha altName:nil toPath:packagePath success:^{
        // Task 5.10：在线整合包下载路径统一——zip 下载完成后复用 ModpackImportService
        // 统一导入流程（解析 → 6 阶段主任务 → 解压/依赖下载/加载器/游戏文件/profile），
        // 消除 ModrinthAPI/CurseForgeAPI submitDownloadTasksFromPackage: 双轨逻辑。
        [self importDownloadedModpackPackage:packagePath];
    }];
    [task resume];
}

/// Task 5.10：在线整合包 zip 下载完成后的统一导入入口。
///   1. 用 ModpackImportService 解析 zip（Modrinth/CurseForge/MMC/MCBBS/Plain ZIP 均可识别）；
///   2. 解析失败走 finishDownloadWithErrorString:（任务标失败 + 弹窗 + 恢复 UI）；
///   3. 解析成功后收口 zip 下载任务（推满父 progress → KVO 标记任务完成 →
///      LauncherNavigationController 移除观察并恢复交互），再后台执行 importModpack:，
///      由 service 注册 6 阶段整合包主任务（autoPresentDetail 自动弹统一进度页）。
- (void)importDownloadedModpackPackage:(NSString *)packagePath {
    ModpackImportService *service = [[ModpackImportService alloc] init];
    [service resetCancelState];

    NSError *parseError = nil;
    NSDictionary *modpackInfo = [service parseModpackAtURL:[NSURL fileURLWithPath:packagePath] error:&parseError];
    if (!modpackInfo) {
        [NSFileManager.defaultManager removeItemAtPath:packagePath error:nil];
        [self finishDownloadWithErrorString:[NSString stringWithFormat:@"Failed to parse modpack package: %@",
                                             parseError.localizedDescription ?: @"unknown error"]];
        return;
    }

    // 在线整合包补充 API 图标：zip 内无 icon 时回退列表图标
    // （ModpackInstallViewController 触发下载前已写入 tmp icon.png）
    NSMutableDictionary *info = [modpackInfo mutableCopy];
    NSString *archiveIcon = info[@"iconBase64"];
    if (![archiveIcon isKindOfClass:[NSString class]] || archiveIcon.length == 0) {
        NSString *tmpIconPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"icon.png"];
        NSData *iconData = [NSData dataWithContentsOfFile:tmpIconPath];
        if (iconData.length > 0) {
            info[@"iconBase64"] = [NSString stringWithFormat:@"data:image/png;base64,%@",
                                   [iconData base64EncodedStringWithOptions:0]];
        }
    }

    // 收口 zip 下载任务：推满父 progress（清掉 prepareForDownload 预留的 1 字节单位），
    // KVO 完成分支将 DownloadTaskItem 标记为完成，LauncherNavigationController 同步恢复交互；
    // 后续导入进度全部由 service 的整合包主任务（统一进度页）承接。
    if (self.progress.cancelled) {
        [NSFileManager.defaultManager removeItemAtPath:packagePath error:nil];
        return;
    }
    // Only consume the scheduling guard; the archive's logical progress completes
    // after this continuation returns, not before parsing the archive.
    self.progress.completedUnitCount += 1;

    // 后台执行统一导入（6 阶段进度上报 + autoPresentDetail 统一进度页）
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSError *importError = nil;
        BOOL success = [service importModpack:info progress:nil error:&importError];
        if (success) {
            NSLog(@"[ModpackImport] Online modpack '%@' imported", info[@"name"]);
        } else {
            NSLog(@"[ModpackImport] Online modpack import failed: %@", importError.localizedDescription);
        }
        // 导入结束（成功/失败/取消）后清理 zip 临时文件
        [NSFileManager.defaultManager removeItemAtPath:packagePath error:nil];
        // 成功后刷新 profile 列表（与 Fabric/Forge 安装完成后的 ReloadProfileList 通知一致）
        if (success) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [[NSNotificationCenter defaultCenter] postNotificationName:@"ReloadProfileList" object:nil];
            });
        }
    });
}

#pragma mark - Utilities

- (void)prepareForDownload {
    // 清理单例会话上残留的上一次下载任务（前台会话单例模式下必须清理，
    // 否则上一次失败/取消的 task 残留在会话中可能影响新下载）。
    // 注意：不能 invalidate 单例会话（会破坏后续所有下载），只取消任务。
    NSString *oldIdentifier = self.transferIdentifier;
    [self removeProgressObserver];
    @synchronized(self) {
        self.transferIdentifier = NSUUID.UUID.UUIDString;
        self.progress = [NSProgress new];
        self.terminalActionTaken = NO;
    }
    [self cancelTransfersWithIdentifier:oldIdentifier];

    // Create a fake progress which is used to update completedUnitCount properly
    // (completedUnitCount does not update unless subprogress completes)
    self.textProgress = [NSProgress new];
    self.textProgress.kind = NSProgressKindFile;
    self.textProgress.fileOperationKind = NSProgressFileOperationKindDownloading;
    self.textProgress.totalUnitCount = 1;

    // Push 1 byte so it won't accidentally finish after downloading assets index
    self.progress.totalUnitCount = 1;
    __weak typeof(self) weakSelf = self;
    __weak NSProgress *weakProgress = self.progress;
    self.progress.cancellable = YES;
    self.progress.cancellationHandler = ^{
        [weakSelf notifyCancellationForProgress:weakProgress];
    };
    [self.fileList removeAllObjects];
    [self.progressList removeAllObjects];
    // 阶段5修复：重置失败文件列表（参照 FCL）
    [self.failedFiles removeAllObjects];
    // 阶段计数重置（stageReportingEnabled 由各入口自行设置：
    // downloadVersion: 置 YES，downloadModpackFromAPI: 置 NO）
    self.libTotalFileCount = 0;
    self.libCompletedFileCount = 0;
    self.assetTotalFileCount = 0;
    self.assetCompletedFileCount = 0;

    // 注册/更新到统一下载任务管理器
    [self registerOrUpdateTaskItem];

    // 监听总体进度
    if (!self.isObservingTaskProgress) {
        [self.progress addObserver:self
                        forKeyPath:@"fractionCompleted"
                           options:NSKeyValueObservingOptionInitial
                           context:(void *)@"MCDownloadProgressContext"];
        self.isObservingTaskProgress = YES;
        self.progressLastTime = 0;
        self.progressLastCompleted = 0;
    }
}

- (void)registerOrUpdateTaskItem {
    // 悬浮球已移除，始终注册到统一下载任务管理器，以便下载任务列表跟踪
    NSString *displayName = self.currentVersionId ?: (self.metadata[@"id"] ?: @"Minecraft");
    NSString *downloadSource = getPrefObject(@"general.download_source") ?: @"official";

    if (!self.currentDownloadTaskItem) {
        self.currentDownloadTaskItem = [[DownloadTaskManager sharedManager]
            registerTaskWithResourceType:DownloadTaskResourceTypeMinecraft
                            resourceName:displayName
                             displayName:displayName
                          downloadSource:downloadSource
                                 rawTask:self
                          supportsResume:NO
                                 iconURL:nil];
    } else {
        self.currentDownloadTaskItem.resourceName = displayName;
        self.currentDownloadTaskItem.displayName = displayName;
        self.currentDownloadTaskItem.downloadSource = downloadSource;
        self.currentDownloadTaskItem.rawTask = self;
        self.currentDownloadTaskItem.supportsResume = NO;
        self.currentDownloadTaskItem.state = DownloadTaskStatePending;
        self.currentDownloadTaskItem.progress = -1.0;
        self.currentDownloadTaskItem.errorInfo = nil;
    }
}

#pragma mark - Stage Reporting Helpers (redesign-download-ui Phase 3 Task 3.1)

/// 按下载目标路径分类计入阶段文件总量（库文件/资源文件；version JSON 不计入）
- (void)mc_recordStageFileStartedAtPath:(NSString *)path {
    if (!self.stageReportingEnabled) return;
    if ([path containsString:@"/libraries/"]) {
        self.libTotalFileCount++;
    } else if ([path containsString:@"/assets/"] || [path containsString:@"/resources/"]) {
        self.assetTotalFileCount++;
    } else {
        return; // versions/ 下的 version JSON、asset index 归属阶段1/4 的 JSON 下载，不计双维度
    }
    [self mc_reportStageFileCounts];
}

/// 文件到达终态（跳过/成功/最终失败）时计入阶段文件完成数
- (void)mc_recordStageFileFinishedAtPath:(NSString *)path {
    if (!self.stageReportingEnabled) return;
    if ([path containsString:@"/libraries/"]) {
        self.libCompletedFileCount++;
    } else if ([path containsString:@"/assets/"] || [path containsString:@"/resources/"]) {
        self.assetCompletedFileCount++;
    } else {
        return;
    }
    [self mc_reportStageFileCounts];
}

/// 上报库/资源阶段的双维度文件计数
- (void)mc_reportStageFileCounts {
    if (!self.stageReportingEnabled || !self.currentDownloadTaskItem) return;
    NSString *taskId = self.currentDownloadTaskItem.taskId;
    DownloadTaskManager *manager = [DownloadTaskManager sharedManager];
    [manager updateTaskWithId:taskId
                stageAtIndex:kMCStageIndexLibraries
                   fileCount:self.libCompletedFileCount
               totalFileCount:self.libTotalFileCount];
    [manager updateTaskWithId:taskId
                stageAtIndex:kMCStageIndexAssets
                   fileCount:self.assetCompletedFileCount
               totalFileCount:self.assetTotalFileCount];
}

/// 收敛全部阶段状态：error 为 nil 时全部标 Completed（验证阶段先 Running 再 Completed）；
/// 非 nil 时当前阶段标 Failed 并带上错误信息，其后阶段保持 Pending。
- (void)mc_finishAllStagesWithFailure:(nullable NSString *)error {
    if (!self.stageReportingEnabled || !self.currentDownloadTaskItem) return;
    NSString *taskId = self.currentDownloadTaskItem.taskId;
    DownloadTaskManager *manager = [DownloadTaskManager sharedManager];
    NSInteger idx = self.currentDownloadTaskItem.currentStageIndex;

    if (error != nil) {
        // 失败：当前阶段 Failed + message；已完成阶段保持不变
        if (idx >= 0 && (NSUInteger)idx < self.currentDownloadTaskItem.stages.count) {
            [manager updateTaskWithId:taskId
                         stageAtIndex:(NSUInteger)idx
                               status:PLTaskStageStatusFailed];
            [manager updateTaskWithId:taskId
                         stageAtIndex:(NSUInteger)idx
                              progress:0
                                message:error];
        }
        self.stageReportingEnabled = NO;
        return;
    }

    // 成功：未完成阶段全部标记完成（下载客户端保持 Skipped）
    NSArray<PLTaskStage *> *stages = self.currentDownloadTaskItem.stages;
    for (NSUInteger i = 0; i < stages.count; i++) {
        if (stages[i].status == PLTaskStageStatusPending || stages[i].status == PLTaskStageStatusRunning) {
            [manager updateTaskWithId:taskId stageAtIndex:i status:PLTaskStageStatusCompleted];
        }
    }
    // 验证完整性：SHA1 校验已随每个文件完成，快速推进
    [manager updateTaskWithId:taskId stageAtIndex:kMCStageIndexVerify status:PLTaskStageStatusRunning];
    [manager updateTaskWithId:taskId stageAtIndex:kMCStageIndexVerify progress:1 message:nil];
    [manager updateTaskWithId:taskId stageAtIndex:kMCStageIndexVerify status:PLTaskStageStatusCompleted];
    [manager updateTaskWithId:taskId currentStageIndex:kMCStageIndexVerify];
    self.stageReportingEnabled = NO;
}

- (void)cancelTransfersWithIdentifier:(NSString *)identifier {
    if (!identifier.length) return;
    [self.manager.session getTasksWithCompletionHandler:^(NSArray<NSURLSessionDataTask *> *dataTasks,
                                                          NSArray<NSURLSessionUploadTask *> *uploadTasks,
                                                          NSArray<NSURLSessionDownloadTask *> *downloadTasks) {
        for (NSURLSessionDownloadTask *task in downloadTasks) {
            if ([task.taskDescription isEqualToString:identifier]) [task cancel];
        }
    }];
}

- (void)notifyCancellationForProgress:(NSProgress *)owner {
    @synchronized(self) {
        if (!owner || owner != self.progress || self.terminalActionTaken) return;
        self.terminalActionTaken = YES;
    }
    [self cancelTransfersWithIdentifier:self.transferIdentifier];
    [[DownloadTaskManager sharedManager] setTaskWithId:self.currentDownloadTaskItem.taskId state:DownloadTaskStateCancelled];
    if (self.handleError) self.handleError();
}

- (void)cancel {
    NSProgress *owner = self.progress;
    [owner cancel];
    [self notifyCancellationForProgress:owner];
}

- (void)finishDownloadWithErrorString:(NSString *)error {
    @synchronized(self) {
        if (self.terminalActionTaken || self.progress.cancelled || self.progress.finished) return;
        self.terminalActionTaken = YES;
    }
    if (self.stageReportingEnabled) {
        [self mc_finishAllStagesWithFailure:error ?: localize(@"i18n_str_448", nil)];
    }
    NSError *err = [NSError errorWithDomain:@"MinecraftResourceDownloadTask" code:1
        userInfo:@{NSLocalizedDescriptionKey: error ?: localize(@"i18n_str_448", nil)}];
    [[DownloadTaskManager sharedManager] setTaskWithId:self.currentDownloadTaskItem.taskId completedWithError:err];

    [self.progress cancel];
    [self cancelTransfersWithIdentifier:self.transferIdentifier];
    dispatch_async(dispatch_get_main_queue(), ^{
        showDialog(localize(@"Error", nil), err.localizedDescription);
    });
    if (self.handleError) self.handleError();
}

- (void)finishDownloadWithError:(NSError *)error file:(NSString *)file {
    NSString *errorStr = [NSString stringWithFormat:localize(@"launcher.mcl.error_download", NULL), file, error.localizedDescription];
    NSLog(@"[MCDL] Error: %@ %@", errorStr, NSThread.callStackSymbols);

    // Preserve the failing file and reason for diagnostics before terminating the installation.
    @synchronized(self.failedFiles) {
        [self.failedFiles addObject:@{
            @"name": file ?: @"unknown",
            @"error": error.localizedDescription ?: @"unknown error"
        }];
    }
    NSLog(@"[MCDL] File '%@' added to failedFiles (total failed: %lu), installation incomplete",
          file, (unsigned long)self.failedFiles.count);
}

#pragma mark - Download Task Manager Reporting

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary<NSKeyValueChangeKey,id> *)change context:(void *)context {
    if (context != (void *)@"MCDownloadProgressContext") {
        [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
        return;
    }

    if (![keyPath isEqualToString:@"fractionCompleted"] || object != self.progress || !self.currentDownloadTaskItem) return;

    NSProgress *progress = self.progress;
    double fraction = progress.fractionCompleted;
    int64_t total = progress.totalUnitCount;
    int64_t completed = (int64_t)(total * fraction);

    // 速度 / 预计剩余时间（每秒计算一次）
    struct timeval tv;
    gettimeofday(&tv, NULL);
    NSTimeInterval now = tv.tv_sec + tv.tv_usec / 1000000.0;
    double speed = 0.0;
    NSTimeInterval eta = 0.0;

    if (self.progressLastTime > 0 && now > self.progressLastTime) {
        int64_t delta = completed - self.progressLastCompleted;
        NSTimeInterval timeDelta = now - self.progressLastTime;
        if (timeDelta > 0) {
            speed = MAX(0.0, (double)delta / timeDelta);
            if (speed > 0 && total > completed) {
                eta = (total - completed) / speed;
            }
        }
    }

    if (self.progressLastTime == 0 || now >= self.progressLastTime + 1.0) {
        self.progressLastTime = now;
        self.progressLastCompleted = completed;
        self.textProgress.throughput = speed > 0 ? @(speed) : nil;
        self.textProgress.estimatedTimeRemaining = speed > 0 && total > completed ? @(eta) : nil;
    }
    self.textProgress.completedUnitCount = completed;

    DownloadTaskManager *manager = [DownloadTaskManager sharedManager];
    [manager updateTaskWithId:self.currentDownloadTaskItem.taskId
                     progress:fraction
                   totalBytes:total
              downloadedBytes:completed];
    [manager updateTaskWithId:self.currentDownloadTaskItem.taskId
                        speed:speed
       estimatedTimeRemaining:eta];

    // 阶段上报：并发下载的库/资源阶段共享全局速率（progress 为不确定模式，靠文件计数推进）
    if (self.stageReportingEnabled) {
        [manager updateTaskWithId:self.currentDownloadTaskItem.taskId
                    stageAtIndex:kMCStageIndexLibraries
                            rate:speed];
        [manager updateTaskWithId:self.currentDownloadTaskItem.taskId
                    stageAtIndex:kMCStageIndexAssets
                            rate:speed];
    }

    if (progress.cancelled) {
        [self notifyCancellationForProgress:progress];
        [self removeProgressObserver];
        return;
    }

    if (progress.finished) {
        @synchronized(self) {
            if (progress != self.progress || progress.cancelled || self.terminalActionTaken) return;
            self.terminalActionTaken = YES;
        }
        // 阶段上报：收尾——库/资源阶段完成，验证完整性阶段快速推进后完成
        //（SHA1 校验内嵌于每个文件的下载完成回调中，此处仅收敛阶段状态）
        if (self.currentDownloadTaskItem.state != DownloadTaskStateCompleted &&
            self.currentDownloadTaskItem.state != DownloadTaskStateFailed &&
            self.currentDownloadTaskItem.state != DownloadTaskStateCancelled) {
            // 阶段5修复（参照 FCL DownloadList.finishAll）：下载流程结束后，
            // 若有失败文件，不能简单标记为"成功完成"——这会让用户以为整合包完整。
            // 应将失败文件信息汇总为 NSError，让 DownloadTaskManager 显示为失败状态，
            // 用户可在下载任务列表中看到具体缺失的文件。
            NSArray<NSDictionary *> *failedSnapshot;
            @synchronized(self.failedFiles) {
                failedSnapshot = [self.failedFiles copy];
            }
            if (failedSnapshot.count > 0) {
                NSMutableString *msg = [NSMutableString stringWithFormat:localize(@"i18n_str_449", nil), (unsigned long)failedSnapshot.count];
                NSUInteger showCount = MIN(failedSnapshot.count, (NSUInteger)5);
                for (NSUInteger k = 0; k < showCount; k++) {
                    NSString *n = failedSnapshot[k][@"name"];
                    [msg appendFormat:@"\n  • %@", n ?: @"(unknown)"];
                }
                if (failedSnapshot.count > showCount) {
                    [msg appendFormat:localize(@"i18n_str_450", nil), (unsigned long)failedSnapshot.count];
                }
                NSLog(@"[MCDL] %@", msg);
                NSError *partialError = [NSError errorWithDomain:@"MinecraftResourceDownloadTask"
                                                            code:2
                                                        userInfo:@{
                                                            NSLocalizedDescriptionKey: [msg copy],
                                                            @"failedFiles": failedSnapshot
                                                        }];
                [self mc_finishAllStagesWithFailure:[msg copy]];
                [manager setTaskWithId:self.currentDownloadTaskItem.taskId completedWithError:partialError];
            } else {
                [self mc_finishAllStagesWithFailure:nil];
                [manager setTaskWithId:self.currentDownloadTaskItem.taskId completedWithError:nil];
            }
        }
        [self removeProgressObserver];
    }
}

- (void)removeProgressObserver {
    if (self.isObservingTaskProgress) {
        @try {
            [self.progress removeObserver:self forKeyPath:@"fractionCompleted"];
        } @catch (NSException *exception) {
            // ignore
        }
        self.isObservingTaskProgress = NO;
    }
}

// 关键修改：移除本地账户下载限制和提示
- (BOOL)checkAccessWithDialog:(BOOL)show {
    // 无条件允许所有下载请求
    return YES;
}

// Check SHA of the file
- (BOOL)checkSHAIgnorePref:(NSString *)sha forFile:(NSString *)path altName:(NSString *)altName logSuccess:(BOOL)logSuccess {
    NSDictionary *attributes = [NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];
    if (![[attributes fileType] isEqualToString:NSFileTypeRegular]) return NO;
    if (sha.length == 0) {
        // An empty unverified file is usually an interrupted download.
        return [attributes fileSize] > 0;
    }

    NSFileHandle *handle = [NSFileHandle fileHandleForReadingAtPath:path];
    if (!handle) return NO;
    CC_SHA1_CTX context;
    CC_SHA1_Init(&context);
    BOOL readable = YES;
    @try {
        for (;;) {
            @autoreleasepool {
                NSData *chunk = [handle readDataOfLength:256 * 1024];
                if (!chunk.length) break;
                CC_SHA1_Update(&context, chunk.bytes, (CC_LONG)chunk.length);
            }
        }
    } @catch (NSException *exception) {
        readable = NO;
        NSLog(@"[MCDL] SHA1 read failed for %@: %@", path.lastPathComponent, exception.reason);
    } @finally {
        [handle closeFile];
    }
    if (!readable) return NO;

    unsigned char digest[CC_SHA1_DIGEST_LENGTH];
    CC_SHA1_Final(digest, &context);
    NSMutableString *localSHA = [NSMutableString stringWithCapacity:CC_SHA1_DIGEST_LENGTH * 2];
    for(int i = 0; i < CC_SHA1_DIGEST_LENGTH; i++) {
        [localSHA appendFormat:@"%02x", digest[i]];
    }

    BOOL check = [sha caseInsensitiveCompare:localSHA] == NSOrderedSame;
    if (!check || (getPrefBool(@"general.debug_logging") && logSuccess)) {
        NSLog(@"[MCDL] SHA1 %@ for %@%@",
          (check ? @"passed" : @"failed"), 
          (altName ? altName : path.lastPathComponent),
          (check ? @"" : [NSString stringWithFormat:@" (expected: %@, got: %@)", sha, localSHA]));
    }
    return check;
}

- (BOOL)checkSHA:(NSString *)sha forFile:(NSString *)path altName:(NSString *)altName logSuccess:(BOOL)logSuccess {
    if (getPrefBool(@"general.check_sha")) {
        return [self checkSHAIgnorePref:sha forFile:path altName:altName logSuccess:logSuccess];
    } else {
        // 不仅检查文件存在性，还要检查文件大小 > 0（防止空文件被误判为已下载）
        // 修复：原版安装时若文件被错误创建为 0 字节，会被视为已下载，
        //   导致 totalUnitCount 从 1 变 0，触发强制完成（0 字节下载）
        if (![NSFileManager.defaultManager fileExistsAtPath:path]) return NO;
        NSDictionary *attrs = [NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];
        unsigned long long fileSize = [attrs fileSize];
        return [[attrs fileType] isEqualToString:NSFileTypeRegular] && fileSize > 0;
    }
}

- (BOOL)checkSHA:(NSString *)sha forFile:(NSString *)path altName:(NSString *)altName {
    return [self checkSHA:sha forFile:path altName:altName logSuccess:altName==nil];
}

@end
