#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
@interface DriftControlsLibraryViewController : UIViewController
@property(nonatomic,copy,nullable) dispatch_block_t didReturn,didImport,didController,didNew;
@property(nonatomic,copy,nullable) void (^didApply)(NSString *name,BOOL instanceOnly);
@property(nonatomic,copy,nullable) void (^didEdit)(NSString *name,BOOL duplicate);
@property(nonatomic,copy,nullable) void (^didExport)(NSString *name);
@property(nonatomic,copy,nullable) void (^didManage)(NSString *name);
@property(nonatomic,copy,nullable) void (^didSetLeftHanded)(BOOL on);
@property(nonatomic,copy,nullable) void (^didSetAutoHide)(BOOL on);
@property(nonatomic,copy,nullable) void (^didSetControllerInput)(CGFloat deadzone,CGFloat sensitivity);
- (instancetype)initWithDark:(BOOL)dark;
- (void)applyItems:(NSArray<NSDictionary *> *)items active:(NSString *)active leftHanded:(BOOL)left autoHide:(BOOL)hide;
- (void)selectPersonalLayout:(NSString *)name;
- (void)applyControllerDeadzone:(CGFloat)deadzone sensitivity:(CGFloat)sensitivity;
@end
NS_ASSUME_NONNULL_END
