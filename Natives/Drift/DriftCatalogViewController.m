#import "DriftCatalogViewController.h"
#import "DriftAppearance.h"
static NSString *DriftCatalogString(id v){return [v isKindOfClass:NSString.class]?v:@"";}
static NSString *DriftCatalogID(id v){return [v isKindOfClass:NSNumber.class]?[v stringValue]:DriftCatalogString(v);}
@implementation DriftCatalogRecord
+ (instancetype)project:(NSDictionary *)raw requestedSource:(DriftCatalogSource)source{
    if(![raw isKindOfClass:NSDictionary.class]||source==DriftCatalogMinecraft)return nil;
    NSString *identifier=DriftCatalogID(raw[@"id"]),*title=DriftCatalogString(raw[@"title"]);
    if(!identifier.length||!title.length)return nil;
    id api=raw[@"apiSource"];if(api&&(![api respondsToSelector:@selector(integerValue)]||[api integerValue]!=source))return nil;
    DriftCatalogRecord *record=[DriftCatalogRecord new];record.identifier=identifier;record.title=title;record.subtitle=DriftCatalogString(raw[@"description"]);record.category=DriftCatalogString(raw[@"projectType"]);record.source=source;record.raw=raw;
    return record;
}
+ (NSArray<DriftCatalogRecord *> *)versions:(NSArray *)manifest query:(NSString *)query filter:(NSInteger)filter{
    NSString *q=[query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].lowercaseString;
    NSMutableArray *records=[NSMutableArray array];
    for(id entry in manifest){
        if(![entry isKindOfClass:NSDictionary.class])continue;
        NSString *identifier=DriftCatalogString(entry[@"id"]),*type=DriftCatalogString(entry[@"type"]);
        if(!identifier.length||!type.length||(q.length&&![identifier.lowercaseString hasPrefix:q]))continue;
        BOOL old=[type isEqual:@"old_alpha"]||[type isEqual:@"old_beta"];
        if((filter==1&&![type isEqual:@"release"])||(filter==2&&![type isEqual:@"snapshot"])||(filter==3&&!old))continue;
        DriftCatalogRecord *r=[DriftCatalogRecord new];r.identifier=identifier;r.title=identifier;r.source=DriftCatalogMinecraft;r.category=@"versions";r.raw=entry;
        r.subtitle=[type isEqual:@"release"]?NSLocalizedString(@"Release",nil):[type isEqual:@"snapshot"]?NSLocalizedString(@"Snapshot",nil):old?NSLocalizedString(@"Old beta / alpha",nil):type;
        [records addObject:r];
    }return records;
}
@end
@implementation DriftCatalogRequest
@end

static NSArray<NSString *> *DriftCatalogKinds(void){return @[@"versions",@"mod",@"shader",@"resourcepack",@"datapack",@"modpack",@"world"];}
static NSArray<NSString *> *DriftCatalogNames(void){return @[NSLocalizedString(@"Versions",nil),NSLocalizedString(@"Mods",nil),NSLocalizedString(@"Shaders",nil),NSLocalizedString(@"Resource packs",nil),NSLocalizedString(@"Data packs",nil),NSLocalizedString(@"Modpacks",nil),NSLocalizedString(@"Worlds",nil)];}
static UIButton *DriftCatalogButton(NSString *title,BOOL dark){
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];[b setTitleColor:DriftColor(DriftText,dark,NO) forState:UIControlStateNormal];
    b.titleLabel.font=[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];b.contentEdgeInsets=UIEdgeInsetsMake(8,12,8,12);b.layer.cornerRadius=16;b.layer.cornerCurve=kCACornerCurveContinuous;
    [b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;return b;
}
static UILabel *DriftCatalogLabel(NSString *text,CGFloat size,UIFontWeight weight,UIColor *ink){
    UILabel *l=[UILabel new];l.text=text;l.font=[UIFont systemFontOfSize:size weight:weight];l.textColor=ink;l.numberOfLines=0;return l;
}
static UIStackView *DriftCatalogStack(NSArray *views,UILayoutConstraintAxis axis,CGFloat spacing){
    UIStackView *v=[[UIStackView alloc]initWithArrangedSubviews:views];v.axis=axis;v.spacing=spacing;v.alignment=axis==UILayoutConstraintAxisVertical?UIStackViewAlignmentFill:UIStackViewAlignmentCenter;return v;
}
@interface DriftCatalogCell : UITableViewCell
@property(nonatomic,strong) UIView *pill;
@property(nonatomic,strong) UIImageView *tile;
@property(nonatomic,strong) UILabel *nameLabel,*summary,*arrow;
@property(nonatomic,strong) UIStackView *textStack;
- (void)configure:(DriftCatalogRecord *)record dark:(BOOL)dark wide:(BOOL)wide;
@end
@implementation DriftCatalogCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier{
    if((self=[super initWithStyle:style reuseIdentifier:reuseIdentifier])){
        self.backgroundColor=UIColor.clearColor;self.selectionStyle=UITableViewCellSelectionStyleNone;
        _pill=[UIView new];_pill.translatesAutoresizingMaskIntoConstraints=NO;_pill.layer.cornerRadius=24;_pill.layer.cornerCurve=kCACornerCurveContinuous;_pill.layer.borderWidth=1;[self.contentView addSubview:_pill];
        _tile=[UIImageView new];_tile.contentMode=UIViewContentModeScaleAspectFit;_tile.layer.cornerRadius=11;_tile.clipsToBounds=YES;[_tile.widthAnchor constraintEqualToConstant:36].active=YES;[_tile.heightAnchor constraintEqualToConstant:36].active=YES;
        _nameLabel=DriftCatalogLabel(@"",15,UIFontWeightSemibold,UIColor.labelColor);_nameLabel.numberOfLines=2;
        _summary=DriftCatalogLabel(@"",12,UIFontWeightRegular,UIColor.secondaryLabelColor);_summary.numberOfLines=2;
        _arrow=DriftCatalogLabel(@"›",18,UIFontWeightRegular,UIColor.secondaryLabelColor);_arrow.accessibilityIdentifier=@"drift.catalog.chevron";_arrow.textAlignment=NSTextAlignmentRight;
        [_arrow.widthAnchor constraintEqualToConstant:18].active=YES;[_arrow setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        _textStack=DriftCatalogStack(@[_nameLabel,_summary],UILayoutConstraintAxisVertical,2);
        UIStackView *row=DriftCatalogStack(@[_tile,_textStack,_arrow],UILayoutConstraintAxisHorizontal,10);row.translatesAutoresizingMaskIntoConstraints=NO;[_pill addSubview:row];
        [NSLayoutConstraint activateConstraints:@[[_pill.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor],[_pill.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor],[_pill.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:4],[_pill.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-4],[row.leadingAnchor constraintEqualToAnchor:_pill.leadingAnchor constant:12],[row.trailingAnchor constraintEqualToAnchor:_pill.trailingAnchor constant:-12],[row.topAnchor constraintEqualToAnchor:_pill.topAnchor constant:8],[row.bottomAnchor constraintEqualToAnchor:_pill.bottomAnchor constant:-8],[_pill.heightAnchor constraintGreaterThanOrEqualToConstant:54]]];
        self.isAccessibilityElement=YES;self.accessibilityTraits=UIAccessibilityTraitButton;self.accessibilityIdentifier=@"drift.catalog.row";
    }return self;
}
- (void)configure:(DriftCatalogRecord *)record dark:(BOOL)dark wide:(BOOL)wide{
    self.pill.backgroundColor=DriftColor(DriftSurface,dark,NO);self.pill.layer.borderColor=DriftColor(DriftBorder,dark,NO).CGColor;
    self.tile.image=record.source==DriftCatalogMinecraft?DriftMinecraftArtwork(record.raw[@"type"]):DriftIcon(@"cube",YES);
    self.tile.tintColor=DriftColor(DriftText,dark,NO);self.tile.backgroundColor=DriftColor(DriftRaisedSurface,dark,NO);self.nameLabel.text=record.title;self.nameLabel.textColor=DriftColor(DriftText,dark,NO);self.summary.text=record.subtitle;self.summary.textColor=DriftColor(DriftMuted,dark,NO);self.arrow.textColor=DriftColor(DriftMuted,dark,NO);
    self.textStack.axis=wide?UILayoutConstraintAxisHorizontal:UILayoutConstraintAxisVertical;self.textStack.spacing=wide?12:2;self.textStack.alignment=wide?UIStackViewAlignmentCenter:UIStackViewAlignmentFill;self.textStack.distribution=wide?UIStackViewDistributionFillEqually:UIStackViewDistributionFill;
    self.accessibilityLabel=[NSString stringWithFormat:@"%@, %@",record.title,record.subtitle];
}
@end
@interface DriftCatalogViewController ()<UITableViewDataSource,UITableViewDelegate>
@property(nonatomic) BOOL dark,liquid,wide,hasMore,loading;
@property(nonatomic,copy) NSArray<DriftCatalogRecord *> *records;
@property(nonatomic,copy) NSString *category,*gameVersion,*loader,*sort;
@property(nonatomic) NSInteger versionFilter;
@property(nonatomic) DriftCatalogSource source;
@property(nonatomic) NSUInteger generation,offset;
@property(nonatomic,strong,nullable) NSError *error;
@property(nonatomic,strong) UITableView *table;
@property(nonatomic,strong) UISearchTextField *search;
@property(nonatomic,strong) UILabel *subtitle;
@property(nonatomic,strong) UIButton *filter,*advanced,*importButton;
@property(nonatomic,strong) UIStackView *categories,*root,*header,*searchRow,*heading;
@property(nonatomic,strong) UIView *categoryStrip,*centerGlass;
@property(nonatomic,strong) UISegmentedControl *options;
@property(nonatomic,strong) NSLayoutConstraint *wideSearchWidth;
@property(nonatomic,strong) UIView *emptyPanel;
@property(nonatomic,strong) UILabel *emptyText;
@property(nonatomic,strong) UIButton *retry;
@end
@implementation DriftCatalogViewController
- (instancetype)initWithDark:(BOOL)dark liquid:(BOOL)liquid{
    if((self=[super initWithNibName:nil bundle:nil])){_dark=dark;_liquid=liquid;_records=@[];_category=@"versions";_source=DriftCatalogMinecraft;_gameVersion=@"";_loader=@"";_sort=@"";}return self;
}
- (void)viewDidLoad{
    [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;
    UILabel *title=DriftCatalogLabel(NSLocalizedString(@"Downloads",nil),25,UIFontWeightBold,DriftColor(DriftText,self.dark,NO));
    self.subtitle=DriftCatalogLabel(NSLocalizedString(@"Find versions and community content.",nil),13,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO));self.subtitle.hidden=self.wide;
    UIStackView *heading=DriftCatalogStack(@[title,self.subtitle],UILayoutConstraintAxisVertical,4);self.heading=heading;
    UIVisualEffectView *glass=DriftGlass(self.liquid,self.dark,YES,20);self.centerGlass=glass;[glass.widthAnchor constraintEqualToConstant:44].active=YES;[glass.heightAnchor constraintEqualToConstant:44].active=YES;
    UIButton *center=DriftCatalogButton(@"",self.dark);[center setImage:DriftActionGlyph(@"download",19) forState:UIControlStateNormal];center.tintColor=DriftColor(DriftText,self.dark,NO);center.accessibilityLabel=NSLocalizedString(@"Download center",nil);center.accessibilityIdentifier=@"drift.catalog.center";
    center.translatesAutoresizingMaskIntoConstraints=NO;[glass.contentView addSubview:center];[NSLayoutConstraint activateConstraints:@[[center.leadingAnchor constraintEqualToAnchor:glass.contentView.leadingAnchor],[center.trailingAnchor constraintEqualToAnchor:glass.contentView.trailingAnchor],[center.topAnchor constraintEqualToAnchor:glass.contentView.topAnchor],[center.bottomAnchor constraintEqualToAnchor:glass.contentView.bottomAnchor]]];[center addTarget:self action:@selector(openCenter) forControlEvents:UIControlEventTouchUpInside];
    UIStackView *header=DriftCatalogStack(@[heading,glass],UILayoutConstraintAxisHorizontal,12);self.header=header;
    UIScrollView *strip=[DriftHintScrollView new];self.categoryStrip=strip;strip.showsHorizontalScrollIndicator=NO;strip.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;[strip.heightAnchor constraintEqualToConstant:44].active=YES;
    self.categories=DriftCatalogStack(@[],UILayoutConstraintAxisHorizontal,6);self.categories.translatesAutoresizingMaskIntoConstraints=NO;[strip addSubview:self.categories];[NSLayoutConstraint activateConstraints:@[[self.categories.leadingAnchor constraintEqualToAnchor:strip.contentLayoutGuide.leadingAnchor],[self.categories.trailingAnchor constraintEqualToAnchor:strip.contentLayoutGuide.trailingAnchor],[self.categories.topAnchor constraintEqualToAnchor:strip.contentLayoutGuide.topAnchor],[self.categories.bottomAnchor constraintEqualToAnchor:strip.contentLayoutGuide.bottomAnchor],[self.categories.heightAnchor constraintEqualToAnchor:strip.frameLayoutGuide.heightAnchor]]];
    for(NSUInteger i=0;i<DriftCatalogKinds().count;i++){UIButton *chip=DriftCatalogButton(DriftCatalogNames()[i],self.dark);chip.tag=i;[chip addTarget:self action:@selector(categoryTapped:) forControlEvents:UIControlEventTouchUpInside];[self.categories addArrangedSubview:chip];}
    self.search=[UISearchTextField new];self.search.accessibilityIdentifier=@"drift.catalog.search";self.search.textColor=DriftColor(DriftText,self.dark,NO);self.search.backgroundColor=DriftColor(DriftRaisedSurface,self.dark,NO);[self.search.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[self.search addTarget:self action:@selector(searchChanged) forControlEvents:UIControlEventEditingChanged];
    self.filter=DriftCatalogButton(@"All",self.dark);self.filter.showsMenuAsPrimaryAction=YES;self.filter.accessibilityIdentifier=@"drift.catalog.filter";[self.filter setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    self.advanced=DriftCatalogButton(@"",self.dark);[self.advanced setImage:DriftActionGlyph(@"filter",18) forState:UIControlStateNormal];self.advanced.accessibilityLabel=NSLocalizedString(@"Catalog filters",nil);NSLayoutConstraint *advancedWidth=[self.advanced.widthAnchor constraintEqualToConstant:44];advancedWidth.priority=999;advancedWidth.active=YES;[self.advanced addTarget:self action:@selector(openFilters) forControlEvents:UIControlEventTouchUpInside];
    self.importButton=DriftCatalogButton(@"",self.dark);[self.importButton setImage:DriftActionGlyph(@"import",18) forState:UIControlStateNormal];self.importButton.accessibilityLabel=NSLocalizedString(@"Import modpack",nil);NSLayoutConstraint *importWidth=[self.importButton.widthAnchor constraintEqualToConstant:44];importWidth.priority=999;importWidth.active=YES;[self.importButton addTarget:self action:@selector(openImport) forControlEvents:UIControlEventTouchUpInside];
    UIStackView *searchRow=DriftCatalogStack(@[self.search,self.filter,self.advanced,self.importButton],UILayoutConstraintAxisHorizontal,8);self.searchRow=searchRow;
    self.wideSearchWidth=[self.search.widthAnchor constraintEqualToConstant:225];self.wideSearchWidth.priority=UILayoutPriorityDefaultHigh;
    self.options=[UISegmentedControl new];self.options.selectedSegmentTintColor=DriftColor(DriftRaisedSurface,self.dark,NO);[self.options setTitleTextAttributes:@{NSForegroundColorAttributeName:DriftColor(DriftText,self.dark,NO)} forState:UIControlStateNormal];[self.options.heightAnchor constraintGreaterThanOrEqualToConstant:38].active=YES;[self.options addTarget:self action:@selector(optionChanged:) forControlEvents:UIControlEventValueChanged];
    self.table=[[DriftHintTableView alloc]initWithFrame:CGRectZero style:UITableViewStylePlain];self.table.backgroundColor=UIColor.clearColor;self.table.separatorStyle=UITableViewCellSeparatorStyleNone;self.table.rowHeight=UITableViewAutomaticDimension;self.table.estimatedRowHeight=66;self.table.dataSource=self;self.table.delegate=self;self.table.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;self.table.insetsContentViewsToSafeArea=NO; /* DriftLayout already accounts for the cutout. */self.table.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;[self.table registerClass:DriftCatalogCell.class forCellReuseIdentifier:@"DriftCatalogCell"];
    self.emptyText=DriftCatalogLabel(@"",14,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO));self.emptyText.textAlignment=NSTextAlignmentCenter;
    self.retry=DriftCatalogButton(NSLocalizedString(@"Retry",nil),self.dark);[self.retry addTarget:self action:@selector(retryPage) forControlEvents:UIControlEventTouchUpInside];
    UIStackView *empty=DriftCatalogStack(@[self.emptyText,self.retry],UILayoutConstraintAxisVertical,8);empty.frame=CGRectMake(0,0,200,120);self.emptyPanel=empty;
    UIStackView *root=DriftCatalogStack(@[header,strip,searchRow,self.options,self.table],UILayoutConstraintAxisVertical,10);self.root=root;root.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:root];[NSLayoutConstraint activateConstraints:@[[root.topAnchor constraintEqualToAnchor:self.view.topAnchor],[root.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[root.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[root.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]]];
    [self layoutToolbar];[self refreshControls];[self reloadCatalog];
}
- (void)layoutToolbar{
    if(!self.isViewLoaded)return;
    [self.header removeArrangedSubview:self.centerGlass];[self.centerGlass removeFromSuperview];
    [self.header removeArrangedSubview:self.searchRow];[self.root removeArrangedSubview:self.searchRow];[self.searchRow removeFromSuperview];
    if(self.wide)[self.header addArrangedSubview:self.searchRow];else [self.root insertArrangedSubview:self.searchRow atIndex:2];
    [self.header addArrangedSubview:self.centerGlass];self.subtitle.hidden=self.wide;self.options.hidden=self.wide;self.filter.hidden=!self.wide;
    self.wideSearchWidth.active=self.wide;
}
- (void)setDriftContentWidth:(CGFloat)width{BOOL wide=width>=600;if(wide==self.wide)return;self.wide=wide;[self layoutToolbar];[self.table reloadData];}
- (void)categoryTapped:(UIButton *)b{[self selectCategory:DriftCatalogKinds()[b.tag]];}
- (void)selectCategory:(NSString *)category{
    if(![DriftCatalogKinds() containsObject:category])return;self.category=category;
    self.source=[category isEqual:@"versions"]?DriftCatalogMinecraft:[category isEqual:@"world"]?DriftCatalogCurseForge:self.sourceForCategory?self.sourceForCategory(category):DriftCatalogModrinth;
    self.search.text=@"";[self refreshControls];[self reloadCatalog];
}
- (void)refreshControls{
    BOOL versions=[self.category isEqual:@"versions"];self.advanced.hidden=versions;self.importButton.hidden=![self.category isEqual:@"modpack"];
    NSUInteger current=[DriftCatalogKinds() indexOfObject:self.category];
    NSString *placeholder=[NSString stringWithFormat:NSLocalizedString(@"Search %@…",nil),DriftCatalogNames()[current].lowercaseString];
    self.search.attributedPlaceholder=[[NSAttributedString alloc]initWithString:placeholder attributes:@{NSForegroundColorAttributeName:DriftColor(DriftMuted,self.dark,NO)}];
    for(UIButton *chip in self.categories.arrangedSubviews){BOOL active=chip.tag==current;chip.backgroundColor=active?DriftColor(DriftRaisedSurface,self.dark,NO):UIColor.clearColor;chip.accessibilityTraits=active?UIAccessibilityTraitButton|UIAccessibilityTraitSelected:UIAccessibilityTraitButton;}
    NSArray *choices=versions?@[NSLocalizedString(@"All",nil),NSLocalizedString(@"Release",nil),NSLocalizedString(@"Snapshot",nil),NSLocalizedString(@"Old beta / alpha",nil)]:@[ @"Modrinth",@"CurseForge" ];
    NSUInteger selected=versions?self.versionFilter:self.source==DriftCatalogCurseForge?1:0;
    [self.options removeAllSegments];for(NSUInteger i=0;i<choices.count;i++){[self.options insertSegmentWithTitle:choices[i] atIndex:i animated:NO];if([self.category isEqual:@"world"]&&i==0)[self.options setEnabled:NO forSegmentAtIndex:i];}self.options.selectedSegmentIndex=selected;
    [self.filter setTitle:choices[selected] forState:UIControlStateNormal];NSMutableArray *actions=[NSMutableArray array];__weak typeof(self) weakSelf=self;
    for(NSUInteger i=0;i<choices.count;i++){if([self.category isEqual:@"world"]&&i==0)continue;UIAction *option=[UIAction actionWithTitle:choices[i] image:nil identifier:nil handler:^(__kindof UIAction *a){
        if(versions)weakSelf.versionFilter=i;else{weakSelf.source=i==0?DriftCatalogModrinth:DriftCatalogCurseForge;if(weakSelf.didSetSource)weakSelf.didSetSource(weakSelf.category,weakSelf.source);}
        [weakSelf refreshControls];[weakSelf reloadCatalog];
    }];option.state=i==selected?UIMenuElementStateOn:UIMenuElementStateOff;[actions addObject:option];}
    self.filter.menu=[UIMenu menuWithChildren:actions];
}
- (void)optionChanged:(UISegmentedControl *)sender{
    NSInteger selected=sender.selectedSegmentIndex;if(selected<0)return;
    if([self.category isEqual:@"versions"])self.versionFilter=selected;else{self.source=selected==0?DriftCatalogModrinth:DriftCatalogCurseForge;if(self.didSetSource)self.didSetSource(self.category,self.source);}
    [self refreshControls];[self reloadCatalog];
}
- (void)searchChanged{
    NSUInteger marker=++self.generation;self.loading=NO;self.hasMore=NO;__weak typeof(self) weakSelf=self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(.25*NSEC_PER_SEC)),dispatch_get_main_queue(),^{if(weakSelf.generation==marker)[weakSelf reloadCatalog];});
}
- (void)reloadCatalog{
    ++self.generation;self.offset=0;self.records=@[];self.hasMore=YES;self.error=nil;self.loading=NO;[self.table reloadData];[self loadPage];
}
- (void)loadPage{
    if(self.loading||!self.hasMore)return;
    if(!self.fetch){self.hasMore=NO;[self refreshStatus];return;}
    self.loading=YES;self.error=nil;[self refreshStatus];NSUInteger generation=self.generation,offset=self.offset;
    DriftCatalogRequest *r=[DriftCatalogRequest new];r.category=self.category;r.source=self.source;r.query=self.search.text?:@"";r.gameVersion=self.gameVersion;r.loader=self.loader;r.sort=self.sort;r.offset=offset;r.versionFilter=self.versionFilter;
    __weak typeof(self) weakSelf=self;
    self.fetch(r,^(NSArray<DriftCatalogRecord *> *rows,BOOL more,NSError *error){
        void (^update)(void)=^{__strong typeof(weakSelf) s=weakSelf;if(!s||s.generation!=generation)return;s.loading=NO;
            if(!rows){s.error=error?:[NSError errorWithDomain:@"DriftCatalog" code:1 userInfo:@{NSLocalizedDescriptionKey:NSLocalizedString(@"Unable to load catalog",nil)}];}
            else{NSMutableArray *combined=[s.records mutableCopy];NSUInteger before=combined.count;NSMutableSet *seen=[NSMutableSet set];for(DriftCatalogRecord *v in combined)[seen addObject:v.identifier];for(DriftCatalogRecord *v in rows)if(![seen containsObject:v.identifier]){[seen addObject:v.identifier];[combined addObject:v];}s.records=combined;s.hasMore=more&&combined.count>before;s.offset=offset+30;}
            [s.table reloadData];[s refreshStatus];
        };if(NSThread.isMainThread)update();else dispatch_async(dispatch_get_main_queue(),update);
    });
}
- (void)refreshStatus{
    self.retry.hidden=self.error==nil;self.emptyText.text=self.error?self.error.localizedDescription:self.loading?NSLocalizedString(@"Loading…",nil):NSLocalizedString(@"No matching results",nil);
    self.table.backgroundView=self.records.count?nil:self.emptyPanel;
    if(self.records.count&&self.error){UIButton *retry=DriftCatalogButton(NSLocalizedString(@"Retry",nil),self.dark);[retry addTarget:self action:@selector(retryPage) forControlEvents:UIControlEventTouchUpInside];retry.frame=CGRectMake(0,0,100,44);self.table.tableFooterView=retry;}else self.table.tableFooterView=nil;
}
- (void)retryPage{[self loadPage];}
- (void)openCenter{if(self.didOpenRoute)self.didOpenRoute(@"tasks");}
- (void)openImport{if(self.didOpenRoute)self.didOpenRoute(@"modpack-import");}
- (void)openFilters{
    UIAlertController *sheet=[UIAlertController alertControllerWithTitle:NSLocalizedString(@"Catalog filters",nil) message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf=self;
    [sheet addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%@: %@",NSLocalizedString(@"Minecraft version",nil),self.gameVersion.length?self.gameVersion:NSLocalizedString(@"All",nil)] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a){[weakSelf chooseGameVersion];}]];
    if([self.category isEqual:@"mod"])[sheet addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%@: %@",NSLocalizedString(@"Mod loader",nil),self.loader.length?self.loader:NSLocalizedString(@"All",nil)] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a){[weakSelf chooseOption:NSLocalizedString(@"Mod loader",nil) labels:@[NSLocalizedString(@"All",nil),@"Fabric",@"Forge",@"NeoForge",@"Quilt"] values:@[@"",@"fabric",@"forge",@"neoforge",@"quilt"] loader:YES];}]];
    [sheet addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Sort results",nil) style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a){[weakSelf chooseOption:NSLocalizedString(@"Sort results",nil) labels:@[NSLocalizedString(@"Relevance",nil),NSLocalizedString(@"Downloads",nil),NSLocalizedString(@"Follows",nil),NSLocalizedString(@"Newest",nil),NSLocalizedString(@"Updated",nil)] values:@[@"relevance",@"downloads",@"follows",@"newest",@"updated"] loader:NO];}]];
    [sheet addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Reset filters",nil) style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a){weakSelf.gameVersion=@"";weakSelf.loader=@"";weakSelf.sort=@"";[weakSelf reloadCatalog];}]];
    [sheet addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Close",nil) style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView=self.advanced;sheet.popoverPresentationController.sourceRect=self.advanced.bounds;[self presentViewController:sheet animated:YES completion:nil];
}
- (void)chooseGameVersion{
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:NSLocalizedString(@"Minecraft version",nil) message:NSLocalizedString(@"Enter a version or leave blank for all.",nil) preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field){field.text=self.gameVersion;field.placeholder=@"1.21.1";field.autocorrectionType=UITextAutocorrectionTypeNo;}];
    [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel",nil) style:UIAlertActionStyleCancel handler:nil]];__weak typeof(self) weakSelf=self;
    [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Apply",nil) style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a){weakSelf.gameVersion=[alert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]?:@"";[weakSelf reloadCatalog];}]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)chooseOption:(NSString *)title labels:(NSArray<NSString *> *)labels values:(NSArray<NSString *> *)values loader:(BOOL)loader{
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleActionSheet];__weak typeof(self) weakSelf=self;
    for(NSUInteger i=0;i<labels.count;i++){[alert addAction:[UIAlertAction actionWithTitle:labels[i] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a){if(loader)weakSelf.loader=values[i];else weakSelf.sort=values[i];[weakSelf reloadCatalog];}]];}
    [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel",nil) style:UIAlertActionStyleCancel handler:nil]];alert.popoverPresentationController.sourceView=self.advanced;alert.popoverPresentationController.sourceRect=self.advanced.bounds;[self presentViewController:alert animated:YES completion:nil];
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section{return self.records.count;}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath{DriftCatalogCell *cell=[tableView dequeueReusableCellWithIdentifier:@"DriftCatalogCell" forIndexPath:indexPath];[cell configure:self.records[indexPath.row] dark:self.dark wide:self.wide];if(self.bindIcon)self.bindIcon(cell.tile,self.records[indexPath.row]);return cell;}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath{if(indexPath.row<self.records.count&&self.didOpenRecord)self.didOpenRecord(self.records[indexPath.row]);}
- (void)tableView:(UITableView *)tableView didEndDisplayingCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath{if(self.cancelIcon&&[cell isKindOfClass:DriftCatalogCell.class])self.cancelIcon(((DriftCatalogCell *)cell).tile);}
- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)p{if(self.hasMore&&!self.loading&&!self.error&&self.records.count-p.row<=5)[self loadPage];}
@end
