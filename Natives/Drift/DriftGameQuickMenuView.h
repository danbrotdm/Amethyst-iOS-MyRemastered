#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface DriftGameQuickMenuView : UIView
@property(nonatomic,copy,nullable) void (^actionHandler)(NSInteger action);
@property(nonatomic,copy,nullable) void (^closeHandler)(void);
- (void)updateValues:(NSDictionary<NSNumber *,NSString *> *)values;
@end
NS_ASSUME_NONNULL_END
