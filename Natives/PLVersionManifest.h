#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Shared, bounded manifest fetch for both launcher views. Completion always runs on main.
@interface PLVersionManifest : NSObject
+ (void)fetchWithCompletion:(void (^)(NSDictionary * _Nullable manifest, NSError * _Nullable error))completion;
@end

NS_ASSUME_NONNULL_END
