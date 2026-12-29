#import <UIKit/UIKit.h>
#import "DriftCatalogViewController.h"
#import "DriftDownloadCenterViewController.h"
#import "DriftAssetDetailViewController.h"
NS_ASSUME_NONNULL_BEGIN
/// Owns the catalog and Download Center as one native tab, retaining the
/// catalog query across transfer navigation rather than opening a second entry.
@interface DriftDownloadTabViewController : UIViewController
@property(nonatomic,readonly) BOOL showingCenter;
@property(nonatomic,strong,readonly,nullable) DriftAssetDetailViewController *assetDetail;
@property(nonatomic,copy,nullable) DriftAssetDetailViewController * (^makeAssetDetail)(DriftCatalogRecord *record);
@property(nonatomic,copy,nullable) void (^didRequestNewInstance)(DriftCatalogRecord *record,DriftAssetRelease *release);
- (instancetype)initWithCatalog:(DriftCatalogViewController *)catalog center:(DriftDownloadCenterViewController *)center;
- (void)showDownloadCenter;
- (BOOL)showTransferIdentifier:(NSString *)identifier;
@property(nonatomic,copy,nullable) BOOL (^canLeaveCenter)(void);
- (void)showCatalog;
- (void)showCategory:(NSString *)category preferredProfile:(nullable NSString *)identifier;
- (BOOL)showAssetRecord:(DriftCatalogRecord *)record;
- (void)setDriftContentWidth:(CGFloat)width;
@property(nonatomic,copy,nullable) void (^didOpenRoute)(NSString *route);
@property(nonatomic,copy,nullable) void (^didOpenRecord)(DriftCatalogRecord *record);
@end
NS_ASSUME_NONNULL_END
