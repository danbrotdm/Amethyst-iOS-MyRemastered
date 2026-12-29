#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface DriftTouchCanvasViewController : UIViewController
@property(nonatomic,copy,nullable) dispatch_block_t didReturn;
/// Real saved landscape control-area dimensions, in points. Zero uses the preview screen.
@property(nonatomic) CGSize gameAreaSize;
@property(nonatomic,readonly) BOOL hasUnsavedChanges;
@property(nonatomic,copy,nullable) NSString* _Nullable(^saveMap)(NSData*);
- (instancetype)initWithMap:(NSData*)data preferredScale:(CGFloat)scale dark:(BOOL)dark;
@end
NS_ASSUME_NONNULL_END
