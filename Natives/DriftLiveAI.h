#import "Drift/DriftAIViewController.h"
NS_ASSUME_NONNULL_BEGIN
@interface DriftLiveAI : NSObject
@property(nonatomic,copy,nullable) void (^openSafety)(void);
@property(nonatomic,readonly,getter=isBusy) BOOL busy;
- (DriftAIViewController *)makeAIWithDark:(BOOL)dark liquid:(BOOL)liquid;
- (void)refresh;
@end
NS_ASSUME_NONNULL_END
