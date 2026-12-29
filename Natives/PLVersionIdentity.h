#pragma once
#import <Foundation/Foundation.h>

// The existing exporter version-ID parser, shared with native instance labels.
// Returns the exact original version on unknown/custom identifiers.
static inline NSDictionary *PLParseVersionIdentity(NSString *versionId) {
    if (versionId.length == 0) return @{};

    // fabric-loader-<loaderVer>-<mcVer>
    if ([versionId hasPrefix:@"fabric-loader-"]) {
        NSString *rest = [versionId substringFromIndex:@"fabric-loader-".length];
        NSArray *parts = [rest componentsSeparatedByString:@"-"];
        if (parts.count >= 2) {
            NSString *loaderVersion = parts[0];
            NSString *mcVersion = [[parts subarrayWithRange:NSMakeRange(1, parts.count - 1)] componentsJoinedByString:@"-"];
            return @{@"loader": @"fabric", @"loaderVersion": loaderVersion, @"minecraft": mcVersion};
        }
    }

    // quilt-loader-<loaderVer>-<mcVer>
    if ([versionId hasPrefix:@"quilt-loader-"]) {
        NSString *rest = [versionId substringFromIndex:@"quilt-loader-".length];
        NSArray *parts = [rest componentsSeparatedByString:@"-"];
        if (parts.count >= 2) {
            NSString *loaderVersion = parts[0];
            NSString *mcVersion = [[parts subarrayWithRange:NSMakeRange(1, parts.count - 1)] componentsJoinedByString:@"-"];
            return @{@"loader": @"quilt", @"loaderVersion": loaderVersion, @"minecraft": mcVersion};
        }
    }

    // <mcVer>-forge-<loaderVer>
    NSRange forgeRange = [versionId rangeOfString:@"-forge-"];
    if (forgeRange.location != NSNotFound) {
        NSString *mcVersion = [versionId substringToIndex:forgeRange.location];
        NSString *loaderVersion = [versionId substringFromIndex:forgeRange.location + forgeRange.length];
        return @{@"loader": @"forge", @"loaderVersion": loaderVersion, @"minecraft": mcVersion};
    }

    // <mcVer>-neoforge-<loaderVer>
    NSRange neoforgeRange = [versionId rangeOfString:@"-neoforge-"];
    if (neoforgeRange.location != NSNotFound) {
        NSString *mcVersion = [versionId substringToIndex:neoforgeRange.location];
        NSString *loaderVersion = [versionId substringFromIndex:neoforgeRange.location + neoforgeRange.length];
        return @{@"loader": @"neoforge", @"loaderVersion": loaderVersion, @"minecraft": mcVersion};
    }

    // OptiFine variant (exact installed id is still preserved elsewhere).
    NSRange opti = [versionId rangeOfString:@"-OptiFine_"];
    if (opti.location != NSNotFound) {
        return @{@"minecraft":[versionId substringToIndex:opti.location],
                 @"loader":@"optifine",@"loaderVersion":[versionId substringFromIndex:opti.location+opti.length]};
    }
    // 纯 mc 版本（无 loader）
    return @{@"minecraft": versionId};
}
