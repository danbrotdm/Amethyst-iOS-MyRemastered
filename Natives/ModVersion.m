#import "ModVersion.h"

@interface ModVersion ()
- (instancetype)parseCurseForgeDictionary:(NSDictionary *)dictionary;
@end

@implementation ModVersion

- (instancetype)initWithDictionary:(NSDictionary *)dictionary {
    self = [super init];
    if (self) {
        if (![dictionary isKindOfClass:[NSDictionary class]]) {
            return nil;
        }
        // 保留原始 JSON：依赖解析（ModDependencyResolver）要从 dependencies[] 读
        // 前置列表，而下面拍平的字段里没有它。
        _rawDictionary = [dictionary copy];

        // CurseForge file 格式适配（识别 gameVersions/downloadUrl/fileLength/fileDate/id/modId 字段）
        // ★ [MODSRC-FIX] CurseForge 对部分文件返回 downloadUrl:null（JSON null → NSNull，非 nil），
        //   旧判据 `downloadUrl != nil` 对 NSNull 仍为真，靠不住的键存在性；改为以 gameVersions
        //   + CurseForge 专有字段（modId/fileDate/releaseType）共同识别，避免漏判或误判。
        if (dictionary[@"gameVersions"] != nil &&
            (dictionary[@"downloadUrl"] != nil || dictionary[@"modId"] != nil ||
             dictionary[@"fileDate"] != nil || dictionary[@"releaseType"] != nil)) {
            return [self parseCurseForgeDictionary:dictionary];
        }

        _apiSource = 1;
        _name = [dictionary[@"name"] isKindOfClass:[NSString class]] ? dictionary[@"name"] : @"Unknown Name";
        _versionNumber = [dictionary[@"version_number"] isKindOfClass:[NSString class]] ? dictionary[@"version_number"] : @"Unknown Version";
        _datePublished = [dictionary[@"date_published"] isKindOfClass:[NSString class]] ? dictionary[@"date_published"] : @"";
        _gameVersions = [dictionary[@"game_versions"] isKindOfClass:[NSArray class]] ? dictionary[@"game_versions"] : @[];
        _loaders = [dictionary[@"loaders"] isKindOfClass:[NSArray class]] ? dictionary[@"loaders"] : @[];
        // 发布类型（Modrinth: release/beta/alpha）
        _versionType = [dictionary[@"version_type"] isKindOfClass:[NSString class]] ? dictionary[@"version_type"] : @"release";

        NSArray *files = [dictionary[@"files"] isKindOfClass:[NSArray class]] ? dictionary[@"files"] : @[];
        for (NSDictionary *file in files) {
            if (![file isKindOfClass:NSDictionary.class] || ![file[@"url"] isKindOfClass:NSString.class]) continue;
            if (!_primaryFile) _primaryFile = file;
            if ([file[@"primary"] isEqual:@YES]) { _primaryFile = file; break; }
        }
    }
    return self;
}

- (instancetype)parseCurseForgeDictionary:(NSDictionary *)dictionary {
    _apiSource = 2; // CurseForge
    // 文件名
    NSString *fileName = [dictionary[@"fileName"] isKindOfClass:NSString.class] ? dictionary[@"fileName"] : nil;
    // 发布类型（CurseForge: 1=release, 2=beta, 3=alpha）
    NSInteger releaseType = [dictionary[@"releaseType"] respondsToSelector:@selector(integerValue)] ? [dictionary[@"releaseType"] integerValue] : 1;
    if (releaseType == 2) {
        _versionType = @"beta";
    } else if (releaseType == 3) {
        _versionType = @"alpha";
    } else {
        _versionType = @"release";
    }
    // 文件大小
    if ([dictionary[@"fileLength"] isKindOfClass:NSNumber.class]) {
        _fileSize = dictionary[@"fileLength"];
    }
    // 发布时间（fileDate 格式：ISO8601，存储为字符串以与 Modrinth 路径保持一致）
    NSString *dateStr = dictionary[@"fileDate"];
    if ([dateStr isKindOfClass:NSString.class]) {
        _datePublished = dateStr;
    }
    // file ID 和 project ID
    _fileId = [dictionary[@"id"] description];
    _projectId = [dictionary[@"modId"] description];
    // gameVersions 数组（包含游戏版本和加载器）
    NSArray *gameVersions = [dictionary[@"gameVersions"] isKindOfClass:NSArray.class] ? dictionary[@"gameVersions"] : @[];
    NSString *gameVer = nil;
    NSMutableArray *loaders = [NSMutableArray array];
    NSMutableArray *gameVerArr = [NSMutableArray array];
    for (NSString *v in gameVersions) {
        if (![v isKindOfClass:NSString.class]) continue;
        NSString *loader = v.lowercaseString;
        if ([@[@"fabric", @"forge", @"neoforge", @"quilt"] containsObject:loader]) {
            [loaders addObject:loader];
        } else if ([v containsString:@"."]) {
            if (gameVer == nil) {
                gameVer = v;
            }
            [gameVerArr addObject:v];
        }
    }
    _gameVersions = [gameVerArr copy];
    _loaders = [loaders copy];
    _name = [NSString stringWithFormat:@"%@ (%@)", fileName ?: @"", gameVer ?: @""];
    _versionNumber = _fileId;
    // hashes（algo 1 = SHA1）
    NSString *sha1 = nil;
    NSArray *hashes = [dictionary[@"hashes"] isKindOfClass:NSArray.class] ? dictionary[@"hashes"] : @[];
    for (NSDictionary *h in hashes) {
        if ([h isKindOfClass:NSDictionary.class] && [h[@"value"] isKindOfClass:NSString.class] && [h[@"algo"] respondsToSelector:@selector(integerValue)] && [h[@"algo"] integerValue] == 1) {
            sha1 = h[@"value"];
        }
    }
    // 构造 primaryFile 以兼容 Modrinth 格式读取（url/filename/hashes）
    NSMutableDictionary *pf = [NSMutableDictionary dictionary];
    // ★ [MODSRC-FIX] 只接受非空字符串 url。旧实现 `if (dictionary[@"downloadUrl"])` 对
    //   JSON null（NSNull 对象）为真，会把 NSNull 写进 pf["url"]，导致下载页
    //   `[primaryFile[@"url"] isKindOfClass:NSString.class]` 判定失败并弹 i18n_str_265。
    id downloadURLValue = dictionary[@"downloadUrl"];
    if ([downloadURLValue isKindOfClass:[NSString class]] && [(NSString *)downloadURLValue length] > 0) {
        pf[@"url"] = downloadURLValue;
    }
    if (fileName) {
        pf[@"filename"] = fileName;
    }
    if (_fileSize) pf[@"size"] = _fileSize;
    pf[@"primary"] = @(YES);
    if (sha1) {
        pf[@"hashes"] = @{ @"sha1": sha1 };
    }
    _primaryFile = [pf copy];
    return self;
}

@end
