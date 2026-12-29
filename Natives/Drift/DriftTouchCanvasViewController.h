#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface DriftTouchCanvasViewController : UIViewController
@property(nonatomic,copy,nullable) dispatch_block_t didReturn;
@property(nonatomic,copy,nullable) NSString* _Nullable(^saveMap)(NSData*);
- (instancetype)initWithMap:(NSData*)data preferredScale:(CGFloat)scale dark:(BOOL)dark;
@end
NS_ASSUME_NONNULL_END
