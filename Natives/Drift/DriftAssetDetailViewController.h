#import <UIKit/UIKit.h>
#import "DriftCatalogViewController.h"
#import "DriftProfileLibrary.h"
NS_ASSUME_NONNULL_BEGIN
@interface DriftAssetRelease : NSObject
@property(nonatomic,copy) NSString *identifier,*projectIdentifier,*name,*versionNumber,*releaseType;
@property(nonatomic,copy) NSArray<NSString *> *gameVersions,*loaders;
@property(nonatomic,copy) NSDictionary *raw,*primaryFile;
@property(nonatomic) DriftCatalogSource source;
- (BOOL)matchesRecord:(DriftCatalogRecord *)record;
- (BOOL)compatibleWithProfile:(DriftInstanceSummary *)profile category:(NSString *)category;
- (nullable NSString *)downloadURL;
- (nullable NSString *)fileSHA1;
@end
@interface DriftAssetReview : NSObject
@property(nonatomic,strong) DriftCatalogRecord *record;
@property(nonatomic,strong) DriftAssetRelease *assetRelease;
@property(nonatomic,strong) DriftInstanceSummary *target;
@property(nonatomic,copy) NSArray<NSString *> *required,*optional;
@property(nonatomic,strong,nullable) id serviceContext;
@end
typedef void (^DriftAssetReleaseReply)(NSArray<DriftAssetRelease *> * _Nullable,NSError * _Nullable);
typedef void (^DriftAssetReviewReply)(DriftAssetReview * _Nullable,NSError * _Nullable);
@interface DriftAssetDetailViewController : UIViewController
@property(nonatomic,copy,nullable) NSString *preferredProfileIdentifier,*requiredProfileIdentifier;
@property(nonatomic,copy,nullable) void (^fetchReleases)(DriftCatalogRecord *,DriftAssetReleaseReply);
@property(nonatomic,copy,nullable) DriftProfileLibrary * (^profileLibrary)(void);
@property(nonatomic,copy,nullable) void (^prepareReview)(DriftCatalogRecord *,DriftAssetRelease *,DriftInstanceSummary *,DriftAssetReviewReply);
@property(nonatomic,copy,nullable) void (^installReview)(DriftAssetReview *,void (^reply)(NSError * _Nullable));
@property(nonatomic,copy,nullable) void (^didRequestBack)(void);
@property(nonatomic,copy,nullable) void (^didRequestNewInstance)(DriftCatalogRecord *,DriftAssetRelease *);
@property(nonatomic,copy,nullable) void (^didOpenTransfers)(void);
- (instancetype)initWithRecord:(DriftCatalogRecord *)record dark:(BOOL)dark;
@end
NS_ASSUME_NONNULL_END
