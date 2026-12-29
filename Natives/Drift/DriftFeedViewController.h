#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface DriftFeedViewController : UIViewController
@property(nonatomic,copy,nullable) dispatch_block_t didReturn;
@property(nonatomic,copy,nullable) dispatch_block_t didRefresh;
@property(nonatomic,copy,nullable) dispatch_block_t didLoadMore;
@property(nonatomic,copy,nullable) void (^didChoose)(NSDictionary *);
- (instancetype)initWithTitle:(NSString *)title dark:(BOOL)dark;
- (void)applyItems:(NSArray<NSDictionary *> *)items message:(nullable NSString *)message loading:(BOOL)loading more:(BOOL)more;
@end
@interface DriftArticleViewController : UIViewController
@property(nonatomic,copy,nullable) dispatch_block_t didReturn;
@property(nonatomic,copy,nullable) dispatch_block_t didOpenLink;
- (instancetype)initWithTitle:(NSString*)title subtitle:(NSString*)subtitle body:(NSAttributedString*)body linkTitle:(nullable NSString*)linkTitle dark:(BOOL)dark;
@end
NS_ASSUME_NONNULL_END
