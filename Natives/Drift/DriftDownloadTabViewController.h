#import <UIKit/UIKit.h>
#import "DriftCatalogViewController.h"
#import "DriftDownloadCenterViewController.h"
NS_ASSUME_NONNULL_BEGIN
/// Owns the catalog and Download Center as one native tab, retaining the
/// catalog query across transfer navigation rather than opening a second entry.
@interface DriftDownloadTabViewController : UIViewController
@property(nonatomic,readonly) BOOL showingCenter;
- (instancetype)initWithCatalog:(DriftCatalogViewController *)catalog center:(DriftDownloadCenterViewController *)center;
- (void)showDownloadCenter;
- (void)showCatalog;
- (void)setDriftContentWidth:(CGFloat)width;
@property(nonatomic,copy,nullable) void (^didOpenRoute)(NSString *route);
@property(nonatomic,copy,nullable) void (^didOpenRecord)(DriftCatalogRecord *record);
@end
NS_ASSUME_NONNULL_END
