#import <Foundation/Foundation.h>
#import "Drift/DriftCatalogViewController.h"
#import "Drift/DriftAssetDetailViewController.h"
#import "Drift/DriftCreateInstanceViewController.h"
NS_ASSUME_NONNULL_BEGIN
/// Native creation coordinator; publish a vanilla profile only after the
/// existing resource loader reports a verified terminal state.
@interface DriftLiveInstanceCreation : NSObject
@property(nonatomic,readonly,getter=isBusy) BOOL busy;
- (DriftCreateInstanceViewController *)createControllerWithDark:(BOOL)dark version:(nullable DriftCatalogRecord *)version;
- (DriftModpackReviewViewController *)reviewControllerWithDark:(BOOL)dark localURL:(NSURL *)url;
- (DriftModpackReviewViewController *)reviewControllerWithDark:(BOOL)dark record:(DriftCatalogRecord *)record release:(DriftAssetRelease *)release;
- (DriftLoaderPickerViewController *)loaderPickerForVersion:(DriftCatalogRecord *)version dark:(BOOL)dark;
- (void)createWithLoaderName:(NSString *)name version:(DriftCatalogRecord *)version choice:(DriftLoaderChoice *)choice controls:(NSDictionary*)controls completion:(void (^)(NSString * _Nullable,NSError * _Nullable))completion;
- (void)changeLoaderForProfile:(NSString*)identifier expected:(NSDictionary*)expected choice:(DriftLoaderChoice*)choice completion:(void(^)(NSError* _Nullable error))completion;
- (void)createVanillaWithName:(NSString *)name version:(DriftCatalogRecord *)version controls:(NSDictionary*)controls completion:(void (^)(NSString * _Nullable profileIdentifier,NSError * _Nullable error))completion;
- (void)parseLocalModpack:(NSURL *)url completion:(void (^)(NSDictionary * _Nullable info,NSError * _Nullable error))completion;
- (void)fetchModpack:(DriftCatalogRecord *)record release:(DriftAssetRelease *)release completion:(void (^)(NSDictionary * _Nullable info,NSError * _Nullable error))completion;
- (void)discardReviewedModpack;
- (void)importReviewedModpack:(NSDictionary *)info completion:(void (^)(NSError * _Nullable error))completion;
@end
NS_ASSUME_NONNULL_END
