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
        _nameLabel=HomeLabel(@"",14,UIFontWeightSemibold,ink);
        _metaLabel=HomeLabel(@"",11.5,UIFontWeightRegular,DriftColor(DriftMuted,YES,YES));
        _trail=HomeLabel(@"Select",12,UIFontWeightSemibold,DriftColor(DriftAccent,YES,YES));
        _trail.textAlignment=NSTextAlignmentRight;
        _chevron=[[UIImageView alloc] initWithImage:DriftActionGlyph(@"down",16)];_chevron.tintColor=ink;_chevron.contentMode=UIViewContentModeScaleAspectFit;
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
    CGFloat w=self.bounds.size.width,h=self.bounds.size.height,p=self.selector?12:0,icon=self.selector?40:37;
    CGFloat trailing=16,x=p+icon+11,wText=MAX(0,w-x-p-trailing-8);
    self.tile.frame=rect(p,(h-icon)/2,icon,icon);
    self.nameLabel.frame=rect(x,(h-36)/2,wText,19);
    self.metaLabel.frame=rect(x,(h-36)/2+21,wText,15);
    self.trail.hidden=YES;self.chevron.hidden=NO;self.chevron.image=DriftActionGlyph(self.selector?@"down":@"chevron",self.selector?16:13);
    CGFloat chevronSize=self.selector?16:13;self.chevron.frame=rect(w-p-chevronSize,(h-chevronSize)/2,chevronSize,chevronSize);
    self.trail.frame=rect(w-p-44,(h-20)/2,44,20);
}
@end

@interface DriftHomeView ()
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic,strong) UIImageView *logo;
@property(nonatomic,strong) UILabel *brand,*caption,*title,*subtitle,*runtime,*recentsTitle,*emptyLabel;
@property(nonatomic,strong) UIVisualEffectView *toolsGlass,*accountGlass,*selectorGlass;
@property(nonatomic,strong) UIButton *tools,*account,*play,*jit,*manage;
@property(nonatomic,strong) UIView *dot,*recentsCard,*captionMark,*statusDivider;
@property(nonatomic,strong) CAGradientLayer *playHighlight;
@property(nonatomic,strong) DriftHomeRow *selector;
@property(nonatomic,strong) NSArray<DriftHomeRow *> *rows;
@property(nonatomic,strong) DriftHomeState *state;
@property(nonatomic) DriftLayout driftLayout;
@property(nonatomic) BOOL liquid;
@property(nonatomic) CGFloat contrastStrength;
@end

@implementation DriftHomeView
- (instancetype)initWithLiquid:(BOOL)liquid{
    if((self=[super initWithFrame:CGRectZero])){
        _liquid=liquid;_contrastStrength=-1;
        UIColor *ink=DriftColor(DriftText,YES,YES),*muted=DriftColor(DriftMuted,YES,YES);
        _logo=[[UIImageView alloc] initWithImage:DriftIcon(@"logo",YES)];_logo.tintColor=ink;_logo.contentMode=UIViewContentModeScaleAspectFit;
        _brand=HomeLabel(@"air",27,UIFontWeightBold,ink);_brand.accessibilityIdentifier=@"drift.home.brand";
        _toolsGlass=DriftGlass(liquid,YES,YES,22);_accountGlass=DriftGlass(liquid,YES,YES,22);
        _tools=HomeButton(@"drift.home.tools",nil,DriftActionGlyph(@"more",19),ink);_tools.accessibilityLabel=@"Launcher tools";
        _account=HomeButton(@"drift.home.account",nil,DriftActionGlyph(@"account",19),ink);_account.accessibilityLabel=@"Accounts";
        [_toolsGlass.contentView addSubview:_tools];[_accountGlass.contentView addSubview:_account];
        for(UIView *v in @[_logo,_brand,_toolsGlass,_accountGlass])[self addSubview:v];
        _scroll=[DriftHintScrollView new];_scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
        _scroll.alwaysBounceVertical=NO;[self addSubview:_scroll];
        _caption=HomeLabel(@"SELECTED INSTANCE",10,UIFontWeightBold,DriftColor(DriftAccent,YES,YES));
        _captionMark=[UIView new];_captionMark.userInteractionEnabled=NO;_captionMark.backgroundColor=DriftColor(DriftAccent,YES,YES);_captionMark.layer.cornerRadius=2;
        _title=HomeLabel(@"Minecraft",35,UIFontWeightBold,ink);
        _subtitle=HomeLabel(@"Java Edition",16,UIFontWeightRegular,muted);
        _selectorGlass=DriftGlass(liquid,YES,YES,23);
        _selector=[DriftHomeRow new];_selector.selector=YES;_selector.accessibilityIdentifier=@"drift.home.selector";
        [_selectorGlass.contentView addSubview:_selector];
        _play=HomeButton(@"drift.home.play",@"Play",DriftActionGlyph(@"play",18),DriftColor(DriftPrimaryInk,YES,YES));
        DriftStylePrimary(_play,YES,YES);
        _playHighlight=[CAGradientLayer layer];_playHighlight.colors=@[(id)[UIColor.whiteColor colorWithAlphaComponent:.28].CGColor,(id)UIColor.clearColor.CGColor,(id)[UIColor.blackColor colorWithAlphaComponent:.035].CGColor];_playHighlight.locations=@[@0,@.52,@1];[_play.layer insertSublayer:_playHighlight atIndex:0];_play.clipsToBounds=YES;
        _play.layer.cornerRadius=26;_play.layer.cornerCurve=kCACornerCurveContinuous;
        _play.titleLabel.font=[UIFont systemFontOfSize:17 weight:UIFontWeightBold];
        _play.imageEdgeInsets=UIEdgeInsetsMake(0,-5,0,5);
        _jit=HomeButton(@"drift.home.jit",@"",nil,ink);_jit.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeading;
        _jit.titleLabel.font=[UIFont systemFontOfSize:11.5 weight:UIFontWeightSemibold];
        _jit.contentEdgeInsets=UIEdgeInsetsMake(0,13,0,0);
        _dot=[UIView new];_dot.userInteractionEnabled=NO;_dot.layer.cornerRadius=3.5;[_jit addSubview:_dot];
        _runtime=HomeLabel(@"",11.5,UIFontWeightRegular,muted);_runtime.accessibilityIdentifier=@"drift.home.runtime";
        _statusDivider=[UIView new];_statusDivider.accessibilityIdentifier=@"drift.home.status-divider";_statusDivider.backgroundColor=[muted colorWithAlphaComponent:.45];_statusDivider.userInteractionEnabled=NO;
        _recentsCard=[UIView new];_recentsCard.accessibilityIdentifier=@"drift.home.recents";_recentsCard.layer.cornerRadius=23;_recentsCard.layer.cornerCurve=kCACornerCurveContinuous;
        _recentsTitle=HomeLabel(@"Recent instances",15,UIFontWeightBold,ink);
        _manage=HomeButton(@"drift.home.manage",@"Manage all",nil,DriftColor(DriftAccent,YES,YES));
        _manage.contentHorizontalAlignment=UIControlContentHorizontalAlignmentRight;
        _manage.titleLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightBold];
        _emptyLabel=HomeLabel(@"No other instances installed",13,UIFontWeightRegular,muted);
        for(UIView *v in @[_recentsTitle,_manage,_emptyLabel])[_recentsCard addSubview:v];
        for(UIView *v in @[_captionMark,_caption,_title,_subtitle,_selectorGlass,_play,_jit,_statusDivider,_runtime,_recentsCard])[_scroll addSubview:v];
        NSArray *controls=@[_tools,_account,_selector,_play,_jit,_manage];
        for(NSUInteger i=0;i<controls.count;i++){UIControl *c=controls[i];c.tag=i;[c addTarget:self action:@selector(act:) forControlEvents:UIControlEventTouchUpInside];}
    }return self;
}
- (void)applyState:(DriftHomeState *)state{
    self.state=state;[self.selector applyProfile:state.selected];
    [self.play setTitle:state.launchTitle forState:UIControlStateNormal];self.play.enabled=state.launchEnabled;
    [self.jit setTitle:state.jitTitle forState:UIControlStateNormal];
    self.dot.backgroundColor=DriftColor(state.jitReady?DriftSuccess:DriftMuted,YES,YES);
    [self.jit setTitleColor:DriftColor(state.jitReady?DriftSuccess:DriftMuted,YES,YES) forState:UIControlStateNormal];
    self.runtime.text=state.runtime;
    UIImage *avatar=state.avatar;
    if(avatar){UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(30,30)];avatar=[renderer imageWithActions:^(UIGraphicsImageRendererContext *context){[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(0,0,30,30)] addClip];[state.avatar drawInRect:CGRectMake(0,0,30,30)];}];}
    [self.account setImage:avatar?:DriftActionGlyph(@"account",19) forState:UIControlStateNormal];
    for(UIView *row in self.rows)[row removeFromSuperview];
    NSMutableArray *rows=[NSMutableArray array];for(DriftProfileSummary *p in state.recents){
        if(rows.count==3)break;
        DriftHomeRow *row=[DriftHomeRow new];[row applyProfile:p];row.tag=DriftHomeChooseRecent;
        [row addTarget:self action:@selector(act:) forControlEvents:UIControlEventTouchUpInside];
        [self.recentsCard addSubview:row];[rows addObject:row];
    }
    self.rows=rows;self.emptyLabel.hidden=rows.count>0;[self setNeedsLayout];
}
- (void)setBackdropContrast:(CGFloat)strength{if(fabs(self.contrastStrength-strength)<.025)return;self.contrastStrength=strength;for(UIVisualEffectView*v in @[self.toolsGlass,self.accountGlass,self.selectorGlass])DriftSetGlassContrast(v,self.liquid,YES,YES,strength);}
- (void)setDriftLayout:(DriftLayout)layout{
    _driftLayout=layout;DriftRect r=layout.content;
    self.frame=rect(r.x,r.y,r.w,r.h);[self setNeedsLayout];
}
- (void)layoutSubviews{
    [super layoutSubviews];
    DriftLayout l=self.driftLayout;
    CGFloat w=self.bounds.size.width,h=self.bounds.size.height;
    self.logo.hidden=l.landscape;self.brand.hidden=l.landscape;
    self.logo.frame=rect(2,11,22,22);self.brand.frame=rect(30,0,80,44);
    self.accountGlass.frame=rect(w-44,0,44,44);self.toolsGlass.frame=rect(w-96,0,44,44);
    self.account.frame=rect(0,0,44,44);self.tools.frame=rect(0,0,44,44);
    self.scroll.frame=rect(0,l.landscape?0:50,w,h-(l.landscape?0:50));
    for(UIView *header in @[self.logo,self.brand,self.toolsGlass,self.accountGlass])[self bringSubviewToFront:header];
    BOOL columns=l.landscape&&l.twoColumns, shortPortrait=!l.landscape&&l.shortDevice;
    CGFloat gap=columns?20:14, leftW=columns?(w-gap)/2:w,recentW=columns?w-gap-leftW:w;
    CGFloat rowH=58,recentPad=12;
    CGFloat cardH=42+MAX(1,self.rows.count)*rowH+8;
    CGFloat selectH=shortPortrait?56:64,playH=shortPortrait?48:54,launchGap=9;
    CGFloat titleH=shortPortrait?32:40;
    CGFloat fullH=self.scroll.bounds.size.height;
    CGFloat hero=shortPortrait?12:fmax(35,fmin(170,(h-660)*.75+125));
    CGFloat y=l.landscape?(columns?38:52):hero;
    self.captionMark.frame=rect(0,y+1,4,12);self.caption.frame=rect(10,y,leftW-10,15);y+=20;
    self.title.font=[UIFont systemFontOfSize:shortPortrait?29:36 weight:UIFontWeightBold];
    self.title.frame=rect(0,y,leftW,titleH);y+=titleH+4;
    self.subtitle.frame=rect(0,y,leftW,22);y+=32;
    CGFloat selectorY=y;
    self.selectorGlass.frame=rect(0,y,leftW,selectH);self.selector.frame=rect(0,0,leftW,selectH);y+=selectH+launchGap;
    self.play.frame=rect(0,y,leftW,playH);self.play.layer.cornerRadius=playH/2;self.playHighlight.frame=self.play.bounds;y+=playH+2;
    CGFloat jitW=MIN(MAX(44,leftW-94),MAX(44,[self.jit.titleLabel sizeThatFits:CGSizeMake(CGFLOAT_MAX,44)].width+16));
    self.jit.frame=rect(12,y,jitW,44);self.dot.frame=rect(0,19,6,6);
    CGFloat dividerX=12+jitW+7;self.statusDivider.frame=rect(dividerX,y+16,1,12);
    self.runtime.frame=rect(dividerX+10,y,leftW-dividerX-10,44);y+=44;
    CGFloat recY=columns?selectorY:y+gap;
    self.recentsCard.frame=rect(columns?leftW+gap:0,recY,recentW,cardH);
    self.recentsCard.backgroundColor=[DriftColor(DriftBackground,YES,YES) colorWithAlphaComponent:.91];
    self.recentsCard.layer.borderWidth=1;self.recentsCard.layer.borderColor=[DriftColor(DriftBorder,YES,YES) colorWithAlphaComponent:.65].CGColor;
    self.recentsTitle.frame=rect(recentPad,4,recentW-2*recentPad-90,38);
    self.manage.frame=rect(recentW-recentPad-88,0,88,44);
    CGFloat ry=42;
    for(DriftHomeRow *row in self.rows){row.frame=rect(recentPad,ry,recentW-2*recentPad,rowH);ry+=rowH;}
    self.emptyLabel.frame=rect(recentPad,ry,recentW-2*recentPad,rowH);
    self.scroll.contentSize=CGSizeMake(w,MAX(fullH,MAX(y,recY+cardH)+10));
}
- (void)act:(UIControl *)sender{
    DriftSelectionFeedback();if(self.didAct)self.didAct((DriftHomeAction)sender.tag,[sender isKindOfClass:DriftHomeRow.class]?((DriftHomeRow *)sender).profileID:nil);
}
@end
