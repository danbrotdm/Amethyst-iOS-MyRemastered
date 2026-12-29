#import "Drift/DriftProfileConfigViewController.h"
NS_ASSUME_NONNULL_BEGIN
@interface DriftLiveServers : NSObject
@property(nonatomic,copy,nullable) dispatch_block_t didReturn;
@property(nonatomic,copy,nullable) void(^didOpenDetail)(UIViewController*);
@property(nonatomic,copy,nullable) dispatch_block_t didReturnDetail;
@property(nonatomic,copy,nullable) dispatch_block_t didChange;
@property(nonatomic,copy,nullable) BOOL(^canEdit)(void);
- (nullable DriftProfileConfigViewController*)pageForProfile:(NSString*)identifier dark:(BOOL)dark;
@end
NS_ASSUME_NONNULL_END
