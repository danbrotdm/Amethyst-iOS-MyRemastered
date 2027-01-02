#import "DriftAssetDetailViewController.h"
#import "DriftAppearance.h"
@implementation DriftAssetRelease
- (instancetype)init{if((self=[super init])){_identifier=@"";_projectIdentifier=@"";_name=@"";_versionNumber=@"";_releaseType=@"";_raw=@{};_primaryFile=@{};_gameVersions=@[];_loaders=@[];}return self;}
- (BOOL)matchesRecord:(DriftCatalogRecord *)record{return self.source==record.source&&self.identifier.length&&[self.projectIdentifier isEqual:record.identifier];}
- (NSString *)downloadURL{
    NSString *raw=[self.primaryFile[@"url"] isKindOfClass:NSString.class]?self.primaryFile[@"url"]:nil;
    NSURL *url=raw.length?[NSURL URLWithString:raw]:nil;
    return url.host.length&&([url.scheme.lowercaseString isEqual:@"https"]||[url.scheme.lowercaseString isEqual:@"http"])?raw:nil;
}
- (NSString *)fileSHA1{
    id hashes=self.primaryFile[@"hashes"];id value=[hashes isKindOfClass:NSDictionary.class]?hashes[@"sha1"]:nil;
    return [value isKindOfClass:NSString.class]&&[value length]>0?value:nil;
}
- (BOOL)compatibleWithProfile:(DriftInstanceSummary *)profile category:(NSString *)category{
    if(!profile.identifier.length||!profile.version.length||!profile.displayVersion.length)return NO;
    if(self.gameVersions.count&&![self.gameVersions containsObject:profile.displayVersion])return NO;
    if([category isEqual:@"mod"]&&self.loaders.count){
        NSString *loader=profile.loader.lowercaseString;if(!loader.length)return NO;
        for(NSString *supported in self.loaders)if([supported.lowercaseString isEqual:loader])return YES;
        return NO;
    }return YES;
}
@end
@implementation DriftAssetReview
@end
typedef NS_ENUM(NSInteger,DriftAssetPage){DriftAssetOverview,DriftAssetVersions,DriftAssetTargets,DriftAssetReviewPage,DriftAssetDependencyPage};
static UILabel *DriftAssetText(NSString *text,CGFloat size,UIFontWeight weight,UIColor *color){
    UILabel *l=[UILabel new];l.text=text;l.font=[UIFont systemFontOfSize:size weight:weight];l.textColor=color;l.numberOfLines=0;return l;
}
static UIButton *DriftAssetButton(NSString *title,NSString *identifier,BOOL primary,BOOL dark){
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.accessibilityIdentifier=identifier;
    [b setTitle:title forState:UIControlStateNormal];[b setTitleColor:DriftColor(primary?DriftPrimaryInk:DriftAccent,dark,NO) forState:UIControlStateNormal];
    b.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.75;b.contentEdgeInsets=UIEdgeInsetsMake(10,12,10,12);b.layer.cornerRadius=16;b.layer.cornerCurve=kCACornerCurveContinuous;
    if(primary)b.backgroundColor=DriftColor(DriftAccent,dark,NO);[b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;return b;
}
static UIStackView *DriftAssetStack(NSArray *views,UILayoutConstraintAxis axis,CGFloat spacing){
    UIStackView *s=[[UIStackView alloc]initWithArrangedSubviews:views];s.axis=axis;s.spacing=spacing;s.alignment=axis==UILayoutConstraintAxisVertical?UIStackViewAlignmentFill:UIStackViewAlignmentCenter;return s;
}
@interface DriftAssetDetailViewController ()
@property(nonatomic) BOOL reviewWide;
@property(nonatomic,strong) DriftCatalogRecord *record;
@property(nonatomic,strong) DriftAssetRelease *selectedRelease;
@property(nonatomic,strong) DriftAssetReview *review;
@property(nonatomic,copy) NSArray<DriftAssetRelease *> *releases;
@property(nonatomic,strong) DriftProfileLibrary *targets;
@property(nonatomic,strong) DriftInstanceSummary *target;
@property(nonatomic) DriftAssetPage page;
@property(nonatomic) BOOL dark,loading,installing;
@property(nonatomic) NSUInteger generation;
@property(nonatomic,copy,nullable) NSString *errorMessage,*successMessage;
@property(nonatomic,strong) UILabel *titleLabel;
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic,strong) UIStackView *body;
@end
@implementation DriftAssetDetailViewController
- (instancetype)initWithRecord:(DriftCatalogRecord *)record dark:(BOOL)dark{
    if((self=[super initWithNibName:nil bundle:nil])){_record=record;_dark=dark;_releases=@[];}return self;
}
- (void)viewDidLoad{
    [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;
    self.titleLabel=DriftAssetText(@"",25,UIFontWeightBold,DriftColor(DriftText,self.dark,NO));
    UIButton *back=DriftAssetButton(NSLocalizedString(@"Back",nil),@"drift.asset.back",NO,self.dark);[back addTarget:self action:@selector(back) forControlEvents:UIControlEventTouchUpInside];DriftApplyActionGlyph(back,@"back",17,YES);[back.widthAnchor constraintEqualToConstant:44].active=YES;[back setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *header=DriftAssetStack(@[back,self.titleLabel],UILayoutConstraintAxisHorizontal,10);
    self.scroll=[DriftHintScrollView new];self.scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    self.body=DriftAssetStack(@[],UILayoutConstraintAxisVertical,10);self.body.translatesAutoresizingMaskIntoConstraints=NO;[self.scroll addSubview:self.body];
    UIStackView *root=DriftAssetStack(@[header,self.scroll],UILayoutConstraintAxisVertical,12);root.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:root];
    [NSLayoutConstraint activateConstraints:@[[root.topAnchor constraintEqualToAnchor:self.view.topAnchor],[root.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[root.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[root.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[self.body.topAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.topAnchor],[self.body.bottomAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.bottomAnchor constant:-12],[self.body.leadingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.leadingAnchor],[self.body.trailingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.trailingAnchor],[self.body.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor]]];[self render];
}
- (void)viewDidLayoutSubviews{[super viewDidLayoutSubviews];BOOL wide=self.view.bounds.size.width>=600;if(wide!=self.reviewWide){self.reviewWide=wide;if(self.page==DriftAssetReviewPage)[self render];}}
- (void)addText:(NSString *)text role:(DriftColorRole)role{[self.body addArrangedSubview:DriftAssetText(text,14,UIFontWeightRegular,DriftColor(role,self.dark,NO))];}
- (void)addRow:(NSString *)title text:(NSString *)text identifier:(nullable NSString *)identifier handler:(nullable void (^)(void))handler{
    UILabel *headline=DriftAssetText(title,15,UIFontWeightSemibold,DriftColor(DriftText,self.dark,NO)),*detail=DriftAssetText(text,12,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO));
    UIStackView *labels=DriftAssetStack(@[headline,detail],UILayoutConstraintAxisVertical,4);labels.translatesAutoresizingMaskIntoConstraints=NO;labels.userInteractionEnabled=NO;
    UIControl *row=[UIControl new];row.backgroundColor=DriftColor(DriftSurface,self.dark,NO);row.layer.cornerRadius=20;row.layer.borderWidth=1;row.layer.borderColor=DriftColor(DriftBorder,self.dark,NO).CGColor;
    [row addSubview:labels];[NSLayoutConstraint activateConstraints:@[[labels.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:12],[labels.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-12],[labels.topAnchor constraintEqualToAnchor:row.topAnchor constant:10],[labels.bottomAnchor constraintEqualToAnchor:row.bottomAnchor constant:-10],[row.heightAnchor constraintGreaterThanOrEqualToConstant:58]]];
    row.isAccessibilityElement=YES;row.accessibilityTraits=handler?UIAccessibilityTraitButton:UIAccessibilityTraitStaticText;row.accessibilityLabel=[NSString stringWithFormat:@"%@, %@",title,text];row.accessibilityIdentifier=identifier;
    if(handler)[row addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){handler();}] forControlEvents:UIControlEventTouchUpInside];
    [self.body addArrangedSubview:row];
}
- (void)addAction:(NSString *)title identifier:(NSString *)identifier primary:(BOOL)primary handler:(nullable void (^)(void))handler{
    UIButton *b=DriftAssetButton(title,identifier,primary,self.dark);if(handler)[b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){handler();}] forControlEvents:UIControlEventTouchUpInside];else b.enabled=NO;[self.body addArrangedSubview:b];
}
- (void)render{
    if(!self.isViewLoaded)return;for(UIView *v in self.body.arrangedSubviews.copy){[self.body removeArrangedSubview:v];[v removeFromSuperview];}
    __weak typeof(self) weakSelf=self;
    NSString *source=self.record.source==DriftCatalogCurseForge?@"CurseForge":@"Modrinth";
    self.titleLabel.text=self.page==DriftAssetOverview?NSLocalizedString(@"Catalog item",nil):self.page==DriftAssetVersions?NSLocalizedString(@"Choose file",nil):self.page==DriftAssetTargets?NSLocalizedString(@"Install into",nil):self.page==DriftAssetDependencyPage?NSLocalizedString(@"Dependencies",nil):NSLocalizedString(@"Review installation",nil);
    [self addRow:self.record.title text:source identifier:nil handler:nil];
    if(self.errorMessage.length)[self addText:self.errorMessage role:DriftDanger];
    if(self.successMessage.length)[self addText:self.successMessage role:DriftSuccess];
    if(self.loading)[self addText:NSLocalizedString(@"Loading…",nil) role:DriftMuted];
    if(self.page==DriftAssetOverview){
        [self addText:self.record.subtitle.length?self.record.subtitle:NSLocalizedString(@"No description provided",nil) role:DriftText];
        [self addAction:NSLocalizedString(@"Choose version",nil) identifier:@"drift.asset.versions" primary:YES handler:^{[weakSelf loadReleases];}];
    }else if(self.page==DriftAssetVersions){
        if(!self.loading&&!self.releases.count)[self addAction:NSLocalizedString(@"Retry",nil) identifier:@"drift.asset.retry" primary:NO handler:^{[weakSelf loadReleases];}];
        for(DriftAssetRelease *r in self.releases){
            NSString *metadata=[@[r.versionNumber,r.releaseType,[r.gameVersions componentsJoinedByString:@", "]] componentsJoinedByString:@" · "];
            void (^choose)(void)=nil;if(r.downloadURL)choose=^{[weakSelf chooseRelease:r];};
            [self addRow:r.name text:metadata identifier:[@"drift.asset.release." stringByAppendingString:r.identifier] handler:choose];
        }
    }else if(self.page==DriftAssetTargets){
        [self addRow:NSLocalizedString(@"Selected file",nil) text:self.selectedRelease.name identifier:nil handler:nil];
        NSArray *ordered=[self.targets.profiles sortedArrayUsingComparator:^NSComparisonResult(DriftInstanceSummary *a,DriftInstanceSummary *b){BOOL ap=[a.identifier isEqual:self.preferredProfileIdentifier],bp=[b.identifier isEqual:self.preferredProfileIdentifier];return ap==bp?NSOrderedSame:ap?NSOrderedAscending:NSOrderedDescending;}];
        for(DriftInstanceSummary *p in ordered){
            if(self.requiredProfileIdentifier.length&&![p.identifier isEqual:self.requiredProfileIdentifier])continue;
            BOOL compatible=[self.selectedRelease compatibleWithProfile:p category:self.record.category];
            NSString *text=[NSString stringWithFormat:@"%@ · %@%@",p.displayVersion,p.loader,compatible?@"":NSLocalizedString(@" · Incompatible",nil)];
            void (^choose)(void)=nil;if(compatible)choose=^{[weakSelf chooseTarget:p];};
            [self addRow:p.name text:text identifier:[@"drift.asset.target." stringByAppendingString:p.identifier] handler:choose];
        }
        if(!self.targets.profiles.count)[self addText:NSLocalizedString(@"No instances are available",nil) role:DriftMuted];
    }else if(self.page==DriftAssetDependencyPage){
        [self addText:NSLocalizedString(@"Required",nil) role:DriftText];for(NSString *name in self.review.required)[self addRow:name text:NSLocalizedString(@"Included",nil) identifier:nil handler:nil];if(!self.review.required.count)[self addText:NSLocalizedString(@"No additional required files",nil) role:DriftMuted];
        [self addText:NSLocalizedString(@"Optional",nil) role:DriftText];for(NSString *name in self.review.optional)[self addRow:name text:NSLocalizedString(@"Not installed automatically",nil) identifier:nil handler:nil];
    }else{
        NSUInteger reviewStart=self.body.arrangedSubviews.count;
        void (^changeTarget)(void)=nil;if(!self.installing)changeTarget=^{++weakSelf.generation;weakSelf.loading=NO;weakSelf.review=nil;weakSelf.page=DriftAssetTargets;[weakSelf render];};
        [self addRow:NSLocalizedString(@"Install into",nil) text:self.target.name?:@"" identifier:@"drift.asset.change-target" handler:changeTarget];
        [self addRow:NSLocalizedString(@"Minecraft version",nil) text:self.target.displayVersion?:@"" identifier:nil handler:nil];
        [self addRow:NSLocalizedString(@"Loader",nil) text:self.target.loader.length?self.target.loader:NSLocalizedString(@"Not specified",nil) identifier:nil handler:nil];
        NSString *filename=[self.selectedRelease.primaryFile[@"filename"] isKindOfClass:NSString.class]?self.selectedRelease.primaryFile[@"filename"]:self.selectedRelease.name;
        [self addRow:NSLocalizedString(@"Selected file",nil) text:filename identifier:nil handler:nil];
        if(self.review){
            [self addRow:NSLocalizedString(@"Dependencies",nil) text:[NSString stringWithFormat:NSLocalizedString(@"%lu required · %lu optional",nil),(unsigned long)self.review.required.count,(unsigned long)self.review.optional.count] identifier:@"drift.asset.dependencies" handler:^{weakSelf.page=DriftAssetDependencyPage;[weakSelf render];}];
            if(self.reviewWide)DriftPairTrailingRows(self.body,reviewStart);
            void (^install)(void)=nil;if(!self.installing&&!self.successMessage.length)install=^{[weakSelf install];};
            [self addAction:self.installing?NSLocalizedString(@"Installing…",nil):self.successMessage.length?NSLocalizedString(@"Completed",nil):NSLocalizedString(@"Install",nil) identifier:@"drift.asset.install" primary:YES handler:install];
        }else{if(self.reviewWide)DriftPairTrailingRows(self.body,reviewStart);if(!self.loading)[self addAction:NSLocalizedString(@"Retry review",nil) identifier:@"drift.asset.review-retry" primary:NO handler:^{[weakSelf chooseTarget:weakSelf.target];}];}
        if(self.installing||self.successMessage.length)[self addAction:NSLocalizedString(@"Download center",nil) identifier:@"drift.asset.transfers" primary:NO handler:^{if(weakSelf.didOpenTransfers)weakSelf.didOpenTransfers();}];
    }
}
- (void)loadReleases{
    self.page=DriftAssetVersions;self.errorMessage=nil;self.loading=YES;self.releases=@[];NSUInteger serial=++self.generation;self.scroll.contentOffset=CGPointZero;[self render];__weak typeof(self) weakSelf=self;
    if(!self.fetchReleases){self.loading=NO;self.errorMessage=NSLocalizedString(@"Version service unavailable",nil);[self render];return;}
    self.fetchReleases(self.record,^(NSArray<DriftAssetRelease *> *releases,NSError *error){
        void (^apply)(void)=^{__strong typeof(weakSelf) s=weakSelf;if(!s||s.generation!=serial)return;s.loading=NO;s.errorMessage=error.localizedDescription;NSMutableArray *matches=[NSMutableArray array];for(DriftAssetRelease *r in releases)if([r matchesRecord:s.record])[matches addObject:r];s.releases=matches;[s render];};if(NSThread.isMainThread)apply();else dispatch_async(dispatch_get_main_queue(),apply);
    });
}
- (void)chooseRelease:(DriftAssetRelease *)release{
    if(![release matchesRecord:self.record]||!release.downloadURL)return;
    self.selectedRelease=release;self.errorMessage=nil;self.successMessage=nil;
    if([self.record.category isEqual:@"modpack"]){if(self.didRequestNewInstance)self.didRequestNewInstance(self.record,release);return;}
    self.targets=self.profileLibrary?self.profileLibrary():nil;self.page=DriftAssetTargets;self.scroll.contentOffset=CGPointZero;[self render];
}
- (void)chooseTarget:(DriftInstanceSummary *)target{
    if((self.requiredProfileIdentifier.length&&![target.identifier isEqual:self.requiredProfileIdentifier])||![self.selectedRelease compatibleWithProfile:target category:self.record.category])return;
    self.target=target;self.review=nil;self.errorMessage=nil;self.successMessage=nil;self.page=DriftAssetReviewPage;self.loading=YES;NSUInteger serial=++self.generation;self.scroll.contentOffset=CGPointZero;[self render];__weak typeof(self) weakSelf=self;
    if(!self.prepareReview){self.loading=NO;self.errorMessage=NSLocalizedString(@"Installation service unavailable",nil);[self render];return;}
    self.prepareReview(self.record,self.selectedRelease,target,^(DriftAssetReview *review,NSError *error){
        void (^apply)(void)=^{__strong typeof(weakSelf) s=weakSelf;if(!s||s.generation!=serial)return;s.loading=NO;s.review=review;s.errorMessage=error.localizedDescription;[s render];};if(NSThread.isMainThread)apply();else dispatch_async(dispatch_get_main_queue(),apply);
    });
}
- (void)install{
    if(self.installing||!self.review||!self.installReview)return;self.installing=YES;self.errorMessage=nil;[self render];__weak typeof(self) weakSelf=self;
    self.installReview(self.review,^(NSError *error){void (^apply)(void)=^{__strong typeof(weakSelf) s=weakSelf;if(!s)return;s.installing=NO;s.errorMessage=error.localizedDescription;s.successMessage=error?nil:NSLocalizedString(@"Installation complete",nil);[s render];};if(NSThread.isMainThread)apply();else dispatch_async(dispatch_get_main_queue(),apply);});
}
- (void)back{
    if(self.installing){if(self.didOpenTransfers)self.didOpenTransfers();return;}
    ++self.generation;self.loading=NO;self.errorMessage=nil;
    if(self.page==DriftAssetOverview){if(self.didRequestBack)self.didRequestBack();return;}
    self.page=self.page==DriftAssetVersions?DriftAssetOverview:self.page==DriftAssetTargets?DriftAssetVersions:self.page==DriftAssetDependencyPage?DriftAssetReviewPage:DriftAssetTargets;self.scroll.contentOffset=CGPointZero;[self render];
}
@end
