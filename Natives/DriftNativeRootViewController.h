#import "Drift/DriftShellViewController.h"
#import "PLTaskProgressViewController.h"
NS_ASSUME_NONNULL_BEGIN
/// Candidate production root. SceneDelegate activation is gated on complete
/// native route coverage and full-app build/device verification.
@interface DriftNativeRootViewController : DriftShellViewController <PLNativeDownloadDetailPresenting>
- (instancetype)init;
- (void)showNativeDownloadDetailWithTaskId:(NSString *)taskId;
@end
NS_ASSUME_NONNULL_END
