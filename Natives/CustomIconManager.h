#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface CustomIconManager : NSObject

+ (instancetype)sharedManager;
- (void)saveCustomIcon:(UIImage *)image withCompletion:(void (^ _Nullable)(BOOL success, NSError * _Nullable error))completion;
- (void)setCustomIconWithCompletion:(void (^ _Nullable)(BOOL success, NSError * _Nullable error))completion;
- (BOOL)hasCustomIcon;
- (void)removeCustomIcon;

@end

NS_ASSUME_NONNULL_END
