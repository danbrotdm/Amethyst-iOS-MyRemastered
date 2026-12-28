#import <UIKit/UIKit.h>
#import "DriftLayout.h"

/// A clean UIKit root. All app-owned destinations must be registered before
/// installing this controller as the production root.
@interface DriftShellViewController : UIViewController
@property(nonatomic,readonly) NSInteger selectedIndex;
@property(nonatomic,readonly) BOOL allDestinationsRegistered;
@property(nonatomic,readonly) DriftLayout currentLayout;
- (instancetype)initWithTitles:(NSArray<NSString *> *)titles liquid:(BOOL)liquid dark:(BOOL)dark;
- (void)registerDestination:(UIViewController *)controller atIndex:(NSInteger)index;
- (BOOL)selectDestination:(NSInteger)index;
- (void)applyLiquid:(BOOL)liquid dark:(BOOL)dark;
- (void)setScenicImage:(UIImage *)image;
@end
