#import "DriftDownloadTabViewController.h"
@interface DriftDownloadTabViewController ()
@property(nonatomic,strong) DriftCatalogViewController *catalog;
@property(nonatomic,strong) DriftDownloadCenterViewController *center;
@property(nonatomic,strong,nullable) UIViewController *visible;
@property(nonatomic,readwrite) BOOL showingCenter;
@property(nonatomic,strong,readwrite,nullable) DriftAssetDetailViewController *assetDetail;
@property(nonatomic) CGFloat width;
@property(nonatomic,copy) NSString *preferredProfile;
@end
@implementation DriftDownloadTabViewController
- (instancetype)initWithCatalog:(DriftCatalogViewController *)catalog center:(DriftDownloadCenterViewController *)center{
    if((self=[super initWithNibName:nil bundle:nil])){
        _catalog=catalog;_center=center;__weak typeof(self) weakSelf=self;
        _catalog.didOpenRoute=^(NSString *route){if([route isEqual:@"tasks"])[weakSelf showDownloadCenter];else if(weakSelf.didOpenRoute)weakSelf.didOpenRoute(route);};
        _catalog.didOpenRecord=^(DriftCatalogRecord *record){if(![weakSelf showAssetRecord:record]&&weakSelf.didOpenRecord)weakSelf.didOpenRecord(record);};
        _center.didRequestBack=^{if(!weakSelf.canLeaveCenter||weakSelf.canLeaveCenter()){weakSelf.showingCenter=NO;[weakSelf displayCurrent];}};
    }return self;
}
- (void)viewDidLoad{[super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;[self displayCurrent];}
- (void)showDownloadCenter{self.showingCenter=YES;if(self.isViewLoaded)[self displayCurrent];}
- (BOOL)showTransferIdentifier:(NSString *)identifier{[self showDownloadCenter];[self loadViewIfNeeded];return [self.center showTransferIdentifier:identifier];}
- (void)showCatalog{self.showingCenter=NO;self.assetDetail=nil;if(self.isViewLoaded)[self displayCurrent];}
- (void)showCategory:(NSString *)category preferredProfile:(NSString *)identifier{self.preferredProfile=identifier;[self showCatalog];[self.catalog loadViewIfNeeded];[self.catalog selectCategory:category];}
- (BOOL)showAssetRecord:(DriftCatalogRecord *)record{
    if(record.source==DriftCatalogMinecraft||!self.makeAssetDetail)return NO;
    DriftAssetDetailViewController *detail=self.makeAssetDetail(record);if(!detail)return NO;detail.preferredProfileIdentifier=self.preferredProfile;
    __weak typeof(self) weakSelf=self;detail.didRequestBack=^{[weakSelf showCatalog];};
    detail.didOpenTransfers=^{[weakSelf showDownloadCenter];};
    detail.didRequestNewInstance=^(DriftCatalogRecord *r,DriftAssetRelease *release){if(weakSelf.didRequestNewInstance)weakSelf.didRequestNewInstance(r,release);};
    self.assetDetail=detail;self.showingCenter=NO;if(self.isViewLoaded)[self displayCurrent];return YES;
}
- (void)setDriftContentWidth:(CGFloat)width{
    _width=width;[self.catalog setDriftContentWidth:width];[self.center setDriftContentWidth:width];
}
- (void)displayCurrent{
    UIViewController *next=self.showingCenter?self.center:((UIViewController *)self.assetDetail?:self.catalog);if(self.visible==next)return;
    UIViewController *old=self.visible;BOOL onscreen=self.view.window!=nil;
    if(onscreen)[old beginAppearanceTransition:NO animated:NO];
    [old willMoveToParentViewController:nil];[old.view removeFromSuperview];if(onscreen)[old endAppearanceTransition];[old removeFromParentViewController];
    [self addChildViewController:next];if(onscreen)[next beginAppearanceTransition:YES animated:NO];
    UIView *content=next.view;content.frame=self.view.bounds;content.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;[self.view addSubview:content];
    [next didMoveToParentViewController:self];self.visible=next;
    [self setDriftContentWidth:self.width>0?self.width:self.view.bounds.size.width];[content layoutIfNeeded];
    if(onscreen)[next endAppearanceTransition];
}
@end
