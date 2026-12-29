#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
typedef NS_ENUM(NSInteger,DriftCatalogSource){DriftCatalogMinecraft=0,DriftCatalogModrinth=1,DriftCatalogCurseForge=2};
@interface DriftCatalogRecord : NSObject
@property(nonatomic,copy) NSString *identifier,*title,*subtitle,*category;
@property(nonatomic,copy) NSDictionary *raw;
@property(nonatomic) DriftCatalogSource source;
+ (nullable instancetype)project:(NSDictionary *)raw requestedSource:(DriftCatalogSource)source;
+ (NSArray<DriftCatalogRecord *> *)versions:(NSArray *)manifest query:(NSString *)query filter:(NSInteger)filter;
@end
@interface DriftCatalogRequest : NSObject
@property(nonatomic,copy) NSString *category,*query,*gameVersion,*loader,*sort;
@property(nonatomic) DriftCatalogSource source;
@property(nonatomic) NSUInteger offset;
@property(nonatomic) NSInteger versionFilter;
@end
typedef void (^DriftCatalogReply)(NSArray<DriftCatalogRecord *> * _Nullable results,BOOL hasMore,NSError * _Nullable error);
typedef void (^DriftCatalogFetch)(DriftCatalogRequest *request,DriftCatalogReply reply);
/// One native catalog with vertical pills and exact source-aware record identity.
@interface DriftCatalogViewController : UIViewController
@property(nonatomic,copy,nullable) DriftCatalogFetch fetch;
@property(nonatomic,copy,nullable) DriftCatalogSource (^sourceForCategory)(NSString *category);
@property(nonatomic,copy,nullable) void (^didSetSource)(NSString *category,DriftCatalogSource source);
@property(nonatomic,copy,nullable) void (^bindIcon)(UIImageView *imageView, DriftCatalogRecord *record);
@property(nonatomic,copy,nullable) void (^cancelIcon)(UIImageView *imageView);
@property(nonatomic,copy,nullable) void (^didOpenRecord)(DriftCatalogRecord *record);
@property(nonatomic,copy,nullable) void (^didOpenRoute)(NSString *route);
@property(nonatomic,copy,readonly) NSArray<DriftCatalogRecord *> *records;
@property(nonatomic,readonly) BOOL loading;
- (instancetype)initWithDark:(BOOL)dark liquid:(BOOL)liquid;
- (void)setDriftContentWidth:(CGFloat)width;
- (void)selectCategory:(NSString *)category;
- (void)reloadCatalog;
@end
NS_ASSUME_NONNULL_END
