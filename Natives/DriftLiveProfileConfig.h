#import "Drift/DriftProfileConfigViewController.h"
NS_ASSUME_NONNULL_BEGIN
@interface DriftLiveProfileConfig : NSObject
@property(nonatomic,readonly,getter=isBusy) BOOL busy;
@property(nonatomic,copy,nullable) void (^didChange)(NSString *identifier);
@property(nonatomic,copy,nullable) void (^didOpenSettings)(NSString *route);
@property(nonatomic,copy,nullable) BOOL (^canEdit)(void);
- (nullable DriftProfileConfigViewController *)editorForProfile:(NSString *)identifier route:(NSString *)route dark:(BOOL)dark;
@end
NS_ASSUME_NONNULL_END
