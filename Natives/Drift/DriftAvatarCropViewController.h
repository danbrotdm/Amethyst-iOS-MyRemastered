#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface DriftAvatarCropViewController : UIViewController
@property(nonatomic,copy,nullable) void (^didChoose)(UIImage *image);
@property(nonatomic,copy,nullable) void (^didCancel)(void);
- (instancetype)initWithImage:(UIImage *)image dark:(BOOL)dark;
@end
NS_ASSUME_NONNULL_END
