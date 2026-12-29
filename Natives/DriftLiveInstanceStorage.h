#import "Drift/DriftProfileConfigViewController.h"
NS_ASSUME_NONNULL_BEGIN
@interface DriftLiveInstanceStorage : NSObject
@property(nonatomic,readonly,getter=isBusy) BOOL busy;
@property(nonatomic,copy,nullable) BOOL (^canMutate)(void);
@property(nonatomic,copy,nullable) void (^didReturn)(void);
- (nullable DriftProfileConfigViewController *)pageForProfile:(NSString *)identifier export:(BOOL)exportMode dark:(BOOL)dark;
@end
NS_ASSUME_NONNULL_END
