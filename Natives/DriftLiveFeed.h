#import "Drift/DriftFeedViewController.h"
NS_ASSUME_NONNULL_BEGIN
@interface DriftLiveFeed : NSObject
- (DriftFeedViewController*)pageForAnnouncements:(BOOL)announcements dark:(BOOL)dark;
@property(nonatomic,copy,nullable) void (^didReturn)(void);
@property(nonatomic,copy,nullable) void (^didOpenDetail)(UIViewController*);
@property(nonatomic,copy,nullable) void (^didReturnDetail)(void);
@end
NS_ASSUME_NONNULL_END
