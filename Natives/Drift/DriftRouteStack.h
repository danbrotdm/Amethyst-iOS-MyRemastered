#import "DriftShellViewController.h"
NS_ASSUME_NONNULL_BEGIN
/// Each tab retains its native route history, but only the selected route is
/// mounted in the shell. Returning from a subpage restores the same controller.
@interface DriftRouteStack : NSObject
- (instancetype)initWithShell:(DriftShellViewController *)shell roots:(NSArray<UIViewController *> *)roots;
- (nullable UIViewController *)topOfTab:(NSInteger)index;
- (BOOL)push:(UIViewController *)controller tab:(NSInteger)index;
- (BOOL)popTab:(NSInteger)index;
- (BOOL)resetTab:(NSInteger)index;
@end
NS_ASSUME_NONNULL_END
