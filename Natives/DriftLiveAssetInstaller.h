#import "Drift/DriftAssetDetailViewController.h"
NS_ASSUME_NONNULL_BEGIN
/// Binds native detail/review to the existing provider, dependency and file services.
@interface DriftLiveAssetInstaller : NSObject
- (DriftAssetDetailViewController *)detailForRecord:(DriftCatalogRecord *)record dark:(BOOL)dark;
@end
NS_ASSUME_NONNULL_END
