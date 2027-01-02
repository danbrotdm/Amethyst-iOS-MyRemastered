#import "DriftCreateInstanceViewController.h"
#import "DriftAppearance.h"
static UILabel *DriftCreateLabel(NSString *text,CGFloat size,UIFontWeight weight,UIColor *color){
    UILabel *l=[UILabel new];l.text=text;l.font=[UIFont systemFontOfSize:size weight:weight];l.textColor=color;l.numberOfLines=0;return l;
}
static UIStackView *DriftCreateStack(NSArray *views,UILayoutConstraintAxis axis,CGFloat spacing){
    UIStackView *s=[[UIStackView alloc]initWithArrangedSubviews:views];s.axis=axis;s.spacing=spacing;s.alignment=axis==UILayoutConstraintAxisVertical?UIStackViewAlignmentFill:UIStackViewAlignmentCenter;return s;
}
static UIButton *DriftCreateButton(NSString *title,NSString *identifier,BOOL primary,BOOL dark,void (^handler)(void)){
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.accessibilityIdentifier=identifier;[b setTitle:title forState:UIControlStateNormal];[b setTitleColor:DriftColor(primary?DriftPrimaryInk:DriftAccent,dark,NO) forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.75;b.contentEdgeInsets=UIEdgeInsetsMake(10,12,10,12);b.layer.cornerRadius=17;b.layer.cornerCurve=kCACornerCurveContinuous;if(primary)b.backgroundColor=DriftColor(DriftAccent,dark,NO);
    [b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;
    if(handler)[b addAction:[UIAction actionWithHandler:^(__kindof UIAction *action){handler();}] forControlEvents:UIControlEventTouchUpInside];else b.enabled=NO;return b;
}
static UIView *DriftCreateRow(NSString *title,NSString *text,NSString *identifier,BOOL dark,void (^handler)(void)){
    UIColor *ink=DriftColor(DriftText,dark,NO),*muted=DriftColor(DriftMuted,dark,NO);UILabel *name=DriftCreateLabel(title,15,UIFontWeightSemibold,ink),*detail=DriftCreateLabel(text,12,UIFontWeightRegular,muted);
    UIStackView *labels=DriftCreateStack(@[name,detail],UILayoutConstraintAxisVertical,4);labels.translatesAutoresizingMaskIntoConstraints=NO;labels.userInteractionEnabled=NO;
    UIControl *row=[UIControl new];row.accessibilityIdentifier=identifier;row.isAccessibilityElement=YES;row.accessibilityTraits=handler?UIAccessibilityTraitButton:UIAccessibilityTraitStaticText;row.accessibilityLabel=[NSString stringWithFormat:@"%@, %@",title,text];row.backgroundColor=DriftColor(DriftSurface,dark,NO);row.layer.cornerRadius=20;row.layer.borderWidth=1;row.layer.borderColor=DriftColor(DriftBorder,dark,NO).CGColor;
    [row addSubview:labels];[NSLayoutConstraint activateConstraints:@[[labels.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:12],[labels.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-12],[labels.topAnchor constraintEqualToAnchor:row.topAnchor constant:10],[labels.bottomAnchor constraintEqualToAnchor:row.bottomAnchor constant:-10],[row.heightAnchor constraintGreaterThanOrEqualToConstant:58]]];
    if(handler)[row addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){handler();}] forControlEvents:UIControlEventTouchUpInside];return row;
}
static void DriftCreateClear(UIStackView *body){for(UIView *v in body.arrangedSubviews.copy){[body removeArrangedSubview:v];[v removeFromSuperview];}}
static UIStackView *DriftCreateLayout(UIView *view,UILabel *heading,UIButton *back,UIScrollView **scrollOut){
    DriftApplyActionGlyph(back,@"back",17,YES);[back.widthAnchor constraintEqualToConstant:44].active=YES;[back setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];UIStackView *header=DriftCreateStack(@[back,heading],UILayoutConstraintAxisHorizontal,10);
    UIScrollView *scroll=[DriftHintScrollView new];scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;scroll.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;if(scrollOut)*scrollOut=scroll;
    UIStackView *body=DriftCreateStack(@[],UILayoutConstraintAxisVertical,10);body.translatesAutoresizingMaskIntoConstraints=NO;[scroll addSubview:body];
    UIStackView *root=DriftCreateStack(@[header,scroll],UILayoutConstraintAxisVertical,12);root.translatesAutoresizingMaskIntoConstraints=NO;[view addSubview:root];
    [NSLayoutConstraint activateConstraints:@[[root.topAnchor constraintEqualToAnchor:view.topAnchor],[root.bottomAnchor constraintEqualToAnchor:view.bottomAnchor],[root.leadingAnchor constraintEqualToAnchor:view.leadingAnchor],[root.trailingAnchor constraintEqualToAnchor:view.trailingAnchor],[body.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],[body.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-12],[body.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor],[body.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor],[body.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor]]];return body;
}
typedef NS_ENUM(NSInteger,DriftCreatePage){DriftCreateForm,DriftCreateVersions,DriftCreateReview};
@interface DriftCreateInstanceViewController ()
@property(nonatomic) BOOL reviewWide;
@property(nonatomic) BOOL dark,loading,creating,completed;
@property(nonatomic) NSUInteger generation;
@property(nonatomic) DriftCreatePage page;
@property(nonatomic,strong,nullable) DriftCatalogRecord *version;
@property(nonatomic,strong,nullable) DriftLoaderChoice *loaderChoice;
@property(nonatomic,copy) NSArray<DriftCatalogRecord *> *versions;
@property(nonatomic,strong) UILabel *heading;
@property(nonatomic,strong) UIStackView *body,*versionRows;
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic,strong) UITextField *name;
@property(nonatomic,strong) UISearchTextField *search;
@property(nonatomic,copy,nullable) NSString *error;
@property(nonatomic,strong) NSMutableDictionary<NSString*,NSString*> *chosenControls;
@end
@implementation DriftCreateInstanceViewController
- (instancetype)initWithDark:(BOOL)dark version:(nullable DriftCatalogRecord *)version{if((self=[super initWithNibName:nil bundle:nil])){_dark=dark;_version=version;_versions=@[];_chosenControls=[NSMutableDictionary dictionary];_controlOptions=@{};}return self;}
- (void)viewDidLoad{
    [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;
    self.heading=DriftCreateLabel(@"",25,UIFontWeightBold,DriftColor(DriftText,self.dark,NO));__weak typeof(self) weakSelf=self;
    UIButton *back=DriftCreateButton(NSLocalizedString(@"Back",nil),@"drift.create.back",NO,self.dark,^{[weakSelf back];});
    UIScrollView *scroll=nil;self.body=DriftCreateLayout(self.view,self.heading,back,&scroll);self.scroll=scroll;
    self.name=[UITextField new];self.name.accessibilityIdentifier=@"drift.create.name";self.name.placeholder=NSLocalizedString(@"Instance name",nil);self.name.text=self.version.title;self.name.borderStyle=UITextBorderStyleRoundedRect;self.name.textColor=DriftColor(DriftText,self.dark,NO);self.name.backgroundColor=DriftColor(DriftRaisedSurface,self.dark,NO);[self.name.heightAnchor constraintGreaterThanOrEqualToConstant:48].active=YES;
    self.search=[UISearchTextField new];self.search.placeholder=NSLocalizedString(@"Search versions",nil);self.search.accessibilityIdentifier=@"drift.create.search";[self.search.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[self.search addTarget:self action:@selector(renderVersions) forControlEvents:UIControlEventEditingChanged];
    [self render];
}
- (void)viewDidLayoutSubviews{[super viewDidLayoutSubviews];BOOL wide=self.view.bounds.size.width>=600;if(wide!=self.reviewWide){self.reviewWide=wide;if(self.page==DriftCreateReview)[self render];}}
- (void)applyLoaderChoice:(DriftLoaderChoice *)choice{if(![choice.minecraft isEqual:self.version.identifier]||!choice.installedVersionIdentifier)return;self.loaderChoice=choice;if(self.isViewLoaded)[self render];}
- (NSString *)loaderLabel{return self.loaderChoice&&![self.loaderChoice.kind isEqual:@"vanilla"]?[NSString stringWithFormat:@"%@ %@",self.loaderChoice.kind.capitalizedString,self.loaderChoice.label]:@"Vanilla";}
- (NSDictionary*)selectedControls{return self.chosenControls.copy;}
- (NSString*)controlLabel:(NSString*)key{return self.chosenControls[key].stringByDeletingPathExtension?:@"Global default";}
- (void)chooseControl:(NSString*)key{
    UIAlertController*a=[UIAlertController alertControllerWithTitle:[key isEqual:@"defaultTouchCtrl"]?@"Touch layout":@"Controller layout" message:@"Choose a saved layout or follow the global default." preferredStyle:UIAlertControllerStyleActionSheet];__weak typeof(self)w=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Global default" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[w.chosenControls removeObjectForKey:key];[w render];}]];
    for(NSString*f in self.controlOptions[key])[a addAction:[UIAlertAction actionWithTitle:f.stringByDeletingPathExtension style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){w.chosenControls[key]=f;[w render];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];a.popoverPresentationController.sourceView=self.view;a.popoverPresentationController.sourceRect=CGRectMake(CGRectGetMidX(self.view.bounds),CGRectGetMidY(self.view.bounds),1,1);[self presentViewController:a animated:YES completion:nil];
}
- (void)render{
    DriftCreateClear(self.body);[self.name removeFromSuperview];[self.search removeFromSuperview];__weak typeof(self) weakSelf=self;
    self.heading.text=self.page==DriftCreateForm?NSLocalizedString(@"New instance",nil):self.page==DriftCreateVersions?NSLocalizedString(@"Choose Minecraft version",nil):NSLocalizedString(@"Review new instance",nil);
    if(self.error.length)[self.body addArrangedSubview:DriftCreateLabel(self.error,14,UIFontWeightRegular,DriftColor(DriftDanger,self.dark,NO))];
    if(self.page==DriftCreateForm){
        [self.body addArrangedSubview:DriftCreateLabel(NSLocalizedString(@"Choose a version and loader before creating an isolated profile.",nil),14,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO))];
        [self.body addArrangedSubview:self.name];
        [self.body addArrangedSubview:DriftCreateRow(NSLocalizedString(@"Minecraft version",nil),self.version.title?:NSLocalizedString(@"Choose version",nil),@"drift.create.version",self.dark,^{[weakSelf loadVersions];})];
        void (^loader)(void)=nil;if(self.didRequestLoader)loader=^{weakSelf.didRequestLoader(weakSelf.version);};
        [self.body addArrangedSubview:DriftCreateRow(NSLocalizedString(@"Mod loader",nil),[self loaderLabel],@"drift.create.loader",self.dark,loader)];
        [self.body addArrangedSubview:DriftCreateRow(NSLocalizedString(@"Game directory",nil),NSLocalizedString(@"New isolated directory",nil),nil,self.dark,nil)];
        if(self.controlOptions.count){[self.body addArrangedSubview:DriftCreateRow(@"Touch layout",[self controlLabel:@"defaultTouchCtrl"],@"drift.create.touch",self.dark,self.page==DriftCreateForm?^{[weakSelf chooseControl:@"defaultTouchCtrl"];}:(void(^)(void))nil)];[self.body addArrangedSubview:DriftCreateRow(@"Controller layout",[self controlLabel:@"defaultGamepadCtrl"],@"drift.create.gamepad",self.dark,self.page==DriftCreateForm?^{[weakSelf chooseControl:@"defaultGamepadCtrl"];}:(void(^)(void))nil)];}
        [self.body addArrangedSubview:DriftCreateButton(NSLocalizedString(@"Review new instance",nil),@"drift.create.review",YES,self.dark,^{[weakSelf review];})];
        void (^startImport)(void)=nil;if(self.didRequestImport)startImport=^{weakSelf.didRequestImport();};
        [self.body addArrangedSubview:DriftCreateButton(NSLocalizedString(@"Import existing modpack",nil),@"drift.create.import",NO,self.dark,startImport)];
    }else if(self.page==DriftCreateVersions){
        [self.body addArrangedSubview:self.search];self.versionRows=DriftCreateStack(@[],UILayoutConstraintAxisVertical,8);[self.body addArrangedSubview:self.versionRows];[self renderVersions];
    }else{
        NSUInteger reviewStart=self.body.arrangedSubviews.count;
        [self.body addArrangedSubview:DriftCreateRow(NSLocalizedString(@"Instance name",nil),self.name.text?:@"",nil,self.dark,nil)];
        [self.body addArrangedSubview:DriftCreateRow(NSLocalizedString(@"Minecraft version",nil),self.version.identifier,nil,self.dark,nil)];
        [self.body addArrangedSubview:DriftCreateRow(NSLocalizedString(@"Mod loader",nil),[self loaderLabel],nil,self.dark,nil)];
        [self.body addArrangedSubview:DriftCreateRow(NSLocalizedString(@"Game directory",nil),NSLocalizedString(@"New isolated directory",nil),nil,self.dark,nil)];
        if(self.controlOptions.count){[self.body addArrangedSubview:DriftCreateRow(@"Touch layout",[self controlLabel:@"defaultTouchCtrl"],@"drift.create.touch",self.dark,self.page==DriftCreateForm?^{[weakSelf chooseControl:@"defaultTouchCtrl"];}:(void(^)(void))nil)];[self.body addArrangedSubview:DriftCreateRow(@"Controller layout",[self controlLabel:@"defaultGamepadCtrl"],@"drift.create.gamepad",self.dark,self.page==DriftCreateForm?^{[weakSelf chooseControl:@"defaultGamepadCtrl"];}:(void(^)(void))nil)];}
        if(self.reviewWide)DriftPairTrailingRows(self.body,reviewStart);
        void (^create)(void)=nil;if(!self.creating&&!self.completed)create=^{[weakSelf create];};
        [self.body addArrangedSubview:DriftCreateButton(self.completed?NSLocalizedString(@"Created",nil):self.creating?NSLocalizedString(@"Installing…",nil):NSLocalizedString(@"Create instance",nil),@"drift.create.confirm",YES,self.dark,create)];
        if(self.creating&&self.didOpenTransfers)[self.body addArrangedSubview:DriftCreateButton(NSLocalizedString(@"Download center",nil),@"drift.create.transfers",NO,self.dark,^{weakSelf.didOpenTransfers();})];
    }
}
- (void)renderVersions{
    DriftCreateClear(self.versionRows);__weak typeof(self) weakSelf=self;
    if(self.loading){[self.versionRows addArrangedSubview:DriftCreateLabel(NSLocalizedString(@"Loading…",nil),14,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO))];return;}
    NSString *query=self.search.text.lowercaseString?:@"";NSUInteger count=0;
    for(DriftCatalogRecord *version in self.versions){if(query.length&&![version.identifier.lowercaseString hasPrefix:query])continue;if(count++>=100)break;
        [self.versionRows addArrangedSubview:DriftCreateRow(version.title,version.subtitle,[@"drift.create.version." stringByAppendingString:version.identifier],self.dark,^{if(![weakSelf.version.identifier isEqual:version.identifier])weakSelf.loaderChoice=nil;weakSelf.version=version;if(!weakSelf.name.text.length)weakSelf.name.text=version.title;[weakSelf.search resignFirstResponder];weakSelf.page=DriftCreateForm;[weakSelf render];})];}
    if(!count)[self.versionRows addArrangedSubview:DriftCreateLabel(NSLocalizedString(@"No matching versions",nil),14,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO))];
    if(self.error.length)[self.versionRows addArrangedSubview:DriftCreateButton(NSLocalizedString(@"Retry",nil),@"drift.create.retry",NO,self.dark,^{[weakSelf loadVersions];})];
}
- (void)loadVersions{
    self.page=DriftCreateVersions;self.error=nil;self.loading=YES;NSUInteger serial=++self.generation;self.scroll.contentOffset=CGPointZero;[self render];__weak typeof(self) weakSelf=self;
    if(!self.fetchVersions){self.loading=NO;self.error=NSLocalizedString(@"Version service unavailable",nil);[self render];return;}
    self.fetchVersions(^(NSArray<DriftCatalogRecord *> *records,NSError *error){dispatch_block_t apply=^{__strong typeof(weakSelf) s=weakSelf;if(!s||s.generation!=serial)return;s.loading=NO;s.error=error.localizedDescription;s.versions=records?:@[];[s render];};if(NSThread.isMainThread)apply();else dispatch_async(dispatch_get_main_queue(),apply);});
}
- (void)review{
    NSString *name=[self.name.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if(!name.length||!self.version.identifier.length){self.error=NSLocalizedString(@"Choose a name and Minecraft version.",nil);[self render];return;}
    [self.name resignFirstResponder];self.error=nil;self.page=DriftCreateReview;[self render];
}
- (void)create{
    BOOL modded=self.loaderChoice&&![self.loaderChoice.kind isEqual:@"vanilla"];
    if(self.creating||(modded?!self.createWithLoader:!self.createVanilla))return;self.creating=YES;self.error=nil;[self render];__weak typeof(self) weakSelf=self;
    void (^reply)(NSString*,NSError*)=^(NSString *identifier,NSError *error){dispatch_block_t apply=^{__strong typeof(weakSelf) s=weakSelf;if(!s)return;s.creating=NO;s.completed=identifier.length>0;s.error=error.localizedDescription;if(identifier&&s.didCreateProfile)s.didCreateProfile(identifier);else [s render];};if(NSThread.isMainThread)apply();else dispatch_async(dispatch_get_main_queue(),apply);};
    if(modded)self.createWithLoader(self.name.text,self.version,self.loaderChoice,reply);else self.createVanilla(self.name.text,self.version,reply);
}
- (void)back{
    if(self.creating)return;
    ++self.generation;self.loading=NO;self.error=nil;if(self.page==DriftCreateForm){if(self.didRequestBack)self.didRequestBack();return;}self.page=DriftCreateForm;[self render];
}
@end

@interface DriftModpackReviewViewController ()
@property(nonatomic) BOOL reviewWide;
@property(nonatomic) BOOL dark,loading,importing,completed;
@property(nonatomic,strong) NSDictionary *info;
@property(nonatomic,copy,nullable) NSString *error;
@property(nonatomic,strong) UIStackView *body;
@end
@implementation DriftModpackReviewViewController
- (instancetype)initWithDark:(BOOL)dark{if((self=[super initWithNibName:nil bundle:nil]))_dark=dark;return self;}
- (void)viewDidLoad{
    [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;__weak typeof(self) weakSelf=self;
    UILabel *heading=DriftCreateLabel(NSLocalizedString(@"Review modpack",nil),25,UIFontWeightBold,DriftColor(DriftText,self.dark,NO));
    self.body=DriftCreateLayout(self.view,heading,DriftCreateButton(NSLocalizedString(@"Back",nil),@"drift.modpack.back",NO,self.dark,^{if(!weakSelf.loading&&!weakSelf.importing&&weakSelf.didRequestBack)weakSelf.didRequestBack();}),NULL);
    [self load];
}
- (void)viewDidLayoutSubviews{[super viewDidLayoutSubviews];BOOL wide=self.view.bounds.size.width>=600;if(wide!=self.reviewWide){self.reviewWide=wide;[self render];}}
- (void)load{
    self.loading=YES;self.error=nil;[self render];__weak typeof(self) weakSelf=self;
    if(!self.loadInfo){self.loading=NO;self.error=NSLocalizedString(@"Import service unavailable",nil);[self render];return;}
    self.loadInfo(^(NSDictionary *info,NSError *error){dispatch_block_t apply=^{weakSelf.loading=NO;weakSelf.error=error.localizedDescription;weakSelf.info=info;[weakSelf render];};if(NSThread.isMainThread)apply();else dispatch_async(dispatch_get_main_queue(),apply);});
}
- (void)render{
    DriftCreateClear(self.body);__weak typeof(self) weakSelf=self;
    if(self.error.length)[self.body addArrangedSubview:DriftCreateLabel(self.error,14,UIFontWeightRegular,DriftColor(DriftDanger,self.dark,NO))];
    if(self.loading){[self.body addArrangedSubview:DriftCreateLabel(NSLocalizedString(@"Reading modpack archive…",nil),14,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO))];return;}
    if(!self.info){[self.body addArrangedSubview:DriftCreateButton(NSLocalizedString(@"Retry",nil),@"drift.modpack.retry",NO,self.dark,^{[weakSelf load];})];return;}
    NSUInteger reviewStart=self.body.arrangedSubviews.count;
    for(NSArray *row in @[@[NSLocalizedString(@"Instance",nil),self.info[@"name"]?:@""],@[NSLocalizedString(@"Minecraft version",nil),self.info[@"minecraftVersion"]?:@""],@[NSLocalizedString(@"Loader",nil),self.info[@"loader"]?:@""],@[NSLocalizedString(@"Loader version",nil),self.info[@"loaderVersion"]?:@""],@[NSLocalizedString(@"Game directory",nil),NSLocalizedString(@"New isolated directory",nil)]])
        [self.body addArrangedSubview:DriftCreateRow(row[0],[row[1] isKindOfClass:NSString.class]?row[1]:[row[1] description],nil,self.dark,nil)];
    if(self.reviewWide)DriftPairTrailingRows(self.body,reviewStart);
    void (^install)(void)=nil;if(!self.importing&&!self.completed)install=^{[weakSelf startImport];};
    [self.body addArrangedSubview:DriftCreateButton(self.completed?NSLocalizedString(@"Imported",nil):self.importing?NSLocalizedString(@"Importing…",nil):NSLocalizedString(@"Import modpack",nil),@"drift.modpack.confirm",YES,self.dark,install)];
    if(self.importing&&self.didOpenTransfers)[self.body addArrangedSubview:DriftCreateButton(NSLocalizedString(@"Download center",nil),@"drift.modpack.transfers",NO,self.dark,^{weakSelf.didOpenTransfers();})];
}
- (void)startImport{
    if(self.importing||!self.importInfo||!self.info)return;self.importing=YES;self.error=nil;[self render];__weak typeof(self) weakSelf=self;
    self.importInfo(self.info,^(NSError *error){dispatch_block_t apply=^{weakSelf.importing=NO;weakSelf.error=error.localizedDescription;if(error){weakSelf.info=nil;[weakSelf render];}else{weakSelf.completed=YES;if(weakSelf.didImport)weakSelf.didImport();else [weakSelf render];}};if(NSThread.isMainThread)apply();else dispatch_async(dispatch_get_main_queue(),apply);});
}
@end
