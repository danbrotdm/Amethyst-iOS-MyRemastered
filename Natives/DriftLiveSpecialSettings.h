#import "Drift/DriftProfileConfigViewController.h"
NS_ASSUME_NONNULL_BEGIN
@interface DriftLiveSpecialSettings : NSObject
@property(nonatomic,weak) UIViewController *host;
@property(nonatomic) BOOL dark;
@property(nonatomic,readonly,getter=isBusy) BOOL busy;
@property(nonatomic,copy,nullable) void (^didOpenPage)(UIViewController*);
@property(nonatomic,copy,nullable) dispatch_block_t didReturnPage;
@property(nonatomic,copy,nullable) dispatch_block_t didChange;
@property(nonatomic,copy,nullable) BOOL (^canChange)(void);
- (BOOL)openRoute:(NSString*)route field:(NSDictionary*)field;
@end
NS_ASSUME_NONNULL_END
