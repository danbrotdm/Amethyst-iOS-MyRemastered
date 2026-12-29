#import <UIKit/UIKit.h>
#import "DriftLayout.h"

NS_ASSUME_NONNULL_BEGIN

/// A clean UIKit root. All app-owned destinations must be registered before
/// installing this controller as the production root.
@interface DriftShellViewController : UIViewController
@property(nonatomic,readonly) NSInteger selectedIndex;
@property(nonatomic,readonly) BOOL allDestinationsRegistered;
@property(nonatomic,readonly) DriftLayout currentLayout;
@property(nonatomic,strong,readonly,nullable) UIViewController *visibleDestination;
@property(nonatomic,copy,nullable) BOOL (^canSelectTab)(NSInteger index);
@property(nonatomic,copy,nullable) void (^didSelectTab)(NSInteger index);
- (instancetype)initWithTitles:(NSArray<NSString *> *)titles liquid:(BOOL)liquid dark:(BOOL)dark;
- (void)registerDestination:(UIViewController *)controller atIndex:(NSInteger)index;
- (BOOL)selectDestination:(NSInteger)index;
/// Native route stacks may replace a tab destination without mounting another UI.
- (BOOL)replaceDestination:(UIViewController *)controller atIndex:(NSInteger)index;
- (void)applyLiquid:(BOOL)liquid dark:(BOOL)dark;
- (void)setScenicImage:(nullable UIImage *)image;
- (void)applyCustomBackground:(nullable UIImage *)image videoURL:(nullable NSURL *)videoURL opacity:(CGFloat)opacity blur:(CGFloat)blur;
@end

NS_ASSUME_NONNULL_END
