#import <UIKit/UIKit.h>
#import "DriftCatalogViewController.h"
#import "DriftLoaderPickerViewController.h"
NS_ASSUME_NONNULL_BEGIN
@interface DriftCreateInstanceViewController : UIViewController
@property(nonatomic,copy,nullable) void (^fetchVersions)(void (^reply)(NSArray<DriftCatalogRecord *> * _Nullable,NSError * _Nullable));
@property(nonatomic,copy,nullable) void (^createVanilla)(NSString *,DriftCatalogRecord *,void (^reply)(NSString * _Nullable,NSError * _Nullable));
@property(nonatomic,copy,nullable) void (^createWithLoader)(NSString *,DriftCatalogRecord *,DriftLoaderChoice *,void (^reply)(NSString * _Nullable,NSError * _Nullable));
@property(nonatomic,copy) NSDictionary<NSString*,NSArray<NSString*>*> *controlOptions;
@property(nonatomic,readonly,copy) NSDictionary<NSString*,NSString*> *selectedControls;
- (void)applyLoaderChoice:(DriftLoaderChoice *)choice;
@property(nonatomic,copy,nullable) void (^didRequestLoader)(DriftCatalogRecord * _Nullable);
@property(nonatomic,copy,nullable) void (^didRequestImport)(void);
@property(nonatomic,copy,nullable) void (^didRequestBack)(void);
@property(nonatomic,copy,nullable) void (^didCreateProfile)(NSString *identifier);
@property(nonatomic,copy,nullable) void (^didOpenTransfers)(void);
- (instancetype)initWithDark:(BOOL)dark version:(nullable DriftCatalogRecord *)version;
@end
@interface DriftModpackReviewViewController : UIViewController
@property(nonatomic,copy,nullable) void (^loadInfo)(void (^reply)(NSDictionary * _Nullable,NSError * _Nullable));
@property(nonatomic,copy,nullable) void (^importInfo)(NSDictionary *,void (^reply)(NSError * _Nullable));
@property(nonatomic,copy,nullable) void (^didRequestBack)(void);
@property(nonatomic,copy,nullable) void (^didOpenTransfers)(void);
@property(nonatomic,copy,nullable) void (^didImport)(void);
- (instancetype)initWithDark:(BOOL)dark;
@end
NS_ASSUME_NONNULL_END
