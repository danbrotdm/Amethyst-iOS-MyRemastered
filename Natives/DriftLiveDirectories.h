#import "Drift/DriftProfileConfigViewController.h"
NS_ASSUME_NONNULL_BEGIN
@interface DriftLiveDirectories : NSObject
@property(nonatomic,copy,nullable) BOOL (^canChange)(void);
@property(nonatomic,copy,nullable) dispatch_block_t didReturn;
@property(nonatomic,copy,nullable) dispatch_block_t didChange;
- (DriftProfileConfigViewController*)pageWithDark:(BOOL)dark;
@end
NS_ASSUME_NONNULL_END
