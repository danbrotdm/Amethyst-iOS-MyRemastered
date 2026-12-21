#import "utils.h"
#import "AvatarManager.h"

@interface AvatarManager()
@property (nonatomic, strong) NSFileManager *fileManager;
@property (nonatomic, strong) NSString *documentsDirectory;
@property (nonatomic, strong) NSString *avatarsDirectory;
@end

@implementation AvatarManager

+ (instancetype)sharedManager {
    static AvatarManager *sharedInstance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sharedInstance = [[AvatarManager alloc] init];
    });
    return sharedInstance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        self.fileManager = [NSFileManager defaultManager];
        NSArray *paths = [self.fileManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask];
        self.documentsDirectory = [paths.firstObject path];
        self.avatarsDirectory = [self.documentsDirectory stringByAppendingPathComponent:@"avatars"];
        if (![self.fileManager fileExistsAtPath:self.avatarsDirectory]) {
            [self.fileManager createDirectoryAtPath:self.avatarsDirectory
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                   error:nil];
        }
    }
    return self;
}

/// 将 accountName 转换为安全的文件名（移除路径分隔符等非法字符）。
/// Minecraft 用户名通常为字母数字下划线，但仍做一层防护避免路径穿越。
- (NSString *)safeFileNameForAccount:(NSString *)accountName {
    if (accountName.length == 0) return @"anonymous";
    NSCharacterSet *invalid = [NSCharacterSet characterSetWithCharactersInString:@"/\\:*?\"<>|"];
    NSArray *parts = [accountName componentsSeparatedByCharactersInSet:invalid];
    NSString *cleaned = [parts componentsJoinedByString:@"_"];
    if (cleaned.length == 0) cleaned = @"anonymous";
    return cleaned;
}

- (NSString *)avatarPathForAccount:(NSString *)accountName {
    NSString *fileName = [self safeFileNameForAccount:accountName];
    return [self.avatarsDirectory stringByAppendingPathComponent:[NSString stringWithFormat:@"%@.png", fileName]];
}

- (void)saveAvatarForAccount:(NSString *)accountName
                     image:(UIImage *)image
          withCompletion:(void (^)(BOOL, NSError * _Nullable))completion {
    if (accountName.length == 0) {
        if (completion) {
            completion(NO, [NSError errorWithDomain:@"AvatarError" code:1001 userInfo:@{NSLocalizedDescriptionKey: localize(@"i18n_str_46", nil)}]);
        }
        return;
    }
    NSData *imageData = UIImagePNGRepresentation(image);
    if (!imageData) {
        if (completion) {
            completion(NO, [NSError errorWithDomain:@"AvatarError" code:1002 userInfo:@{NSLocalizedDescriptionKey: localize(@"i18n_str_47", nil)}]);
        }
        return;
    }
    NSString *path = [self avatarPathForAccount:accountName];
    NSError *error;
    BOOL success = [imageData writeToURL:[NSURL fileURLWithPath:path] options:NSDataWritingAtomic error:&error];
    if (completion) {
        completion(success, error);
    }
}

- (UIImage *)avatarForAccount:(NSString *)accountName {
    if (accountName.length == 0) return nil;
    NSString *path = [self avatarPathForAccount:accountName];
    if (![self.fileManager fileExistsAtPath:path]) return nil;
    return [UIImage imageWithContentsOfFile:path];
}

- (BOOL)hasCustomAvatarForAccount:(NSString *)accountName {
    if (accountName.length == 0) return NO;
    return [self.fileManager fileExistsAtPath:[self avatarPathForAccount:accountName]];
}

- (void)removeAvatarForAccount:(NSString *)accountName {
    if (accountName.length == 0) return;
    NSString *path = [self avatarPathForAccount:accountName];
    if ([self.fileManager fileExistsAtPath:path]) {
        [self.fileManager removeItemAtPath:path error:nil];
    }
}

static void AirFetchArtwork(NSURL *url, void (^done)(NSData *)) {
    if (![url.scheme.lowercaseString isEqual:@"https"] || !url.host.length) { done(nil); return; }
    // Home and the panel usually refresh together. Share a single in-flight request.
    static NSMutableDictionary<NSURL *, NSMutableArray *> *pending;
    static NSURLSession *session;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        pending = [NSMutableDictionary dictionary];
        NSURLSessionConfiguration *config = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        config.HTTPCookieStorage = nil;
        config.HTTPShouldSetCookies = NO;
        config.URLCredentialStorage = nil;
        config.URLCache = [[NSURLCache alloc] initWithMemoryCapacity:8 * 1024 * 1024 diskCapacity:0 diskPath:nil];
        config.timeoutIntervalForResource = 12;
        session = [NSURLSession sessionWithConfiguration:config];
    });
    @synchronized (pending) {
        if (pending[url]) {
            [pending[url] addObject:[done copy]];
            return;
        }
        pending[url] = [NSMutableArray arrayWithObject:[done copy]];
    }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.HTTPShouldHandleCookies = NO;
    request.timeoutInterval = 8;
    [[session dataTaskWithRequest:request completionHandler:^(NSData *bytes, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)response).statusCode : 0;
        NSArray *callbacks;
        @synchronized (pending) {
            callbacks = [pending[url] copy];
            [pending removeObjectForKey:url];
        }
        NSData *result = !error && status == 200 &&
            [response.URL.scheme.lowercaseString isEqual:@"https"] && bytes.length <= 4194304 ? bytes : nil;
        for (void (^callback)(NSData *) in callbacks) callback(result);
    }] resume];
}

static NSURL *AirTextureURL(id value) {
    if (![value isKindOfClass:NSString.class]) return nil;
    NSURLComponents *parts = [NSURLComponents componentsWithString:value];
    if (![parts.host.lowercaseString isEqual:@"textures.minecraft.net"] || ![parts.path hasPrefix:@"/texture/"]) return nil;
    parts.scheme = @"https";
    return parts.URL;
}

// Existing accounts may only have profileId and an obsolete username-based URL.
static void AirLoadProfileSkin(NSDictionary *account, void (^done)(NSData *)) {
    NSString *uuid = account[@"profileId"];
    if (![uuid isKindOfClass:NSString.class] || !uuid.length) uuid = account[@"uuid"];
    if (![uuid isKindOfClass:NSString.class]) { done(nil); return; }
    uuid = [uuid stringByReplacingOccurrencesOfString:@"-" withString:@""];
    NSCharacterSet *hex = [NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdefABCDEF"];
    if (uuid.length != 32 || [uuid isEqual:@"00000000000000000000000000000000"] ||
        [uuid rangeOfCharacterFromSet:hex.invertedSet].location != NSNotFound) { done(nil); return; }
    NSURL *url = [NSURL URLWithString:[@"https://sessionserver.mojang.com/session/minecraft/profile/" stringByAppendingString:uuid]];
    AirFetchArtwork(url, ^(NSData *bytes) {
        id profile = bytes ? [NSJSONSerialization JSONObjectWithData:bytes options:0 error:nil] : nil;
        NSArray *properties = [profile isKindOfClass:NSDictionary.class] ? profile[@"properties"] : nil;
        if ([properties isKindOfClass:NSArray.class]) {
            for (NSDictionary *prop in properties) {
                if (![prop isKindOfClass:NSDictionary.class] || ![prop[@"name"] isEqual:@"textures"] ||
                    ![prop[@"value"] isKindOfClass:NSString.class]) continue;
                NSData *raw = [[NSData alloc] initWithBase64EncodedString:prop[@"value"] options:0];
                id node = raw ? [NSJSONSerialization JSONObjectWithData:raw options:0 error:nil] : nil;
                for (NSString *key in @[@"textures", @"SKIN", @"url"])
                    node = [node isKindOfClass:NSDictionary.class] ? node[key] : nil;
                AirFetchArtwork(AirTextureURL(node), done);
                return;
            }
        }
        done(nil);
    });
}

// A saved texture can be stale or temporarily unavailable. Fall back to
// the authoritative profile instead of leaving an existing account blank.
static void AirLoadSkin(NSDictionary *account, void (^done)(NSData *)) {
    NSURL *texture = AirTextureURL(account[@"activeSkinURL"]);
    if (!texture) { AirLoadProfileSkin(account, done); return; }
    AirFetchArtwork(texture, ^(NSData *bytes) {
        UIImage *image = bytes ? [UIImage imageWithData:bytes] : nil;
        CGImageRef atlas = image.CGImage;
        if (atlas && CGImageGetWidth(atlas) == 64 &&
            (CGImageGetHeight(atlas) == 64 || CGImageGetHeight(atlas) == 32)) {
            done(bytes);
        } else {
            AirLoadProfileSkin(account, done);
        }
    });
}

static UIImage *AirSkinPortrait(UIImage *skin, BOOL body) {
    CGImageRef atlas = skin.CGImage;
    if (!atlas || CGImageGetWidth(atlas) != 64) return nil;
    size_t height = CGImageGetHeight(atlas);
    if (height != 64 && height != 32) return nil;
    CGSize size = body ? CGSizeMake(16, 32) : CGSizeMake(8, 8);
    UIGraphicsBeginImageContextWithOptions(size, NO, 8);
    CGContextSetInterpolationQuality(UIGraphicsGetCurrentContext(), kCGInterpolationNone);
    void (^part)(int,int,int,int,int,int) = ^(int x,int y,int w,int h,int dx,int dy) {
        CGImageRef piece = CGImageCreateWithImageInRect(atlas, CGRectMake(x,y,w,h));
        if (!piece) return;
        [[UIImage imageWithCGImage:piece] drawInRect:CGRectMake(dx,dy,w,h)];
        CGImageRelease(piece);
    };
    part(8,8,8,8,body ? 4 : 0,0);
    part(40,8,8,8,body ? 4 : 0,0);
    if (body) {
        part(20,20,8,12,4,8);
        part(44,20,4,12,0,8);
        part(4,20,4,12,4,20);
        if (height == 64) {
            part(36,52,4,12,12,8);
            part(20,52,4,12,8,20);
            part(20,36,8,12,4,8);
            part(44,36,4,12,0,8);
            part(52,52,4,12,12,8);
            part(4,36,4,12,4,20);
            part(4,52,4,12,8,20);
        } else {
            part(44,20,4,12,12,8);
            part(4,20,4,12,8,20);
        }
    }
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

- (void)loadArtworkForAccount:(NSDictionary *)data includeBody:(BOOL)includeBody
                   completion:(void (^)(UIImage *, UIImage *))completion {
    // Never keep login credentials alive in image request blocks.
    NSDictionary *account = @{@"profileId":data[@"profileId"] ?: @"", @"uuid":data[@"uuid"] ?: @"",
                              @"activeSkinURL":data[@"activeSkinURL"] ?: @""};

    NSString *key = [data[@"accountId"] description];
    UIImage *custom = key.length ? [self avatarForAccount:key] : nil;
    NSString *value = data[@"profilePicURL"];
    NSURL *url = [value isKindOfClass:NSString.class] ? [NSURL URLWithString:[value stringByReplacingOccurrencesOfString:@"\\/" withString:@"/"]] : nil;
    if ([url.host.lowercaseString isEqual:@"api.rms.net.cn"]) url = nil;
    void (^finish)(UIImage *, UIImage *) = ^(UIImage *avatar, UIImage *body) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(avatar, body); });
    };
    AirFetchArtwork(custom ? nil : url, ^(NSData *bytes) {
        UIImage *picture = custom ?: (bytes ? [UIImage imageWithData:bytes] : nil);
        if (picture) finish(picture, nil);
        if (picture && !includeBody) return;
        AirLoadSkin(account, ^(NSData *png) {
            UIImage *skin = png ? [UIImage imageWithData:png] : nil;
            finish(picture ?: AirSkinPortrait(skin, NO), includeBody ? AirSkinPortrait(skin, YES) : nil);
        });
    });
}
@end
