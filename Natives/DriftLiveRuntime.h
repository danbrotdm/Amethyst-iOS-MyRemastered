#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
@interface DriftLiveRuntime : NSObject
@property(nonatomic,readonly,getter=isBusy) BOOL busy;
@property(nonatomic,readonly,copy) NSString *status;
@property(nonatomic,copy,nullable) dispatch_block_t didChange;
- (void)importURL:(NSURL*)url completion:(void(^)(NSString* _Nullable importedName,NSString* _Nullable error))completion;
- (void)cancel;
+ (nullable NSDictionary*)runtimeInfoAtPath:(NSString*)path external:(BOOL)external;
@end
NS_ASSUME_NONNULL_END
