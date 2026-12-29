#import "Drift/DriftAccountsViewController.h"
NS_ASSUME_NONNULL_BEGIN
@interface DriftLiveAccounts : NSObject
@property(nonatomic,readonly,getter=isBusy) BOOL busy;
@property(nonatomic,copy,nullable) void (^didChange)(void);
@property(nonatomic,copy,nullable) void (^didReturn)(void);
@property(nonatomic,copy,nullable) void (^avatarAction)(NSString *,NSString *);
- (DriftAccountsViewController *)makeAccountsWithDark:(BOOL)dark;
- (void)refreshAccounts;
@end
NS_ASSUME_NONNULL_END
