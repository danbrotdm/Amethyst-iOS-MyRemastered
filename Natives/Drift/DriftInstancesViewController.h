#import <UIKit/UIKit.h>
#import "DriftProfileLibrary.h"
NS_ASSUME_NONNULL_BEGIN
typedef NS_ENUM(NSInteger,DriftInstanceAction){
    DriftInstanceCreate,DriftInstanceSelect,DriftInstancePlay,DriftInstanceOpenRoute,DriftInstanceBack
};
/// Instance browsing uses a real profile snapshot. The root coordinator handles
/// storage, installation and launch using the exact selected identifier.
@interface DriftInstancesViewController : UIViewController
@property(nonatomic,copy,nullable) void (^didAct)(DriftInstanceAction action, NSString *identifier, NSString *route);
- (instancetype)initWithDark:(BOOL)dark picker:(BOOL)picker;
- (void)applyLibrary:(DriftProfileLibrary *)library;
- (void)setDriftContentWidth:(CGFloat)width;
- (BOOL)showProfileIdentifier:(NSString *)identifier;
@end
NS_ASSUME_NONNULL_END
