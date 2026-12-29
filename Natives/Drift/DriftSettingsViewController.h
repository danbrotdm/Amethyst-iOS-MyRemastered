#import <UIKit/UIKit.h>
#import "DriftSettingsSchema.h"
NS_ASSUME_NONNULL_BEGIN
@interface DriftSettingsViewController : UIViewController
@property(nonatomic,copy,nullable) id _Nullable (^readValue)(NSDictionary *field);
@property(nonatomic,copy,nullable) NSError * _Nullable (^writeValue)(NSDictionary *field,id value);
@property(nonatomic,copy,nullable) NSArray<NSDictionary *> * _Nullable (^optionsForField)(NSDictionary *field);
@property(nonatomic,copy,nullable) NSArray<NSNumber *> * _Nullable (^rangeForField)(NSDictionary *field);
@property(nonatomic,copy,nullable) BOOL (^isFieldEnabled)(NSDictionary *field);
@property(nonatomic,copy,nullable) void (^didOpenRoute)(NSString *destination,NSDictionary *field);
@property(nonatomic,readonly,copy,nullable) NSString *currentRoute;
- (instancetype)initWithDark:(BOOL)dark;
- (void)setDriftContentWidth:(CGFloat)width;
- (void)refreshSettings;
- (BOOL)showSettingsRoute:(NSString *)route;
@end
NS_ASSUME_NONNULL_END
