#import "Drift/DriftProfileConfigViewController.h"
NS_ASSUME_NONNULL_BEGIN
@interface DriftLiveMultiplayer : NSObject
@property(nonatomic,copy,nullable) dispatch_block_t didReturn;
@property(nonatomic,copy,nullable) dispatch_block_t didOpenServers;
- (DriftProfileConfigViewController*)pageWithPlayer:(nullable NSString*)player dark:(BOOL)dark;
@end
NS_ASSUME_NONNULL_END
