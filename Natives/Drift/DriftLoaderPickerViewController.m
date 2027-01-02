#import "DriftLoaderPickerViewController.h"
#import "DriftAppearance.h"
static BOOL DLID(NSString *v){return v.length&&![v isEqual:@"."]&&![v isEqual:@".."]&&[v isEqual:v.lastPathComponent]&&[v rangeOfCharacterFromSet:[[NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._+-"] invertedSet]].location==NSNotFound;}
@implementation DriftLoaderChoice
- (NSString *)installedVersionIdentifier{
    if(!DLID(self.minecraft))return nil;
    if([self.kind isEqual:@"vanilla"])return self.minecraft;
    if(!DLID(self.version))return nil;
    if([@[@"fabric",@"quilt"] containsObject:self.kind])return [NSString stringWithFormat:@"%@-loader-%@-%@",self.kind,self.version,self.minecraft];
    if([@[@"forge",@"neoforge"] containsObject:self.kind])return [NSString stringWithFormat:@"%@-%@-%@",self.minecraft,self.kind,self.version];
    if([self.kind isEqual:@"optifine"]&&DLID(self.raw[@"type"])&&DLID(self.raw[@"patch"]))return [NSString stringWithFormat:@"%@-OptiFine_%@_%@",self.minecraft,self.raw[@"type"],self.raw[@"patch"]];
    return nil;
}
@end
static UILabel *DLLabel(NSString *s,CGFloat size,UIFontWeight weight,UIColor *color){UILabel*l=[UILabel new];l.text=s;l.font=[UIFont systemFontOfSize:size weight:weight];l.numberOfLines=0;l.textColor=color;return l;}
static UIStackView *DLStack(NSArray *a,BOOL wide,CGFloat gap){UIStackView*s=[[UIStackView alloc]initWithArrangedSubviews:a];s.axis=wide?UILayoutConstraintAxisHorizontal:UILayoutConstraintAxisVertical;s.spacing=gap;s.alignment=wide?UIStackViewAlignmentCenter:UIStackViewAlignmentFill;return s;}
@interface DriftLoaderPickerViewController ()
@property(nonatomic,copy) NSString *minecraft,*kind,*failure;
@property(nonatomic) BOOL dark,loading,wide;
@property(nonatomic) NSUInteger generation;
@property(nonatomic,copy) NSArray<DriftLoaderChoice *> *choices;
@property(nonatomic,strong) UIStackView *header,*body;
@property(nonatomic,strong) UISearchTextField *search;
@property(nonatomic,strong) UIScrollView *scroll;
@end
@implementation DriftLoaderPickerViewController
- (instancetype)initWithMinecraft:(NSString *)minecraft dark:(BOOL)dark{if((self=[super initWithNibName:nil bundle:nil])){_minecraft=minecraft;_dark=dark;_choices=@[];}return self;}
- (UIColor *)ink{return DriftColor(DriftText,self.dark,NO);}
- (UIColor *)muted{return DriftColor(DriftMuted,self.dark,NO);}
- (void)viewDidLoad{
    [super viewDidLoad];self.header=DLStack(@[],NO,8);self.body=DLStack(@[],NO,8);self.scroll=[DriftHintScrollView new];self.scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;self.body.translatesAutoresizingMaskIntoConstraints=NO;[self.scroll addSubview:self.body];self.search=[UISearchTextField new];self.search.attributedPlaceholder=[[NSAttributedString alloc]initWithString:NSLocalizedString(@"Find loader version",nil) attributes:@{NSForegroundColorAttributeName:self.muted}];self.search.accessibilityIdentifier=@"drift.loader.search";[self.search.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[self.search addTarget:self action:@selector(renderBody) forControlEvents:UIControlEventEditingChanged];
    UIStackView*root=DLStack(@[self.header,self.scroll],NO,10);root.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:root];[NSLayoutConstraint activateConstraints:@[[root.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[root.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[root.topAnchor constraintEqualToAnchor:self.view.topAnchor],[root.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[self.body.topAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.topAnchor],[self.body.bottomAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.bottomAnchor constant:-10],[self.body.leadingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.leadingAnchor],[self.body.trailingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.trailingAnchor],[self.body.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor]]];[self render];if(self.initialKind.length)[self fetch:self.initialKind];
}
- (void)viewDidLayoutSubviews{[super viewDidLayoutSubviews];BOOL wide=self.view.bounds.size.width>=480;if(wide!=self.wide){self.wide=wide;if(!self.kind)[self renderBody];}}
- (void)clear:(UIStackView*)s{for(UIView*v in s.arrangedSubviews.copy){[s removeArrangedSubview:v];[v removeFromSuperview];}}
- (UIButton*)button:(NSString*)name identifier:(NSString*)identifier action:(dispatch_block_t)action{
    UIButton*b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:name forState:UIControlStateNormal];b.accessibilityIdentifier=identifier;b.backgroundColor=DriftColor(DriftSurface,self.dark,NO);[b setTitleColor:self.ink forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];b.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeading;b.contentEdgeInsets=UIEdgeInsetsMake(10,14,10,14);b.layer.cornerRadius=18;b.layer.borderWidth=1;b.layer.borderColor=DriftColor(DriftBorder,self.dark,NO).CGColor;[b.heightAnchor constraintGreaterThanOrEqualToConstant:52].active=YES;[b addAction:[UIAction actionWithHandler:^(__kindof UIAction*a){if(action)action();}] forControlEvents:UIControlEventTouchUpInside];return b;
}
- (void)render{[self clear:self.header];[self.search removeFromSuperview];__weak typeof(self)w=self;UIButton*back=[self button:@"‹" identifier:@"drift.loader.back" action:^{if(w.kind&&!w.initialKind.length){w.generation++;w.kind=nil;w.loading=NO;[w render];}else if(w.didReturn)w.didReturn();}];[back.widthAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;back.accessibilityLabel=@"Back";DriftApplyActionGlyph(back,@"back",17,YES);[self.header addArrangedSubview:DLStack(@[back,DLLabel(self.kind?@"Loader version":@"Choose mod loader",25,UIFontWeightBold,self.ink)],YES,10)];[self.header addArrangedSubview:DLLabel(self.minecraft,13,UIFontWeightRegular,self.muted)];if(self.kind)[self.header addArrangedSubview:self.search];[self renderBody];}
- (void)renderBody{
    [self clear:self.body];__weak typeof(self)w=self;
    if(!self.kind){
        for(NSArray *pair in @[@[@"vanilla",@"Vanilla"],@[@"fabric",@"Fabric"],@[@"forge",@"Forge"],@[@"quilt",@"Quilt"],@[@"neoforge",@"NeoForge"],@[@"optifine",@"OptiFine"]]){
            NSString*k=pair[0];UIButton *choice=[self button:pair[1] identifier:[@"drift.loader.kind." stringByAppendingString:k] action:^{if([k isEqual:@"vanilla"]){DriftLoaderChoice*c=[DriftLoaderChoice new];c.kind=k;c.minecraft=w.minecraft;c.version=@"";c.label=@"Vanilla";c.raw=@{};if(w.didChoose)w.didChoose(c);}else [w fetch:k];}];
            UIImage *art=[k isEqual:@"vanilla"]?DriftMinecraftArtwork(DriftVersionArtworkType(self.minecraft)):DriftLoaderArtwork(k);
            if(art){
                UIGraphicsImageRenderer *r=[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(24,24)];
                UIImage *tile=[r imageWithActions:^(UIGraphicsImageRendererContext *ctx){[art drawInRect:CGRectMake(0,0,24,24)];}];
                [choice setImage:[tile imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal] forState:UIControlStateNormal];
                choice.imageEdgeInsets=UIEdgeInsetsMake(0,-3,0,3);choice.titleEdgeInsets=UIEdgeInsetsMake(0,8,0,-8);
            }
            [self.body addArrangedSubview:choice];
        }if(self.wide)DriftPairTrailingRows(self.body,0);return;
    }
    if(self.loading){[self.body addArrangedSubview:DLLabel(@"Loading compatible versions…",14,UIFontWeightRegular,self.muted)];return;}
    if(self.failure){[self.body addArrangedSubview:DLLabel(self.failure,14,UIFontWeightRegular,self.muted)];[self.body addArrangedSubview:[self button:@"Retry" identifier:@"drift.loader.retry" action:^{[w fetch:w.kind];}]];return;}
    NSUInteger count=0;NSString*q=self.search.text?:@"";for(DriftLoaderChoice*c in self.choices){if(q.length&&![c.label localizedCaseInsensitiveContainsString:q])continue;if(count++>=100)break;[self.body addArrangedSubview:[self button:c.label identifier:[@"drift.loader.version." stringByAppendingString:c.version] action:^{if(w.didChoose)w.didChoose(c);}]];}
    if(!count)[self.body addArrangedSubview:DLLabel(@"No compatible loader versions found.",14,UIFontWeightRegular,self.muted)];
}
- (void)fetch:(NSString*)kind{self.kind=kind;self.loading=YES;self.failure=nil;self.search.text=@"";self.choices=@[];NSUInteger generation=++self.generation;[self render];__weak typeof(self)w=self;
    if(!self.fetchChoices){self.loading=NO;self.failure=@"Loader source unavailable";[self renderBody];return;}
    self.fetchChoices(kind,self.minecraft,^(NSArray *choices,NSError*e){if(w.generation!=generation)return;w.loading=NO;w.failure=e.localizedDescription;w.choices=choices?:@[];[w renderBody];});}
@end
