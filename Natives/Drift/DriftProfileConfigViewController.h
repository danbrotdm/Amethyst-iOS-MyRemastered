#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface DriftProfileConfigViewController : UIViewController
@property(nonatomic,copy,nullable) void (^writeValue)(NSString *,NSString *,void (^reply)(NSString * _Nullable));
@property(nonatomic,copy,nullable) void (^didOpenRoute)(NSString *);
@property(nonatomic,copy,nullable) void (^didReturn)(void);
- (instancetype)initWithTitle:(NSString *)title dark:(BOOL)dark;
- (void)applyName:(NSString *)name fields:(NSArray<NSDictionary *> *)fields;
@end
NS_ASSUME_NONNULL_END
