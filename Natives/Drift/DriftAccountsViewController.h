#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
/// Display-only account metadata; never retain credentials in the view tree.
@interface DriftAccountSummary : NSObject
@property(nonatomic,copy) NSString *identifier,*name,*kind,*status,*gamertag;
@property(nonatomic,strong,nullable) UIImage *avatar;
+ (nullable instancetype)summaryWithIdentifier:(NSString *)identifier record:(NSDictionary *)record;
@end
typedef void (^DriftAccountResult)(BOOL terminal,NSString * _Nullable message);
@interface DriftAccountsViewController : UIViewController
@property(nonatomic,copy,nullable) void (^selectAccount)(NSString *,DriftAccountResult);
@property(nonatomic,copy,nullable) void (^signIn)(NSString *kind,NSDictionary *input,DriftAccountResult);
@property(nonatomic,copy,nullable) void (^signOut)(NSString *,DriftAccountResult);
@property(nonatomic,copy,nullable) void (^avatarAction)(NSString *identifier,NSString *action);
@property(nonatomic,copy,nullable) void (^didReturn)(void);
- (instancetype)initWithDark:(BOOL)dark;
- (void)applyAccounts:(NSArray<DriftAccountSummary *> *)accounts selected:(nullable NSString *)identifier;
- (void)setDriftContentWidth:(CGFloat)width;
@end
NS_ASSUME_NONNULL_END
