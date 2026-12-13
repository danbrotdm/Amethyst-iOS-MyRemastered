#import "IconLoader.h"
#import "LauncherPreferences.h"
#import "PLMirrorCenter.h"
#import "PLIconPolicy.h"
#import "utils.h"
#import <CommonCrypto/CommonCrypto.h>
#import <ImageIO/ImageIO.h>
#import <objc/runtime.h>
#import <math.h>

static const NSUInteger kMemoryCacheCostLimit = 20 * 1024 * 1024;
static const NSUInteger kMemoryCacheCountLimit = 200;
static const unsigned long long kDiskCacheSizeLimit = 256ULL * 1024 * 1024;
static const void *kIconLoaderImageViewKey = &kIconLoaderImageViewKey;

@interface PLIconBinding : NSObject
@property (nonatomic, copy) NSString *cacheKey;
@property (nonatomic, strong) NSUUID *token;
@end
@implementation PLIconBinding
@end

@interface PLIconRequest : NSObject
@property (nonatomic, copy) NSString *cacheKey;
@property (nonatomic, copy) NSString *url;
@property (nonatomic, copy) NSString *originalURL;
@property (nonatomic) CGSize targetSize;
@property (nonatomic) CGFloat scale;
@property (nonatomic) IconLoaderOptions options;
@property (nonatomic, strong) NSMutableDictionary<NSUUID *, IconLoaderCompletion> *callbacks;
@property (nonatomic) BOOL prefetchRequested;
@property (nonatomic) BOOL triedOriginal;
@property (nonatomic) NSUInteger diskGeneration;
@property (nonatomic, strong) NSURLSessionDataTask *task;
@end
@implementation PLIconRequest
@end

@interface IconLoader ()
@property (nonatomic, strong) NSCache<NSString *, UIImage *> *memoryCache;
@property (nonatomic, strong) NSMutableSet<NSString *> *memoryCacheKeys;
// Request lifecycle is owned exclusively by syncQueue. Disk and decoding are
// serialized separately, so neither UI nor URLSession callbacks wait on slots.
@property (nonatomic, strong) dispatch_queue_t syncQueue;
@property (nonatomic, strong) dispatch_queue_t diskQueue;
@property (nonatomic, strong) NSMutableDictionary<NSString *, PLIconRequest *> *requests;
@property (nonatomic, strong) NSMutableArray<PLIconRequest *> *pendingRequests;
@property (nonatomic, strong) NSMutableSet<PLIconRequest *> *activeRequests;
@property (nonatomic, copy) NSString *diskCacheDirectory;
@property (atomic) BOOL mirrorEnabled;
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic) BOOL suspended;
@property (nonatomic) NSUInteger diskGeneration;
// Owned exclusively by diskQueue.
@property (nonatomic) BOOL diskTrimScheduled;
- (BOOL)shouldMirrorByDefault;
- (NSString *)cacheKeyForURL:(NSString *)url targetSize:(CGSize)size options:(IconLoaderOptions)options;
- (NSString *)diskPathForCacheKey:(NSString *)key;
- (UIImage *)decodeImageData:(NSData *)data targetSize:(CGSize)size scale:(CGFloat)scale options:(IconLoaderOptions)options;
- (void)enqueueURL:(NSString *)url originalURL:(NSString *)originalURL cacheKey:(NSString *)key
        targetSize:(CGSize)size scale:(CGFloat)scale options:(IconLoaderOptions)options
             token:(NSUUID *)token callback:(IconLoaderCompletion)callback;
@end

@implementation IconLoader

+ (instancetype)sharedLoader {
    static IconLoader *loader;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ loader = [[IconLoader alloc] init]; });
    return loader;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _memoryCache = [[NSCache alloc] init];
        _memoryCache.totalCostLimit = kMemoryCacheCostLimit;
        _memoryCache.countLimit = kMemoryCacheCountLimit;
        _memoryCacheKeys = [NSMutableSet set];
        _syncQueue = dispatch_queue_create("com.angelaura.iconloader.sync", DISPATCH_QUEUE_SERIAL);
        _diskQueue = dispatch_queue_create("com.angelaura.iconloader.disk", DISPATCH_QUEUE_SERIAL);
        _requests = [NSMutableDictionary dictionary];
        _pendingRequests = [NSMutableArray array];
        _activeRequests = [NSMutableSet set];
        NSString *cachesDir = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;
        _diskCacheDirectory = [cachesDir stringByAppendingPathComponent:@"IconLoader"];
        NSURLSessionConfiguration *config = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        config.timeoutIntervalForRequest = 8.0;
        config.timeoutIntervalForResource = 15.0;
        config.HTTPMaximumConnectionsPerHost = PLIconMaxActive;
        config.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
        _session = [NSURLSession sessionWithConfiguration:config];
        _mirrorEnabled = [self shouldMirrorByDefault];
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center addObserver:self selector:@selector(handleMemoryWarning) name:UIApplicationDidReceiveMemoryWarningNotification object:nil];
        [center addObserver:self selector:@selector(handleEnterBackground) name:UIApplicationDidEnterBackgroundNotification object:nil];
        [center addObserver:self selector:@selector(handleEnterForeground) name:UIApplicationWillEnterForegroundNotification object:nil];
        // Scene-based UIKit applications may receive scene transitions without
        // the matching app delegate callback.
        [center addObserver:self selector:@selector(handleEnterForeground) name:UISceneWillEnterForegroundNotification object:nil];
        [center addObserver:self selector:@selector(handleSceneEnterBackground:) name:UISceneDidEnterBackgroundNotification object:nil];
    }
    return self;
}

- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [_session invalidateAndCancel];
}

#pragma mark - Public loading

+ (void)loadIconForImageView:(UIImageView *)imageView URL:(NSString *)url
                 placeholder:(UIImage *)placeholder fallback:(UIImage *)fallback
                  targetSize:(CGSize)targetSize options:(IconLoaderOptions)options
                  completion:(IconLoaderCompletion)completion {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self loadIconForImageView:imageView URL:url placeholder:placeholder fallback:fallback targetSize:targetSize options:options completion:completion];
        });
        return;
    }
    IconLoader *loader = [self sharedLoader];
    if (imageView) {
        [self cancelLoadingForImageView:imageView];
        if (placeholder) imageView.image = placeholder;
    }
    NSString *finalURL = [url isKindOfClass:NSString.class] && url.length ?
         ((options & IconLoaderOptionsNoMirror) ? url : [self applyMirrorToURL:url]) : nil;
    PLIconBinding *binding = [[PLIconBinding alloc] init];
    binding.cacheKey = finalURL ? [loader cacheKeyForURL:finalURL targetSize:targetSize options:options] : nil;
    binding.token = NSUUID.UUID;
    BOOL hasView = imageView != nil;
    if (hasView) objc_setAssociatedObject(imageView, kIconLoaderImageViewKey, binding, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIImageView *weakView = imageView;
    IconLoaderCompletion callback = ^(UIImage *image) {
        UIImageView *view = weakView;
        if (hasView && (!view || objc_getAssociatedObject(view, kIconLoaderImageViewKey) != binding)) return;
        if (view && (image || fallback)) view.image = image ?: fallback;
        if (completion) completion(image);
    };
    if (!finalURL.length) {
        dispatch_async(dispatch_get_main_queue(), ^{ callback(nil); });
        return;
    }
    UIImage *cached = [loader.memoryCache objectForKey:binding.cacheKey];
    if (cached) {
        if (imageView) imageView.image = cached;
        dispatch_async(dispatch_get_main_queue(), ^{ callback(cached); });
        return;
    }
    IconLoaderCompletion subscriber = nil;
    if (hasView || completion) subscriber = callback;
    [loader enqueueURL:finalURL originalURL:url cacheKey:binding.cacheKey targetSize:targetSize
                 scale:UIScreen.mainScreen.scale options:options token:binding.token callback:subscriber];
}

+ (void)loadIconForImageView:(UIImageView *)imageView URL:(NSString *)url
                 placeholder:(UIImage *)placeholder fallback:(UIImage *)fallback targetSize:(CGSize)targetSize {
    [self loadIconForImageView:imageView URL:url placeholder:placeholder fallback:fallback targetSize:targetSize options:IconLoaderOptionsDefault completion:nil];
}

+ (void)prefetchIconWithURL:(NSString *)url targetSize:(CGSize)targetSize {
    [self loadIconForImageView:nil URL:url placeholder:nil fallback:nil targetSize:targetSize];
}

#pragma mark - Request scheduling (syncQueue)

- (void)enqueueURL:(NSString *)url originalURL:(NSString *)originalURL cacheKey:(NSString *)key
        targetSize:(CGSize)size scale:(CGFloat)scale options:(IconLoaderOptions)options
             token:(NSUUID *)token callback:(IconLoaderCompletion)callback {
    dispatch_async(self.syncQueue, ^{
        if (self.suspended) {
            if (callback) dispatch_async(dispatch_get_main_queue(), ^{ callback(nil); });
            return;
        }
        UIImage *cached = [self.memoryCache objectForKey:key];
        if (cached) {
            if (callback) dispatch_async(dispatch_get_main_queue(), ^{ callback(cached); });
            return;
        }
        PLIconRequest *request = self.requests[key];
        if (!request) {
            if (!callback && !PLIconPendingPrefetchAllowed(self.pendingRequests.count)) return;
            request = [[PLIconRequest alloc] init];
            request.cacheKey = key;
            request.url = url;
            request.originalURL = originalURL;
            request.targetSize = size;
            request.scale = scale;
            request.options = options;
            request.diskGeneration = self.diskGeneration;
            request.callbacks = [NSMutableDictionary dictionary];
            self.requests[key] = request;
            [self.pendingRequests addObject:request];
        }
        if (callback) {
            request.callbacks[token] = [callback copy];
            request.task.priority = NSURLSessionTaskPriorityHigh;
        } else {
            request.prefetchRequested = YES;
        }
        [self pump];
    });
}

- (BOOL)isCurrentRequest:(PLIconRequest *)request {
    return self.requests[request.cacheKey] == request;
}

- (void)pump {
    while (!self.suspended && PLIconCanStart(self.activeRequests.count) && self.pendingRequests.count) {
        NSUInteger index = [self.pendingRequests indexOfObjectPassingTest:^BOOL(PLIconRequest *request, NSUInteger idx, BOOL *stop) {
            return request.callbacks.count > 0;
        }];
        if (index == NSNotFound) index = 0;
        PLIconRequest *request = self.pendingRequests[index];
        [self.pendingRequests removeObjectAtIndex:index];
        [self.activeRequests addObject:request];
        if (request.options & IconLoaderOptionsMemoryCacheOnly) {
            [self startNetwork:request URL:request.url];
            continue;
        }
        dispatch_async(self.diskQueue, ^{
            @autoreleasepool {
                NSString *path = [self diskPathForCacheKey:request.cacheKey];
                NSFileManager *fm = NSFileManager.defaultManager;
                NSDictionary *attrs = [fm attributesOfItemAtPath:path error:nil];
                NSData *data = PLIconAcceptDataSize(attrs.fileSize) ? [NSData dataWithContentsOfFile:path] : nil;
                UIImage *image = [self decodeImageData:data targetSize:request.targetSize scale:request.scale options:request.options];
                if (image) {
                    if ([attrs.fileModificationDate timeIntervalSinceNow] < -60)
                        [fm setAttributes:@{NSFileModificationDate: NSDate.date} ofItemAtPath:path error:nil];
                } else if (attrs) {
                    [fm removeItemAtPath:path error:nil];
                }
                dispatch_async(self.syncQueue, ^{
                    if (![self isCurrentRequest:request] || image) {
                        [self finishRequest:request image:image data:nil];
                    } else {
                        [self startNetwork:request URL:request.url];
                    }
                });
            }
        });
    }
}

- (void)startNetwork:(PLIconRequest *)request URL:(NSString *)urlString {
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url.host.length || ![@[@"http", @"https"] containsObject:url.scheme.lowercaseString ?: @""]) {
        dispatch_async(self.syncQueue, ^{ [self retryOrFinish:request]; });
        return;
    }
    request.task = [self.session dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        dispatch_async(self.syncQueue, ^{
            request.task = nil;
            if (![self isCurrentRequest:request]) {
                [self finishRequest:request image:nil data:nil];
                return;
            }
            NSHTTPURLResponse *http = [response isKindOfClass:NSHTTPURLResponse.class] ? (NSHTTPURLResponse *)response : nil;
            NSString *mime = http.MIMEType.lowercaseString;
            BOOL acceptableType = !mime.length || [mime hasPrefix:@"image/"] || [mime isEqualToString:@"application/octet-stream"];
            if (error || !http || !PLIconAcceptHTTPStatus(http.statusCode) || !acceptableType || !PLIconAcceptDataSize(data.length)) {
                NSDebugLog(@"[IconLoader] Response rejected (HTTP %ld, %@)", (long)http.statusCode, error.domain ?: @"response");
                [self retryOrFinish:request];
                return;
            }
            dispatch_async(self.diskQueue, ^{
                @autoreleasepool {
                    UIImage *image = [self decodeImageData:data targetSize:request.targetSize scale:request.scale options:request.options];
                    dispatch_async(self.syncQueue, ^{
                        if (![self isCurrentRequest:request] || image)
                            [self finishRequest:request image:image data:data];
                        else
                            [self retryOrFinish:request];
                    });
                }
            });
        });
    }];
    request.task.priority = request.callbacks.count ? NSURLSessionTaskPriorityHigh : NSURLSessionTaskPriorityLow;
    [request.task resume];
}

- (void)retryOrFinish:(PLIconRequest *)request {
    if (PLIconShouldFallback([self isCurrentRequest:request], request.triedOriginal,
                             request.originalURL.length && ![request.originalURL isEqualToString:request.url])) {
        request.triedOriginal = YES;
        [self startNetwork:request URL:request.originalURL];
    } else {
        [self finishRequest:request image:nil data:nil];
    }
}

- (void)finishRequest:(PLIconRequest *)request image:(UIImage *)image data:(NSData *)data {
    [self.activeRequests removeObject:request];
    if ([self isCurrentRequest:request]) {
        [self.requests removeObjectForKey:request.cacheKey];
        if (image) {
            [self storeInMemoryCache:image forKey:request.cacheKey];
            if (data && !(request.options & IconLoaderOptionsMemoryCacheOnly) && request.diskGeneration == self.diskGeneration) {
                dispatch_async(self.diskQueue, ^{ [self writeDataToDisk:data cacheKey:request.cacheKey]; });
            }
        }
        NSArray *callbacks = request.callbacks.allValues;
        [request.callbacks removeAllObjects];
        dispatch_async(dispatch_get_main_queue(), ^{
            for (IconLoaderCompletion callback in callbacks) callback(image);
        });
    }
    [self pump];
}

#pragma mark - Cancellation

+ (void)cancelLoadingForImageView:(UIImageView *)imageView {
    if (!NSThread.isMainThread) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self cancelLoadingForImageView:imageView]; });
        return;
    }
    if (!imageView) return;
    PLIconBinding *binding = objc_getAssociatedObject(imageView, kIconLoaderImageViewKey);
    objc_setAssociatedObject(imageView, kIconLoaderImageViewKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!binding.cacheKey) return;
    IconLoader *loader = [self sharedLoader];
    dispatch_async(loader.syncQueue, ^{
        PLIconRequest *request = loader.requests[binding.cacheKey];
        if (!request.callbacks[binding.token]) return;
        [request.callbacks removeObjectForKey:binding.token];
        if (!request.callbacks.count && !request.prefetchRequested) [loader cancelRequest:request];
        [loader pump];
    });
}

- (void)cancelRequest:(PLIconRequest *)request {
    if (![self isCurrentRequest:request]) return;
    [self.requests removeObjectForKey:request.cacheKey];
    [self.pendingRequests removeObjectIdenticalTo:request];
    [request.task cancel];
    // Active slots remain occupied until the cancelled network/disk work returns.
    NSArray *callbacks = request.callbacks.allValues;
    [request.callbacks removeAllObjects];
    dispatch_async(dispatch_get_main_queue(), ^{
        for (IconLoaderCompletion callback in callbacks) callback(nil);
    });
}

- (void)cancelAllRequests {
    for (PLIconRequest *request in self.requests.allValues) [self cancelRequest:request];
}

+ (void)cancelAllLoadings {
    IconLoader *loader = [self sharedLoader];
    dispatch_async(loader.syncQueue, ^{ [loader cancelAllRequests]; });
}

#pragma mark - Cache management

+ (void)clearMemoryCache {
    IconLoader *loader = [self sharedLoader];
    dispatch_async(loader.syncQueue, ^{
        [loader.memoryCache removeAllObjects];
        [loader.memoryCacheKeys removeAllObjects];
    });
}

+ (void)clearDiskCacheWithCompletion:(dispatch_block_t)completion {
    IconLoader *loader = [self sharedLoader];
    dispatch_async(loader.syncQueue, ^{
        loader.diskGeneration++;
        dispatch_async(loader.diskQueue, ^{
            NSFileManager *fm = NSFileManager.defaultManager;
            [fm removeItemAtPath:loader.diskCacheDirectory error:nil];
            [fm createDirectoryAtPath:loader.diskCacheDirectory withIntermediateDirectories:YES attributes:nil error:nil];
            if (completion) dispatch_async(dispatch_get_main_queue(), completion);
        });
    });
}

+ (unsigned long long)diskCacheSize {
    IconLoader *loader = [self sharedLoader];
    __block unsigned long long total = 0;
    dispatch_sync(loader.diskQueue, ^{
        NSFileManager *fm = NSFileManager.defaultManager;
        for (NSString *name in [fm enumeratorAtPath:loader.diskCacheDirectory]) {
            NSDictionary *attrs = [fm attributesOfItemAtPath:[loader.diskCacheDirectory stringByAppendingPathComponent:name] error:nil];
            if ([attrs.fileType isEqualToString:NSFileTypeRegular]) total += attrs.fileSize;
        }
    });
    return total;
}

+ (NSUInteger)memoryCacheCount {
    IconLoader *loader = [self sharedLoader];
    __block NSUInteger count;
    dispatch_sync(loader.syncQueue, ^{
        [loader pruneMemoryKeys];
        count = loader.memoryCacheKeys.count;
    });
    return count;
}

#pragma mark - 公共接口：CDN 镜像

+ (void)setMirrorEnabled:(BOOL)enabled {
    IconLoader *loader = [self sharedLoader];
    loader.mirrorEnabled = enabled;
}

+ (NSString *)applyMirrorToURL:(NSString *)url {
    if (!url || url.length == 0) return url;

    // 优先经 PLMirrorCenter 按资源下载（AssetDownload）策略应用 MCIM 镜像
    // （PLMirrorCenter 统一收敛镜像配置）。MCIM 镜像支持 Modrinth/CurseForge 的
    // API 和 CDN 图标资源，镜像优先时把 cdn.modrinth.com / edge.forgecdn.net /
    // media.forgecdn.net 替换为 mod.mcimirror.top，加速国内图标加载；
    // 官方优先或不适用镜像的 URL 保持原始值，走后续逻辑。
    NSURL *preferredURL = [PLMirrorCenter preferredURLForOriginalURL:[NSURL URLWithString:url]
                                                        resourceType:PLMirrorResourceTypeAssetDownload];
    NSString *mirrored = preferredURL.absoluteString;
    if (mirrored.length > 0 && ![mirrored isEqualToString:url]) {
        return mirrored;
    }

    IconLoader *loader = [self sharedLoader];
    // 每次实时读取偏好，确保用户在设置中切换下载源后立即生效
    // （不依赖缓存的 mirrorEnabled，避免偏好变更后镜像设置不同步）
    if (![loader shouldMirrorByDefault]) return url;

    // ⚠️ 关键修复：不对 Modrinth/CurseForge CDN 上的图标资源做 BMCLAPI 镜像替换。
    //
    // 原因：BMCLAPI 的 MCIM 镜像路径（/mcim/modrinth/、/mcim/curseforge/）只缓存
    // API 接口数据和文件下载资源，不缓存 CDN 上的项目图标资源。实测所有
    // cdn.modrinth.com / edge.forgecdn.net / media.forgecdn.net 的图标 URL
    // 经 BMCLAPI 镜像后均返回 HTTP 404（Content-Type: text/plain）。
    //
    // 此前实现的"镜像 404 → 回退原始 URL"机制虽能恢复加载，但带来两个问题：
    //   1. 每个图标都要走双倍流程（BMCLAPI 404 约 0.1s + 原始 URL 约 2-4s），
    //      导致列表图标加载耗时翻倍，用户感知"图标加载不出来"。
    //   2. 并发限制 15 个 permit 中，部分被"已 404 即将回退"的请求占用，
    //      新请求被阻塞，加剧其他 tab 图标加载延迟。
    //
    // 实测原始 CDN 在国内均可直接访问：
    //   - cdn.modrinth.com 通过 307 重定向到 cdn-alt.modrinth.com，返回 image/png|webp
    //   - edge.forgecdn.net / media.forgecdn.net 直连可达
    // 因此直接走原始 CDN 是更优选择，避免镜像 404 失败 + 回退重试的额外耗时。
    //
    // 方法保留（prefetchIconWithURL: 等其他调用方仍可调用），但不再对任何 CDN
    // 图标做镜像替换。若将来 BMCLAPI 修复了对 CDN 图标的支持，可在此处有选择地恢复。
    return url;
}

/// 根据下载源偏好自动判断是否启用镜像
+ (void)refreshMirrorEnabledFromPreference {
    IconLoader *loader = [self sharedLoader];
    loader.mirrorEnabled = [loader shouldMirrorByDefault];
}

/// 默认镜像启用判断：bmclapi / auto（中国大陆默认走 BMCLAPI）时启用
/// 安全处理 nil 偏好（偏好系统未初始化时返回 NO，避免 +load 早期调用崩溃）
- (BOOL)shouldMirrorByDefault {
    NSString *source = getPrefObject(@"general.download_source");
    if (!source) return NO;
    if ([source isEqualToString:@"bmclapi"]) return YES;
    if ([source isEqualToString:@"auto"]) return YES;
    // 官方源（mojang/official）不启用镜像
    return NO;
}

#pragma mark - 内部：缓存 key 与磁盘路径

/// 生成缓存 key：MD5(url + targetSize + options)
- (NSString *)cacheKeyForURL:(NSString *)url targetSize:(CGSize)targetSize options:(IconLoaderOptions)options {
    NSString *keyString = [NSString stringWithFormat:@"%@|%.0fx%.0f|%lu",
                           url,
                           targetSize.width, targetSize.height,
                           (unsigned long)options];
    return [self md5OfString:keyString];
}

/// 磁盘缓存文件路径
- (NSString *)diskPathForCacheKey:(NSString *)cacheKey {
    return [self.diskCacheDirectory stringByAppendingPathComponent:cacheKey];
}

- (NSString *)md5OfString:(NSString *)string {
    const char *cStr = [string UTF8String];
    unsigned char result[CC_MD5_DIGEST_LENGTH];
    CC_MD5(cStr, (CC_LONG)strlen(cStr), result);
    return [NSString stringWithFormat:@"%02x%02x%02x%02x%02x%02x%02x%02x%02x%02x%02x%02x%02x%02x%02x%02x",
            result[0], result[1], result[2], result[3],
            result[4], result[5], result[6], result[7],
            result[8], result[9], result[10], result[11],
            result[12], result[13], result[14], result[15]];
}


#pragma mark - Disk and decode (diskQueue)

- (UIImage *)decodeImageData:(NSData *)data targetSize:(CGSize)size scale:(CGFloat)scale options:(IconLoaderOptions)options {
    if (!PLIconAcceptDataSize(data.length)) return nil;
    if ((options & IconLoaderOptionsNoDownsample) || CGSizeEqualToSize(size, CGSizeZero)) return [UIImage imageWithData:data];
    CGFloat pixels = MAX(size.width, size.height) * scale * 1.1;
    if (!isfinite(pixels) || pixels <= 0) return nil;
    NSInteger maxPixels = (NSInteger)ceil(MIN(pixels, 4096));
    NSDictionary *sourceOptions = @{(id)kCGImageSourceShouldCache: @NO};
    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, (__bridge CFDictionaryRef)sourceOptions);
    if (!source) return nil;
    NSDictionary *thumbnailOptions = @{
        (id)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
        (id)kCGImageSourceShouldCacheImmediately: @YES,
        (id)kCGImageSourceCreateThumbnailWithTransform: @YES,
        (id)kCGImageSourceThumbnailMaxPixelSize: @(maxPixels)
    };
    CGImageRef thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)thumbnailOptions);
    CFRelease(source);
    if (!thumbnail) return nil;
    UIImage *image = [UIImage imageWithCGImage:thumbnail scale:scale orientation:UIImageOrientationUp];
    CGImageRelease(thumbnail);
    return image;
}

- (void)writeDataToDisk:(NSData *)data cacheKey:(NSString *)key {
    NSFileManager *fm = NSFileManager.defaultManager;
    [fm createDirectoryAtPath:self.diskCacheDirectory withIntermediateDirectories:YES attributes:nil error:nil];
    if (![data writeToFile:[self diskPathForCacheKey:key] atomically:YES]) return;
    if (!self.diskTrimScheduled) {
        self.diskTrimScheduled = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), self.diskQueue, ^{
            self.diskTrimScheduled = NO;
            [self trimDiskCacheIfNeeded];
        });
    }
}

- (void)trimDiskCacheIfNeeded {
    NSFileManager *fm = [NSFileManager defaultManager];
    unsigned long long totalSize = 0;
    NSMutableArray<NSDictionary *> *entries = [NSMutableArray array];

    NSDirectoryEnumerator *enumerator = [fm enumeratorAtPath:self.diskCacheDirectory];
    NSString *fileName;
    while ((fileName = [enumerator nextObject])) {
        NSString *filePath = [self.diskCacheDirectory stringByAppendingPathComponent:fileName];
        NSDictionary *attrs = [fm attributesOfItemAtPath:filePath error:nil];
        if (![attrs.fileType isEqualToString:NSFileTypeRegular]) continue;
        unsigned long long fileSize = [attrs fileSize];
        NSDate *modDate = attrs[NSFileModificationDate] ?: [NSDate distantPast];
        totalSize += fileSize;
        [entries addObject:@{
            @"path": filePath,
            @"size": @(fileSize),
            @"date": modDate
        }];
    }

    if (totalSize <= kDiskCacheSizeLimit) return;

    // 按修改时间升序排序（最旧的在前）
    [entries sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [a[@"date"] compare:b[@"date"]];
    }];

    // 从最旧的开始删除，直到总大小降到上限以下
    unsigned long long targetSize = (unsigned long long)(kDiskCacheSizeLimit * 0.8); // 删除到 80% 以下
    for (NSDictionary *entry in entries) {
        if (totalSize <= targetSize) break;
        NSString *path = entry[@"path"];
        unsigned long long size = [entry[@"size"] unsignedLongLongValue];
        if ([fm removeItemAtPath:path error:nil]) totalSize -= size;
    }
}


#pragma mark - Memory cache (syncQueue)

- (void)pruneMemoryKeys {
    for (NSString *key in self.memoryCacheKeys.copy)
        if (![self.memoryCache objectForKey:key]) [self.memoryCacheKeys removeObject:key];
}

- (void)storeInMemoryCache:(UIImage *)image forKey:(NSString *)key {
    NSUInteger cost = (NSUInteger)(image.size.width * image.scale * image.size.height * image.scale * 4);
    [self.memoryCache setObject:image forKey:key cost:cost];
    // NSCache limits are advisory. Bound auxiliary bookkeeping regardless.
    [self pruneMemoryKeys];
    if (self.memoryCacheKeys.count >= kMemoryCacheCountLimit * 2) [self.memoryCacheKeys removeAllObjects];
    [self.memoryCacheKeys addObject:key];
}

- (void)handleMemoryWarning {
    [IconLoader clearMemoryCache];
}

- (void)handleSceneEnterBackground:(NSNotification *)notification {
    // UIKit scene notifications arrive on the main thread. Do not suspend a
    // shared loader when a different window is still visible.
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (scene == notification.object) continue;
        if (scene.activationState == UISceneActivationStateForegroundActive ||
            scene.activationState == UISceneActivationStateForegroundInactive) return;
    }
    [self handleEnterBackground];
}

- (void)handleEnterBackground {
    dispatch_async(self.syncQueue, ^{
        self.suspended = YES;
        [self cancelAllRequests];
    });
}

- (void)handleEnterForeground {
    dispatch_async(self.syncQueue, ^{
        self.suspended = NO;
        [self pump];
    });
}
@end
