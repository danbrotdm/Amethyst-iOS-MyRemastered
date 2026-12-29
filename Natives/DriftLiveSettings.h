#import "Drift/DriftSettingsViewController.h"
NS_ASSUME_NONNULL_BEGIN
/// Existing preference data/side effects; specialized screens are forwarded
/// to the native root's route registry.
@interface DriftLiveSettings : NSObject
- (DriftSettingsViewController *)makeSettingsWithDark:(BOOL)dark;
@property(nonatomic,copy,nullable) void (^didOpenRoute)(NSString *route, NSDictionary *field);
@end
NS_ASSUME_NONNULL_END
