#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface DriftLoaderChoice : NSObject
@property(nonatomic,copy) NSString *kind,*version,*minecraft,*label;
@property(nonatomic,copy) NSDictionary *raw;
- (nullable NSString *)installedVersionIdentifier;
@end
typedef void (^DriftLoaderChoicesReply)(NSArray<DriftLoaderChoice *> * _Nullable,NSError * _Nullable);
@interface DriftLoaderPickerViewController : UIViewController
@property(nonatomic,copy,nullable) NSString *initialKind;
@property(nonatomic,copy,nullable) void (^fetchChoices)(NSString *kind,NSString *minecraft,DriftLoaderChoicesReply reply);
@property(nonatomic,copy,nullable) void (^didChoose)(DriftLoaderChoice *);
@property(nonatomic,copy,nullable) void (^didReturn)(void);
- (instancetype)initWithMinecraft:(NSString *)minecraft dark:(BOOL)dark;
@end
NS_ASSUME_NONNULL_END
