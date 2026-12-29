#import "Drift/DriftShellViewController.h"
#import "PLTaskProgressViewController.h"
NS_ASSUME_NONNULL_BEGIN
/// Native Air launcher root. The original Minecraft game surface remains
/// a separate runtime; launcher routes are owned by the Drift shell.
@interface DriftNativeRootViewController : DriftShellViewController <PLNativeDownloadDetailPresenting>
- (instancetype)init;
- (void)presentStartupIsolationReminder;
- (void)reloadNativeLanguage;
- (void)showNativeDownloadDetailWithTaskId:(NSString *)taskId;
@end
NS_ASSUME_NONNULL_END
