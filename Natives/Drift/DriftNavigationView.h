#import <UIKit/UIKit.h>
#import "DriftLayout.h"

/// The same native dock/rail instance survives rotation. No system tab bar or
/// compact title/right-of-icon arrangement is used.
@interface DriftNavigationView : UIVisualEffectView
@property(nonatomic,copy) void (^didSelect)(NSInteger index);
@property(nonatomic) NSInteger selectedIndex;
- (instancetype)initWithTitles:(NSArray<NSString *> *)titles liquid:(BOOL)liquid dark:(BOOL)dark;
- (void)setDriftLayout:(DriftLayout)layout;
- (void)setLiquid:(BOOL)liquid dark:(BOOL)dark;
- (void)setBackdropContrast:(CGFloat)strength;
@end
