#import "Drift/DriftCatalogViewController.h"
#import "Drift/DriftDownloadTabViewController.h"
NS_ASSUME_NONNULL_BEGIN
/// Actual app manifest/provider adapters. No fixture data or HTTP implementation.
@interface DriftLiveCatalog : NSObject
- (void)bindController:(DriftCatalogViewController *)controller;
- (DriftDownloadTabViewController *)makeDownloadTabWithDark:(BOOL)dark liquid:(BOOL)liquid;
@end
NS_ASSUME_NONNULL_END
