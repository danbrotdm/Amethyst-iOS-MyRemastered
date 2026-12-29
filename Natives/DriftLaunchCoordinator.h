#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
/// Owns real resource verification, existing JIT enablers and game-surface handoff
/// without creating any legacy launcher presentation controller.
@interface DriftLaunchCoordinator : NSObject
@property(nonatomic,readonly,getter=isBusy) BOOL busy;
@property(nonatomic,readonly) BOOL verified,jarLaunch;
@property(nonatomic,copy,readonly,nullable) NSString*jarFileName;
@property(nonatomic,readonly) double progress;
@property(nonatomic,copy,readonly) NSString *phase;
@property(nonatomic,copy,readonly,nullable) NSString *profileIdentifier,*versionIdentifier,*taskIdentifier;
@property(nonatomic,copy,nullable) void (^didChange)(void);
@property(nonatomic,copy,nullable) void (^needsAccount)(NSString *profileIdentifier);
@property(nonatomic,copy,nullable) void (^didFail)(NSString *message);
@property(nonatomic,copy,nullable) void (^didHandoff)(void);
- (instancetype)initWithHost:(UIViewController *)host;
- (void)launchSelectedProfile;
- (void)launchJarAtURL:(NSURL*)url;
- (void)cancel;
- (void)hostDidDisappear;
- (void)hostDidAppear;
+ (BOOL)jitReady;
+ (NSString *)jitLabel;
@end
NS_ASSUME_NONNULL_END
