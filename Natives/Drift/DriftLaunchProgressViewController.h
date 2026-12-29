#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface DriftLaunchProgressViewController : UIViewController
@property(nonatomic) BOOL jarMode;
@property(nonatomic,copy,nullable) void (^didCancel)(void);
@property(nonatomic,copy,nullable) void (^didOpenTransfers)(void);
- (instancetype)initWithDark:(BOOL)dark;
- (void)applyProfile:(NSString *)profile version:(NSString *)version phase:(NSString *)phase progress:(double)progress verified:(BOOL)verified jitReady:(BOOL)jitReady cancellable:(BOOL)cancellable;
@end
NS_ASSUME_NONNULL_END
