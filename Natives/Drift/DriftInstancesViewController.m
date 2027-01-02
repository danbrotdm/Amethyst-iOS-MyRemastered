#import "DriftInstancesViewController.h"
#import "DriftAppearance.h"

static UILabel *DriftInstanceText(NSString *text,CGFloat size,UIFontWeight weight,UIColor *color){
    UILabel *l=[UILabel new];l.text=text;l.font=[UIFont systemFontOfSize:size weight:weight];l.textColor=color;l.numberOfLines=0;return l;
}
static UIStackView *DriftInstanceVertical(NSArray<UIView *> *views,CGFloat spacing){
    UIStackView *s=[[UIStackView alloc]initWithArrangedSubviews:views];s.axis=UILayoutConstraintAxisVertical;s.spacing=spacing;s.alignment=UIStackViewAlignmentFill;return s;
}
static UIStackView *DriftInstanceHorizontal(NSArray<UIView *> *views,CGFloat spacing){
    UIStackView *s=[[UIStackView alloc]initWithArrangedSubviews:views];s.axis=UILayoutConstraintAxisHorizontal;s.spacing=spacing;s.alignment=UIStackViewAlignmentCenter;return s;
}
static UIButton *DriftInstanceActionButton(NSString *title,NSString *identifier,BOOL primary,BOOL dark){
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.accessibilityIdentifier=identifier;
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:DriftColor(primary?DriftPrimaryInk:DriftAccent,dark,NO) forState:UIControlStateNormal];
    b.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.75;
    b.contentEdgeInsets=UIEdgeInsetsMake(8,12,8,12);b.layer.cornerRadius=16;b.layer.cornerCurve=kCACornerCurveContinuous;
    if(primary)b.backgroundColor=DriftColor(DriftAccent,dark,NO);
    [b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;
    return b;
}
static void DriftInstanceSurface(UIView *view,BOOL dark,CGFloat radius){
    view.backgroundColor=DriftColor(DriftSurface,dark,NO);view.layer.cornerRadius=radius;view.layer.cornerCurve=kCACornerCurveContinuous;view.layer.borderWidth=1;view.layer.borderColor=DriftColor(DriftBorder,dark,NO).CGColor;
}
@interface DriftInstanceRow : UIControl
@property(nonatomic,copy) NSString *profileID;
- (instancetype)initWithTitle:(NSString *)title subtitle:(NSString *)subtitle icon:(UIImage *)icon tile:(UIColor *)tile trail:(NSString *)trail dark:(BOOL)dark;
@end
@implementation DriftInstanceRow
- (instancetype)initWithTitle:(NSString *)title subtitle:(NSString *)subtitle icon:(UIImage *)icon tile:(UIColor *)tile trail:(NSString *)trail dark:(BOOL)dark{
    if((self=[super initWithFrame:CGRectZero])){
        DriftInstanceSurface(self,dark,20);UIColor *ink=DriftColor(DriftText,dark,NO),*muted=DriftColor(DriftMuted,dark,NO);
        UIImageView *image=[[UIImageView alloc]initWithImage:icon];image.tintColor=ink;image.contentMode=icon.renderingMode==UIImageRenderingModeAlwaysTemplate?UIViewContentModeCenter:UIViewContentModeScaleAspectFit;image.backgroundColor=tile;image.layer.cornerRadius=11;image.clipsToBounds=YES;
        [image.widthAnchor constraintEqualToConstant:38].active=YES;[image.heightAnchor constraintEqualToConstant:38].active=YES;
        UILabel *name=DriftInstanceText(title,15,UIFontWeightSemibold,ink),*meta=DriftInstanceText(subtitle,12,UIFontWeightRegular,muted);name.numberOfLines=2;meta.numberOfLines=2;
        UILabel *end=DriftInstanceText(trail,12,UIFontWeightSemibold,DriftColor(DriftAccent,dark,NO));end.numberOfLines=1;[end setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[end setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        UIStackView *row=DriftInstanceHorizontal(@[image,DriftInstanceVertical(@[name,meta],2),end],10);row.translatesAutoresizingMaskIntoConstraints=NO;row.userInteractionEnabled=NO;[self addSubview:row];
        [NSLayoutConstraint activateConstraints:@[[row.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:12],[row.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-12],[row.topAnchor constraintEqualToAnchor:self.topAnchor constant:10],[row.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-10],[self.heightAnchor constraintGreaterThanOrEqualToConstant:58]]];
        self.isAccessibilityElement=YES;self.accessibilityTraits=UIAccessibilityTraitButton;
        self.accessibilityLabel=[NSString stringWithFormat:@"%@, %@, %@",title,subtitle,trail];
    }return self;
}
@end

@interface DriftInstancesViewController ()
@property(nonatomic) BOOL dark,picker,wide;
@property(nonatomic,strong) DriftProfileLibrary *library;
@property(nonatomic,copy,nullable) NSString *viewedIdentifier;
@property(nonatomic,strong) UIStackView *root,*toolbar,*body;
@property(nonatomic,strong) UILabel *titleLabel,*count;
@property(nonatomic,strong) UIButton *create,*back;
@property(nonatomic,strong) UISearchTextField *search;
@property(nonatomic,strong) UIScrollView *scroll;
@end

@implementation DriftInstancesViewController
- (instancetype)initWithDark:(BOOL)dark picker:(BOOL)picker{
    if((self=[super initWithNibName:nil bundle:nil])){
        _dark=dark;_picker=picker;_library=[[DriftProfileLibrary alloc]initWithProfiles:@{} selectedIdentifier:nil];
    }return self;
}
- (void)viewDidLoad{
    [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;
    self.titleLabel=DriftInstanceText(self.picker?NSLocalizedString(@"Select instance",nil):NSLocalizedString(@"Instances",nil),25,UIFontWeightBold,DriftColor(DriftText,self.dark,NO));
    self.count=DriftInstanceText(@"",13,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO));
    self.create=DriftInstanceActionButton(NSLocalizedString(@"New instance",nil),@"drift.instance.create",YES,self.dark);
    DriftApplyActionGlyph(self.create,@"plus",15,NO);[self.create addTarget:self action:@selector(createInstance) forControlEvents:UIControlEventTouchUpInside];
    self.back=DriftInstanceActionButton(NSLocalizedString(@"Back",nil),@"drift.instance.back",NO,self.dark);
    DriftApplyActionGlyph(self.back,@"back",17,YES);[self.back.widthAnchor constraintEqualToConstant:44].active=YES;[self.back setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [self.back addTarget:self action:@selector(backAction) forControlEvents:UIControlEventTouchUpInside];
    self.search=[UISearchTextField new];self.search.accessibilityIdentifier=@"drift.instance.search";self.search.attributedPlaceholder=[[NSAttributedString alloc]initWithString:NSLocalizedString(@"Find an instance",nil) attributes:@{NSForegroundColorAttributeName:DriftColor(DriftMuted,self.dark,NO)}];
    self.search.textColor=DriftColor(DriftText,self.dark,NO);self.search.backgroundColor=DriftColor(DriftRaisedSurface,self.dark,NO);
    [self.search.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[self.search addTarget:self action:@selector(filterChanged) forControlEvents:UIControlEventEditingChanged];
    self.root=DriftInstanceVertical(@[],12);self.root.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:self.root];
    self.toolbar=DriftInstanceVertical(@[],10);[self.root addArrangedSubview:self.toolbar];
    self.scroll=[DriftHintScrollView new];self.scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    self.scroll.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;[self.root addArrangedSubview:self.scroll];
    self.body=DriftInstanceVertical(@[],8);self.body.translatesAutoresizingMaskIntoConstraints=NO;[self.scroll addSubview:self.body];
    [NSLayoutConstraint activateConstraints:@[[self.root.topAnchor constraintEqualToAnchor:self.view.topAnchor],[self.root.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[self.root.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[self.root.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[self.body.topAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.topAnchor],[self.body.bottomAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.bottomAnchor constant:-12],[self.body.leadingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.leadingAnchor],[self.body.trailingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.trailingAnchor],[self.body.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor]]];
    [self render];
}
- (void)setDriftContentWidth:(CGFloat)width{
    BOOL wide=width>=600;if(self.wide==wide)return;self.wide=wide;
    if(self.isViewLoaded)[self render];
}
- (void)applyLibrary:(DriftProfileLibrary *)library{
    self.library=library;
    if(self.viewedIdentifier&&![library profileWithIdentifier:self.viewedIdentifier])self.viewedIdentifier=nil;
    if(self.isViewLoaded)[self render];
}
- (void)clear:(UIStackView *)stack{
    for(UIView *v in stack.arrangedSubviews.copy){[stack removeArrangedSubview:v];[v removeFromSuperview];}
}
- (void)render{
    [self clear:self.toolbar];
    // Unparent reusable controls from previous toolbar sub-stacks.
    for(UIView *v in @[self.titleLabel,self.count,self.search,self.create,self.back])[v removeFromSuperview];
    BOOL detail=self.viewedIdentifier.length>0;
    self.titleLabel.text=detail?NSLocalizedString(@"Instance overview",nil):self.picker?NSLocalizedString(@"Select instance",nil):NSLocalizedString(@"Instances",nil);
    self.count.text=[NSString stringWithFormat:NSLocalizedString(@"%lu instances",nil),(unsigned long)self.library.profiles.count];
    if(detail){
        UIButton *options=DriftInstanceActionButton(@"•••",@"drift.instance.options",NO,self.dark);options.accessibilityLabel=NSLocalizedString(@"Instance options",nil);DriftApplyActionGlyph(options,@"more",17,YES);
        [options addTarget:self action:@selector(showOptions) forControlEvents:UIControlEventTouchUpInside];
        [options.widthAnchor constraintEqualToConstant:44].active=YES;[options setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [self.toolbar addArrangedSubview:DriftInstanceHorizontal(@[self.back,self.titleLabel,options],10)];
    }
    else{
        UIStackView *heading=DriftInstanceVertical(@[self.titleLabel,self.count],4);
        [heading setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
        [self.create setContentHuggingPriority:UILayoutPriorityDefaultHigh+1 forAxis:UILayoutConstraintAxisHorizontal];
        if(self.picker){[self.toolbar addArrangedSubview:DriftInstanceHorizontal(@[self.back,heading],10)];[self.toolbar addArrangedSubview:self.search];}
        else if(self.wide){[self.toolbar addArrangedSubview:DriftInstanceHorizontal(@[heading,self.search,self.create],12)];}
        else{[self.toolbar addArrangedSubview:DriftInstanceHorizontal(@[heading,self.create],10)];[self.toolbar addArrangedSubview:self.search];}
    }
    [self renderBody];
}
- (void)renderBody{
    [self clear:self.body];
    if(self.viewedIdentifier.length){[self renderOverview];return;}
    NSArray<DriftInstanceSummary *> *results=[self.library matchingQuery:self.search.text?:@""];
    NSMutableArray *rows=[NSMutableArray array];
    for(DriftInstanceSummary *p in results){
        BOOL current=[p.identifier isEqual:self.library.selected.identifier];
        NSString *trail=current?NSLocalizedString(@"Active",nil):self.picker?NSLocalizedString(@"Select",nil):@"›";
        DriftInstanceRow *row=[[DriftInstanceRow alloc]initWithTitle:p.name subtitle:p.subtitle icon:p.icon tile:p.tileColor trail:trail dark:self.dark];
        row.profileID=p.identifier;row.accessibilityIdentifier=@"drift.instance.row";
        if(current)row.accessibilityTraits|=UIAccessibilityTraitSelected;
        [row addTarget:self action:@selector(openRow:) forControlEvents:UIControlEventTouchUpInside];[rows addObject:row];
    }
    if(!rows.count)[self.body addArrangedSubview:DriftInstanceText(NSLocalizedString(@"No matching instances",nil),14,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO))];
    for(NSUInteger i=0;i<rows.count;){
        if(self.wide&&!self.picker&&rows.count>1){
            UIView *right=i+1<rows.count?rows[i+1]:[UIView new];
            UIStackView *pair=DriftInstanceHorizontal(@[rows[i],right],8);pair.alignment=UIStackViewAlignmentFill;pair.distribution=UIStackViewDistributionFillEqually;[self.body addArrangedSubview:pair];i+=2;
        }else{[self.body addArrangedSubview:rows[i++]];}
    }
    if(!self.picker){
        [self.body addArrangedSubview:DriftInstanceText(NSLocalizedString(@"Storage",nil),16,UIFontWeightBold,DriftColor(DriftText,self.dark,NO))];
        [self.body addArrangedSubview:[self routeRow:NSLocalizedString(@"Game directories",nil) subtitle:NSLocalizedString(@"View instance folders",nil) icon:@"folder" route:@"game-directory"]];
    }
}
- (DriftInstanceRow *)routeRow:(NSString *)title subtitle:(NSString *)subtitle icon:(NSString *)icon route:(NSString *)route{
    DriftInstanceRow *row=[[DriftInstanceRow alloc]initWithTitle:title subtitle:subtitle icon:DriftGlyph(icon,22) tile:DriftColor(DriftRaisedSurface,self.dark,NO) trail:@"›" dark:self.dark];
    row.accessibilityIdentifier=[@"drift.instance.route." stringByAppendingString:route];
    __weak typeof(self) weakSelf=self;
    [row addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){[weakSelf emit:DriftInstanceOpenRoute identifier:weakSelf.viewedIdentifier?:@"" route:route];}] forControlEvents:UIControlEventTouchUpInside];return row;
}
- (void)renderOverview{
    DriftInstanceSummary *p=[self.library profileWithIdentifier:self.viewedIdentifier];if(!p)return;
    BOOL selected=[p.identifier isEqual:self.library.selected.identifier];
    NSString *subtitle=[NSString stringWithFormat:@"%@ · %@",p.displayVersion.length?p.displayVersion:NSLocalizedString(@"Version not selected",nil),p.javaRuntime];
    DriftInstanceRow *hero=[[DriftInstanceRow alloc]initWithTitle:p.name subtitle:subtitle icon:p.icon tile:p.tileColor trail:selected?NSLocalizedString(@"Current",nil):@"" dark:self.dark];hero.userInteractionEnabled=NO;hero.accessibilityTraits=UIAccessibilityTraitStaticText;
    [self.body addArrangedSubview:hero];
    UIButton *play=DriftInstanceActionButton(NSLocalizedString(@"Play",nil),@"drift.instance.play",YES,self.dark);play.enabled=p.version.length>0;DriftApplyActionGlyph(play,@"play",15,NO);
    [play addTarget:self action:@selector(playViewed) forControlEvents:UIControlEventTouchUpInside];
    NSLayoutConstraint *playWidth=[play.widthAnchor constraintGreaterThanOrEqualToConstant:112];playWidth.priority=UILayoutPriorityRequired-1;playWidth.active=YES;
    [play setContentHuggingPriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisHorizontal];
    if(selected){UIStackView *actions=DriftInstanceHorizontal(@[play,[UIView new]],10);[self.body addArrangedSubview:actions];}
    else{UIButton *use=DriftInstanceActionButton(NSLocalizedString(@"Set as current",nil),@"drift.instance.use",NO,self.dark);[use addTarget:self action:@selector(useViewed) forControlEvents:UIControlEventTouchUpInside];UIStackView *actions=DriftInstanceHorizontal(@[play,use],10);[use setContentHuggingPriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisHorizontal];[actions addArrangedSubview:[UIView new]];[self.body addArrangedSubview:actions];}
    NSArray *groups=@[
       @[@"Configuration",@[@"Version & storage",@"Name, game version and isolation",@"cube",@"profile-version"],@[@"Memory & performance",@"RAM and graphics renderer",@"monitor",@"profile-performance"],@[@"Java & launch options",@"Runtime and JVM arguments",@"terminal",@"profile-java"],@[@"Controls",@"Touch and controller profiles",@"controller",@"profile-controls"]],
       @[@"Storage & sharing",@[@"Open instance directory",@"Files and folders",@"folder",@"files"],@[@"Export modpack",@"Create a portable archive",@"export",@"modpack-export"]],
       @[@"Installed resources",@[@"Mods",@"Manage and update",@"cube",@"manage-mods"],@[@"Shader packs",@"Manage installed shaders",@"sun",@"manage-shaders"],@[@"Resource packs",@"Manage textures",@"packs",@"manage-resources"],@[@"Data packs",@"Manage world datapacks",@"file",@"manage-data"],@[@"Worlds",@"Manage saves",@"globe",@"manage-worlds"],@[@"Components",@"Fabric API, OptiFine and loaders",@"download",@"components"],@[@"Servers",@"Multiplayer configuration",@"globe",@"server-settings"]]
    ];
    NSMutableArray *columns=[NSMutableArray array];for(NSArray *group in groups){
        NSMutableArray *contents=[NSMutableArray arrayWithObject:DriftInstanceText(NSLocalizedString(group[0],nil),16,UIFontWeightBold,DriftColor(DriftText,self.dark,NO))];
        for(NSUInteger i=1;i<group.count;i++){NSArray *r=group[i];[contents addObject:[self routeRow:NSLocalizedString(r[0],nil) subtitle:NSLocalizedString(r[1],nil) icon:r[2] route:r[3]]];}
        [columns addObject:DriftInstanceVertical(contents,8)];
    }
    if(self.wide){
        UIStackView *left=DriftInstanceVertical(@[columns[0],columns[1]],12);
        UIStackView *pair=DriftInstanceHorizontal(@[left,columns[2]],12);pair.distribution=UIStackViewDistributionFillEqually;pair.alignment=UIStackViewAlignmentTop;[self.body addArrangedSubview:pair];
    }else for(UIView *column in columns)[self.body addArrangedSubview:column];
}
- (void)filterChanged{[self renderBody];}
- (void)openRow:(DriftInstanceRow *)row{
    if(![self.library profileWithIdentifier:row.profileID])return;
    if(self.picker){[self emit:DriftInstanceSelect identifier:row.profileID route:@""];return;}
    [self showProfileIdentifier:row.profileID];
}
- (BOOL)showProfileIdentifier:(NSString *)identifier{
    if(self.picker||![self.library profileWithIdentifier:identifier])return NO;
    self.viewedIdentifier=identifier;
    if(self.isViewLoaded){[self.search resignFirstResponder];self.scroll.contentOffset=CGPointZero;[self render];}
    return YES;
}
- (void)showOptions{[self emit:DriftInstanceOpenRoute identifier:self.viewedIdentifier?:@"" route:@"instance-actions"];}
- (void)createInstance{[self emit:DriftInstanceCreate identifier:@"" route:@"new-instance"];}
- (void)playViewed{[self emit:DriftInstancePlay identifier:self.viewedIdentifier?:@"" route:@""];}
- (void)useViewed{[self emit:DriftInstanceSelect identifier:self.viewedIdentifier?:@"" route:@""];}
- (void)backAction{
    if(self.viewedIdentifier){self.viewedIdentifier=nil;self.scroll.contentOffset=CGPointZero;[self render];}
    else [self emit:DriftInstanceBack identifier:@"" route:@""];
}
- (void)emit:(DriftInstanceAction)action identifier:(NSString *)identifier route:(NSString *)route{
    if(self.didAct)self.didAct(action,identifier,route);
}
@end
