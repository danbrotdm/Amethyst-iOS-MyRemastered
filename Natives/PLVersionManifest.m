#import "PLVersionManifest.h"
#import "PLMirrorCenter.h"

typedef void (^PLManifestCompletion)(NSDictionary *, NSError *);

static dispatch_queue_t manifestQueue;
static NSMutableArray *manifestWaiters;
static NSDictionary *recentManifest;
static NSTimeInterval recentTimestamp;
static NSTimeInterval recentCacheLifetime = 120.0;
static NSURLSession *manifestSession;

static NSURL *PLManifestCacheURL(void) {
    NSURL *directory = [[[NSFileManager defaultManager] URLsForDirectory:NSCachesDirectory
                                                               inDomains:NSUserDomainMask] firstObject];
    return [directory URLByAppendingPathComponent:@"air-version-manifest-v2.json"];
}

static NSDictionary *PLParseManifest(NSData *data) {
    if (!data.length) return nil;
    id value = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    if (![value isKindOfClass:NSDictionary.class]) return nil;
    NSDictionary *manifest = value;
    id versions = manifest[@"versions"];
    id latest = manifest[@"latest"];
    if (![versions isKindOfClass:NSArray.class] || [versions count] == 0 ||
        ![latest isKindOfClass:NSDictionary.class]) return nil;
    if (![latest[@"release"] isKindOfClass:NSString.class] ||
        ![latest[@"snapshot"] isKindOfClass:NSString.class]) return nil;
    if (![latest[@"release"] length] || ![latest[@"snapshot"] length]) return nil;
    NSMutableSet *ids = [NSMutableSet set];
    NSMutableArray *normalized = [NSMutableArray arrayWithCapacity:[versions count]];
    for (id version in versions) {
        if (![version isKindOfClass:NSDictionary.class] ||
            ![version[@"id"] isKindOfClass:NSString.class] ||
            ![version[@"type"] isKindOfClass:NSString.class] ||
            ![version[@"url"] isKindOfClass:NSString.class]) return nil;
        NSString *versionId = version[@"id"];
        NSURL *url = [NSURL URLWithString:version[@"url"]];
        if (!versionId.length || ![version[@"type"] length] ||
            ![url.scheme.lowercaseString isEqualToString:@"https"] || !url.host.length ||
            [ids containsObject:versionId]) return nil;
        [ids addObject:versionId];
        // Optional timestamps from a mirror can be NSNull; the collection view expects strings.
        NSMutableDictionary *entry = [version mutableCopy];
        if (entry[@"releaseTime"] && ![entry[@"releaseTime"] isKindOfClass:NSString.class])
            [entry removeObjectForKey:@"releaseTime"];
        [normalized addObject:[entry copy]];
    }
    if (![ids containsObject:latest[@"release"]] || ![ids containsObject:latest[@"snapshot"]]) return nil;
    NSMutableDictionary *result = [manifest mutableCopy];
    result[@"versions"] = [normalized copy];
    return [result copy];
}

// These helpers are only called on manifestQueue.
static void PLFinishManifest(NSDictionary *manifest, NSError *error) {
    NSArray *waiters = [manifestWaiters copy];
    [manifestWaiters removeAllObjects];
    dispatch_async(dispatch_get_main_queue(), ^{
        for (PLManifestCompletion completion in waiters) {
            completion(manifest, error);
        }
    });
}

static void PLTryManifest(NSArray<NSURL *> *urls, NSUInteger index, NSError *lastError) {
    if (index >= urls.count) {
        NSURL *cache = PLManifestCacheURL();
        NSDictionary *cached = recentManifest ?: (cache ? PLParseManifest([NSData dataWithContentsOfURL:cache]) : nil);
        if (cached) {
            NSLog(@"[VersionManifest] Network unavailable; using last good manifest");
            recentManifest = cached;
            recentTimestamp = NSProcessInfo.processInfo.systemUptime;
            recentCacheLifetime = 15.0;
            PLFinishManifest(cached, nil);
        } else {
            NSError *error = lastError ?: [NSError errorWithDomain:NSURLErrorDomain
                                                             code:NSURLErrorCannotLoadFromNetwork
                                                         userInfo:nil];
            PLFinishManifest(nil, error);
        }
        return;
    }

    NSURL *url = urls[index];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url
                                                           cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                       timeoutInterval:10.0];
    NSURLSessionDataTask *task = [manifestSession dataTaskWithRequest:request completionHandler:
        ^(NSData *data, NSURLResponse *response, NSError *error) {
            dispatch_async(manifestQueue, ^{
                NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class]
                    ? ((NSHTTPURLResponse *)response).statusCode : 0;
                NSDictionary *manifest = (!error && status >= 200 && status < 300)
                    ? PLParseManifest(data) : nil;
                if (manifest) {
                    recentManifest = manifest;
                    recentTimestamp = NSProcessInfo.processInfo.systemUptime;
                    recentCacheLifetime = 120.0;
                    NSURL *cache = PLManifestCacheURL();
                    if (cache) [data writeToURL:cache atomically:YES];
                    NSLog(@"[VersionManifest] Loaded %lu versions from %@",
                          (unsigned long)[manifest[@"versions"] count], url.host);
                    PLFinishManifest(manifest, nil);
                    return;
                }
                NSError *failure = error ?: [NSError errorWithDomain:NSURLErrorDomain
                    code:NSURLErrorBadServerResponse userInfo:nil];
                NSLog(@"[VersionManifest] %@ failed (HTTP %ld): %@; trying next source",
                      url.host, (long)status, failure.localizedDescription);
                PLTryManifest(urls, index + 1, failure);
            });
        }];
    [task resume];
}

@implementation PLVersionManifest
+ (void)fetchWithCompletion:(void (^)(NSDictionary *, NSError *))completion {
    if (!completion) return;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        manifestQueue = dispatch_queue_create("air.version-manifest", DISPATCH_QUEUE_SERIAL);
        manifestWaiters = [NSMutableArray array];
        NSURLSessionConfiguration *configuration = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        configuration.timeoutIntervalForRequest = 10.0;
        configuration.timeoutIntervalForResource = 15.0;
        manifestSession = [NSURLSession sessionWithConfiguration:configuration];
    });
    // Read source preferences on the caller's main/UI queue, not the network queue.
    NSURL *official = [NSURL URLWithString:@"https://piston-meta.mojang.com/mc/game/version_manifest_v2.json"];
    NSArray<NSURL *> *urls = [PLMirrorCenter candidateURLsForOriginalURL:official
                                                           resourceType:PLMirrorResourceTypeGameFile];
    dispatch_async(manifestQueue, ^{
        if (recentManifest && NSProcessInfo.processInfo.systemUptime - recentTimestamp < recentCacheLifetime) {
            NSDictionary *manifest = recentManifest;
            dispatch_async(dispatch_get_main_queue(), ^{ completion(manifest, nil); });
            return;
        }
        [manifestWaiters addObject:[completion copy]];
        if (manifestWaiters.count > 1) return;
        PLTryManifest(urls, 0, nil);
    });
}
@end
