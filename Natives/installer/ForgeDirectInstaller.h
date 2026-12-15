//
//  ForgeDirectInstaller.h
//  Amethyst
//
//  Direct Forge installer (old + new format) based on FCL logic.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSString *const ForgeDirectInstallerErrorDomain;

typedef NS_ENUM(NSInteger, ForgeDirectInstallerErrorCode) {
    ForgeDirectInstallerErrorInvalidArchive   = 1,
    ForgeDirectInstallerErrorMissingProfile   = 2,
    ForgeDirectInstallerErrorInvalidProfile   = 3,
    ForgeDirectInstallerErrorExtractionFailed = 4,
    ForgeDirectInstallerErrorWriteFailed      = 5,
    ForgeDirectInstallerErrorException        = 6
};

@interface ForgeDirectInstaller : NSObject

+ (BOOL)installForgeFromInstaller:(NSString *)installerPath
                        versionId:(NSString *)versionId
                            error:(NSError * _Nullable * _Nullable)error;

+ (BOOL)installForgeFromInstaller:(NSString *)installerPath
                        versionId:(NSString *)versionId
                          progress:(void (^ _Nullable)(double progress, NSString *stageMessage))progress
                            error:(NSError * _Nullable * _Nullable)error;

// 整合包导入专用：支持自定义 gameDir（写入到 modpack 的 custom_gamedir 子目录）
// customGameDir 为 nil 时使用默认 POJAV_GAME_DIR；skipRegisterVersion=YES 时不写 profile（由调用方自行注册）
+ (BOOL)installForgeFromInstaller:(NSString *)installerPath
                        versionId:(NSString *)versionId
                    customGameDir:(nullable NSString *)customGameDir
              skipRegisterVersion:(BOOL)skipRegisterVersion
                         progress:(void (^ _Nullable)(double progress, NSString *stageMessage))progress
                            error:(NSError * _Nullable * _Nullable)error;

+ (BOOL)isNewFormatInstaller:(NSString *)installerPath;

+ (BOOL)ensureParentVersionExists:(NSString *)minecraftVersion error:(NSError * _Nullable * _Nullable)error;

@end

NS_ASSUME_NONNULL_END
