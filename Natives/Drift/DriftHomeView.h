#import <UIKit/UIKit.h>
#import "DriftLayout.h"

/// Presentation-only state. The owning controller obtains it from the existing
/// account/profile/JIT/launch coordinator; sample records belong only in tests.
@interface DriftProfileSummary : NSObject
@property(nonatomic,copy) NSString *identifier;
@property(nonatomic,copy) NSString *name;
@property(nonatomic,copy) NSString *subtitle;
@property(nonatomic,strong) UIImage *icon;
@property(nonatomic,strong) UIColor *tileColor;
@end

@interface DriftHomeState : NSObject
@property(nonatomic,strong) DriftProfileSummary *selected;
@property(nonatomic,copy) NSArray<DriftProfileSummary *> *recents;
@property(nonatomic,copy) NSString *launchTitle;
@property(nonatomic) BOOL launchEnabled;
@property(nonatomic,copy) NSString *jitTitle;
@property(nonatomic) BOOL jitReady;
@property(nonatomic,copy) NSString *runtime;
@property(nonatomic,strong) UIImage *avatar;
@property(nonatomic,copy) NSString *avatarInitials;
@end

typedef NS_ENUM(NSInteger,DriftHomeAction) {
    DriftHomeTools, DriftHomeAccount, DriftHomeChooseProfile, DriftHomeLaunch,
    DriftHomeJIT, DriftHomeManage, DriftHomeChooseRecent
};

@interface DriftHomeView : UIView
@property(nonatomic,copy) void (^didAct)(DriftHomeAction action, NSString *identifier);
- (instancetype)initWithLiquid:(BOOL)liquid;
- (void)applyState:(DriftHomeState *)state;
- (void)setDriftLayout:(DriftLayout)layout;
- (void)setBackdropContrast:(CGFloat)strength;
@end
