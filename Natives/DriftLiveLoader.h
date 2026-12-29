#import "Drift/DriftLoaderPickerViewController.h"
NS_ASSUME_NONNULL_BEGIN
@interface DriftLiveLoader : NSObject
- (DriftLoaderPickerViewController *)pickerForMinecraft:(NSString *)version dark:(BOOL)dark;
/// Background-thread-only loader installation; never registers a profile.
- (BOOL)prepareChoice:(DriftLoaderChoice *)choice root:(NSString *)root gameDirectory:(NSString *)gameDirectory valid:(BOOL (^)(void))valid error:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
