#import "Drift/DriftResourceManagerViewController.h"
NS_ASSUME_NONNULL_BEGIN
@interface DriftLiveResources : NSObject
@property(nonatomic,readonly,getter=isBusy) BOOL busy;
@property(nonatomic,copy,nullable) BOOL (^canMutate)(void);
- (nullable DriftResourceManagerViewController *)managerForProfile:(NSString *)identifier kind:(NSString *)kind dark:(BOOL)dark;
@end
NS_ASSUME_NONNULL_END
