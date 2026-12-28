#import "DriftHomeView.h"
#import "DriftAppearance.h"

@implementation DriftProfileSummary
@end
@implementation DriftHomeState
@end

static UILabel *HomeLabel(NSString *title,CGFloat point,UIFontWeight weight,UIColor *color){
    UILabel *l=[UILabel new];l.text=title;
    l.font=[UIFont systemFontOfSize:point weight:weight];l.textColor=color;
    l.adjustsFontSizeToFitWidth=YES;l.minimumScaleFactor=.75;
    return l;
}
static UIButton *HomeButton(NSString *identifier,NSString *title,UIImage *image,UIColor *ink){
    UIButton *b=[UIButton buttonWithType:UIButtonTypeCustom];b.accessibilityIdentifier=identifier;
    [b setTitle:title forState:UIControlStateNormal];[b setTitleColor:ink forState:UIControlStateNormal];
    [b setImage:image forState:UIControlStateNormal];b.tintColor=ink;b.titleLabel.font=[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.7;
    b.imageView.contentMode=UIViewContentModeScaleAspectFit;
    return b;
}
static CGRect rect(CGFloat x,CGFloat y,CGFloat w,CGFloat h){return CGRectMake(x,y,MAX(0,w),MAX(0,h));}

@interface DriftHomeRow : UIControl
@property(nonatomic,strong) UIImageView *tile;
@property(nonatomic,strong) UILabel *nameLabel,*metaLabel,*trail;
@property(nonatomic,strong) UIImageView *chevron;
@property(nonatomic,copy) NSString *profileID;
@property(nonatomic) BOOL selector;
- (void)applyProfile:(DriftProfileSummary *)summary;
@end

@implementation DriftHomeRow
- (instancetype)init{
    if((self=[super initWithFrame:CGRectZero])){
        UIColor *ink=DriftColor(DriftText,YES,YES);
        _tile=[UIImageView new];_tile.contentMode=UIViewContentModeScaleAspectFit;
        _tile.tintColor=DriftColor(DriftText,YES,YES);
        _tile.backgroundColor=[UIColor colorWithRed:.34 green:.51 blue:.35 alpha:1];
        _tile.layer.cornerRadius=12;_tile.clipsToBounds=YES;
        _nameLabel=HomeLabel(@"",15,UIFontWeightBold,ink);
        _metaLabel=HomeLabel(@"",12,UIFontWeightRegular,DriftColor(DriftMuted,YES,YES));
        _trail=HomeLabel(@"Select",12,UIFontWeightSemibold,DriftColor(DriftAccent,YES,YES));
        _trail.textAlignment=NSTextAlignmentRight;
        _chevron=[[UIImageView alloc] initWithImage:DriftIcon(@"down",YES)];_chevron.tintColor=ink;_chevron.contentMode=UIViewContentModeScaleAspectFit;
        for(UIView *v in @[_tile,_nameLabel,_metaLabel,_trail,_chevron]){v.userInteractionEnabled=NO;[self addSubview:v];}
        self.isAccessibilityElement=YES;self.accessibilityTraits=UIAccessibilityTraitButton;
    }return self;
}
- (void)applyProfile:(DriftProfileSummary *)summary{
    self.profileID=summary.identifier;
    self.tile.image=summary.icon?:DriftIcon(@"grassblock",NO);
    self.tile.backgroundColor=summary.tileColor?:[UIColor colorWithRed:.34 green:.51 blue:.35 alpha:1];
    self.nameLabel.text=summary.name;
    self.metaLabel.text=summary.subtitle;
    self.accessibilityLabel=[NSString stringWithFormat:@"%@, %@",summary.name?:@"",summary.subtitle?:@""];
}
- (void)layoutSubviews{
    [super layoutSubviews];
    CGFloat w=self.bounds.size.width,h=self.bounds.size.height,p=self.selector?13:0,icon=self.selector?44:38;
    CGFloat trailing=self.selector?18:44,x=p+icon+12,wText=MAX(0,w-x-p-trailing-8);
    self.tile.frame=rect(p,(h-icon)/2,icon,icon);
    self.nameLabel.frame=rect(x,(h-36)/2,wText,19);
    self.metaLabel.frame=rect(x,(h-36)/2+21,wText,15);
    self.trail.hidden=self.selector;self.chevron.hidden=!self.selector;
    self.chevron.frame=rect(w-p-18,(h-18)/2,18,18);
    self.trail.frame=rect(w-p-44,(h-20)/2,44,20);
}
@end

@interface DriftHomeView ()
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic,strong) UIImageView *logo;
@property(nonatomic,strong) UILabel *brand,*caption,*title,*subtitle,*runtime,*recentsTitle,*emptyLabel;
@property(nonatomic,strong) UIVisualEffectView *toolsGlass,*accountGlass,*selectorGlass;
@property(nonatomic,strong) UIButton *tools,*account,*play,*jit,*manage;
@property(nonatomic,strong) UIView *dot,*recentsCard;
@property(nonatomic,strong) DriftHomeRow *selector;
@property(nonatomic,strong) NSArray<DriftHomeRow *> *rows;
@property(nonatomic,strong) DriftHomeState *state;
@property(nonatomic) DriftLayout driftLayout;
@end

@implementation DriftHomeView
- (instancetype)initWithLiquid:(BOOL)liquid{
    if((self=[super initWithFrame:CGRectZero])){
        UIColor *ink=DriftColor(DriftText,YES,YES),*muted=DriftColor(DriftMuted,YES,YES);
        _logo=[[UIImageView alloc] initWithImage:DriftIcon(@"logo",YES)];_logo.tintColor=ink;_logo.contentMode=UIViewContentModeScaleAspectFit;
        _brand=HomeLabel(@"air",29,UIFontWeightBold,ink);
        _toolsGlass=DriftGlass(liquid,YES,YES,22);_accountGlass=DriftGlass(liquid,YES,YES,22);
        _tools=HomeButton(@"drift.home.tools",nil,DriftIcon(@"more",YES),UIColor.labelColor);_tools.accessibilityLabel=@"Launcher tools";
        _account=HomeButton(@"drift.home.account",nil,DriftIcon(@"account",YES),UIColor.labelColor);_account.accessibilityLabel=@"Accounts";
        [_toolsGlass.contentView addSubview:_tools];[_accountGlass.contentView addSubview:_account];
        for(UIView *v in @[_logo,_brand,_toolsGlass,_accountGlass])[self addSubview:v];
        _scroll=[UIScrollView new];_scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
        _scroll.alwaysBounceVertical=NO;[self addSubview:_scroll];
        _caption=HomeLabel(@"SELECTED INSTANCE",11,UIFontWeightBold,muted);
        _title=HomeLabel(@"Minecraft",35,UIFontWeightBold,ink);
        _subtitle=HomeLabel(@"Java Edition",18,UIFontWeightRegular,muted);
        _selectorGlass=DriftGlass(liquid,YES,YES,23);
        _selector=[DriftHomeRow new];_selector.selector=YES;_selector.accessibilityIdentifier=@"drift.home.selector";
        [_selectorGlass.contentView addSubview:_selector];
        _play=HomeButton(@"drift.home.play",@"Play",DriftIcon(@"play",YES),DriftColor(DriftPrimaryInk,YES,YES));
        _play.backgroundColor=[UIColor colorWithRed:.82 green:.93 blue:.97 alpha:1];
        _play.layer.cornerRadius=26;_play.layer.cornerCurve=kCACornerCurveContinuous;
        _play.titleLabel.font=[UIFont systemFontOfSize:17 weight:UIFontWeightBold];
        _play.imageEdgeInsets=UIEdgeInsetsMake(0,-5,0,5);
        _jit=HomeButton(@"drift.home.jit",@"",nil,ink);_jit.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeading;
        _jit.titleLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightBold];
        _jit.contentEdgeInsets=UIEdgeInsetsMake(0,13,0,0);
        _dot=[UIView new];_dot.userInteractionEnabled=NO;_dot.layer.cornerRadius=3.5;[_jit addSubview:_dot];
        _runtime=HomeLabel(@"",12,UIFontWeightRegular,muted);
        _recentsCard=[UIView new];_recentsCard.layer.cornerRadius=23;_recentsCard.layer.cornerCurve=kCACornerCurveContinuous;
        _recentsTitle=HomeLabel(@"Recent instances",16,UIFontWeightBold,ink);
        _manage=HomeButton(@"drift.home.manage",@"Manage all",nil,DriftColor(DriftAccent,YES,YES));
        _manage.contentHorizontalAlignment=UIControlContentHorizontalAlignmentRight;
        _manage.titleLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightBold];
        _emptyLabel=HomeLabel(@"No other instances installed",13,UIFontWeightRegular,muted);
        for(UIView *v in @[_recentsTitle,_manage,_emptyLabel])[_recentsCard addSubview:v];
        for(UIView *v in @[_caption,_title,_subtitle,_selectorGlass,_play,_jit,_runtime,_recentsCard])[_scroll addSubview:v];
        NSArray *controls=@[_tools,_account,_selector,_play,_jit,_manage];
        for(NSUInteger i=0;i<controls.count;i++){UIControl *c=controls[i];c.tag=i;[c addTarget:self action:@selector(act:) forControlEvents:UIControlEventTouchUpInside];}
    }return self;
}
- (void)applyState:(DriftHomeState *)state{
    self.state=state;[self.selector applyProfile:state.selected];
    [self.play setTitle:state.launchTitle forState:UIControlStateNormal];self.play.enabled=state.launchEnabled;
    [self.jit setTitle:state.jitTitle forState:UIControlStateNormal];
    self.dot.backgroundColor=DriftColor(state.jitReady?DriftSuccess:DriftMuted,YES,YES);
    self.runtime.text=state.runtime;
    [self.account setImage:state.avatar?:DriftIcon(@"account",YES) forState:UIControlStateNormal];
    for(UIView *row in self.rows)[row removeFromSuperview];
    NSMutableArray *rows=[NSMutableArray array];for(DriftProfileSummary *p in state.recents){
        if(rows.count==3)break;
        DriftHomeRow *row=[DriftHomeRow new];[row applyProfile:p];row.tag=DriftHomeChooseRecent;
        [row addTarget:self action:@selector(act:) forControlEvents:UIControlEventTouchUpInside];
        [self.recentsCard addSubview:row];[rows addObject:row];
    }
    self.rows=rows;self.emptyLabel.hidden=rows.count>0;[self setNeedsLayout];
}
- (void)setDriftLayout:(DriftLayout)layout{
    _driftLayout=layout;DriftRect r=layout.content;
    self.frame=rect(r.x,r.y,r.w,r.h);[self setNeedsLayout];
}
- (void)layoutSubviews{
    [super layoutSubviews];
    DriftLayout l=self.driftLayout;
    CGFloat w=self.bounds.size.width,h=self.bounds.size.height;
    self.logo.frame=rect(0,9,26,26);self.brand.frame=rect(32,0,80,44);
    self.accountGlass.frame=rect(w-44,0,44,44);self.toolsGlass.frame=rect(w-94,0,44,44);
    self.account.frame=rect(0,0,44,44);self.tools.frame=rect(0,0,44,44);
    self.scroll.frame=rect(0,50,w,h-50);
    BOOL columns=l.landscape&&l.twoColumns, shortPortrait=!l.landscape&&l.shortDevice;
    CGFloat gap=columns?22:14, leftW=columns?(w-gap)*1.05/2.05:w,recentW=columns?w-gap-leftW:w;
    CGFloat rowH=l.landscape?58:64, recentPad=l.landscape?12:0;
    CGFloat cardH=44+MAX(1,self.rows.count)*rowH+(l.landscape?16:0);
    CGFloat selectH=shortPortrait?56:64, playH=l.landscape?52:54, launchGap=l.landscape?8:10;
    CGFloat titleH=shortPortrait?32:40, launchH=15+5+titleH+5+23+12+selectH+launchGap+playH+8+44;
    CGFloat fullH=self.scroll.bounds.size.height;
    CGFloat hero=(!l.landscape)?(shortPortrait?12:fmax(35,fmin(170,(h-660)*.75+125))):0;
    CGFloat y=columns?MAX(5,(fullH-launchH)/2):hero;
    self.caption.frame=rect(0,y,leftW,15);y+=20;
    self.title.font=[UIFont systemFontOfSize:shortPortrait?29:35 weight:UIFontWeightBold];
    self.title.frame=rect(0,y,leftW,titleH);y+=titleH+5;
    self.subtitle.frame=rect(0,y,leftW,23);y+=35;
    self.selectorGlass.frame=rect(0,y,leftW,selectH);self.selector.frame=rect(0,0,leftW,selectH);y+=selectH+launchGap;
    self.play.frame=rect(0,y,leftW,playH);y+=playH+8;
    CGFloat jitW=MIN(leftW*.62,MAX(100,[self.jit.titleLabel sizeThatFits:CGSizeMake(CGFLOAT_MAX,44)].width+16));
    self.jit.frame=rect(0,y,jitW,44);self.dot.frame=rect(0,18.5,7,7);self.runtime.frame=rect(jitW+8,y,leftW-jitW-8,44);y+=44;
    CGFloat recY=columns?MAX(5,(fullH-cardH)/2):y+gap;
    self.recentsCard.frame=rect(columns?leftW+gap:0,recY,recentW,cardH);
    self.recentsCard.backgroundColor=l.landscape?[DriftColor(DriftBackground,YES,YES) colorWithAlphaComponent:.9]:UIColor.clearColor;
    self.recentsTitle.frame=rect(recentPad,l.landscape?8:0,recentW-2*recentPad-90,44);
    self.manage.frame=rect(recentW-recentPad-88,l.landscape?8:0,88,44);
    CGFloat ry=44+(l.landscape?8:0);
    for(DriftHomeRow *row in self.rows){row.frame=rect(recentPad,ry,recentW-2*recentPad,rowH);ry+=rowH;}
    self.emptyLabel.frame=rect(recentPad,ry,recentW-2*recentPad,rowH);
    self.scroll.contentSize=CGSizeMake(w,MAX(fullH,MAX(y,recY+cardH)+10));
}
- (void)act:(UIControl *)sender{
    if(self.didAct)self.didAct((DriftHomeAction)sender.tag,[sender isKindOfClass:DriftHomeRow.class]?((DriftHomeRow *)sender).profileID:nil);
}
@end
