#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
typedef void (^DriftResourceReply)(NSString * _Nullable error);
typedef void (^DriftResourceListReply)(NSArray<NSDictionary *> *,NSString * _Nullable error);
/// Each record has exact relative id/name/detail, status, toggle capability
/// and optional update summary. Actual file operations belong to the live adapter.
@interface DriftResourceManagerViewController : UIViewController
@property(nonatomic,copy,nullable) void (^fetch)(DriftResourceListReply);
@property(nonatomic,copy,nullable) void (^mutate)(NSString *identifier,BOOL remove,DriftResourceReply);
@property(nonatomic,copy,nullable) void (^importFile)(NSURL *,NSString *target,DriftResourceReply);
@property(nonatomic,copy,nullable) NSArray<NSDictionary *> * (^importTargets)(void);
@property(nonatomic,copy,nullable) NSURL * _Nullable (^exportURL)(NSString *identifier);
@property(nonatomic,copy,nullable) void (^checkUpdates)(DriftResourceListReply);
@property(nonatomic,copy,nullable) void (^update)(NSString *identifier,DriftResourceReply);
@property(nonatomic,copy,nullable) void (^didBrowse)(void);
@property(nonatomic,copy,nullable) void (^didReturn)(void);
- (instancetype)initWithTitle:(NSString *)title profileName:(NSString *)profileName kind:(NSString *)kind dark:(BOOL)dark;
- (void)setDriftContentWidth:(CGFloat)width;
- (void)refresh;
@end
NS_ASSUME_NONNULL_END
