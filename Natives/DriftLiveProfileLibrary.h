#import "Drift/DriftProfileLibrary.h"
NS_ASSUME_NONNULL_BEGIN
/// Production-only adapter. Reads the existing profile store and preserves its
/// existing selection/save/notification contract.
@interface DriftLiveProfileLibrary : NSObject
- (DriftProfileLibrary *)snapshot;
- (BOOL)selectIdentifier:(NSString *)identifier;
@end
NS_ASSUME_NONNULL_END
