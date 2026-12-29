#import "DriftNavigationView.h"
#import "DriftAppearance.h"

@interface DriftNavigationItemView : UIControl
@property(nonatomic,strong) UIImageView *glyph;
@property(nonatomic,strong) UILabel *caption;
@property(nonatomic,strong) UIView *selectedMark;
@property(nonatomic) BOOL landscape;
@end
@implementation DriftNavigationItemView
- (instancetype)init {
    if ((self=[super initWithFrame:CGRectZero])) {
        self.isAccessibilityElement=YES;
        self.accessibilityTraits=UIAccessibilityTraitButton;
        self.layer.cornerCurve=kCACornerCurveContinuous;
        _glyph=[UIImageView new];
        _glyph.contentMode=UIViewContentModeScaleAspectFit;
        _glyph.userInteractionEnabled=NO;
        _caption=[UILabel new];
        _caption.textAlignment=NSTextAlignmentCenter;
        _caption.adjustsFontSizeToFitWidth=YES;
        _caption.minimumScaleFactor=0.7;
        _caption.numberOfLines=1;
        _caption.userInteractionEnabled=NO;
        [self addSubview:_glyph]; [self addSubview:_caption];
        _selectedMark=[UIView new];_selectedMark.layer.cornerRadius=1;_selectedMark.userInteractionEnabled=NO;[_selectedMark setHidden:YES];[self addSubview:_selectedMark];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w=CGRectGetWidth(self.bounds), h=CGRectGetHeight(self.bounds);
    const CGFloat icon=19, gap=3, labelHeight=13;
    CGFloat y=MAX(0,(h-icon-gap-labelHeight)/2);
    self.glyph.frame=CGRectMake((w-icon)/2,y,icon,icon);
    self.caption.frame=CGRectMake(1,y+icon+gap,MAX(0,w-2),labelHeight);
    self.selectedMark.frame=self.landscape?CGRectMake(3,MAX(0,(h-30)/2),2,18):CGRectMake((w-18)/2,h-3,18,2);
}
@end

@interface DriftNavigationView ()
@property(nonatomic,strong) NSArray<DriftNavigationItemView *> *items;
@property(nonatomic,strong) UIImageView *brand;
@property(nonatomic,strong) NSArray<NSString *> *iconNames;
@property(nonatomic) DriftLayout driftLayout;
@property(nonatomic) BOOL driftDark,driftLiquid;
@property(nonatomic) CGFloat contrastStrength;
@end

@implementation DriftNavigationView
- (instancetype)initWithTitles:(NSArray<NSString *> *)titles liquid:(BOOL)liquid dark:(BOOL)dark {
    NSParameterAssert(titles.count==5);
    if ((self=[super initWithEffect:DriftMaterial(liquid,dark,NO)])) {
        _driftDark=dark; _driftLiquid=liquid; _contrastStrength=-1;
        self.alpha=1;
        self.layer.cornerCurve=kCACornerCurveContinuous;
        self.clipsToBounds=YES;
        _iconNames=@[@"home",@"download",@"ai",@"instances",@"settings"];
        _brand=[[UIImageView alloc] initWithImage:DriftIcon(@"logo",YES)];
        _brand.contentMode=UIViewContentModeScaleAspectFit;
        _brand.isAccessibilityElement=NO;
        _brand.userInteractionEnabled=NO;
        [self.contentView addSubview:_brand];
        NSMutableArray *items=[NSMutableArray arrayWithCapacity:5];
        for (NSInteger i=0;i<5;i++) {
            DriftNavigationItemView *item=[DriftNavigationItemView new];
            item.tag=i;
            item.caption.text=titles[i];
            item.accessibilityLabel=titles[i];
            item.accessibilityIdentifier=[@"drift.nav." stringByAppendingString:_iconNames[i]];
            [item addTarget:self action:@selector(tapped:) forControlEvents:UIControlEventTouchUpInside];
            [self.contentView addSubview:item];
            [items addObject:item];
        }
        _items=items.copy;
        [self setSelectedIndex:0];
    }
    return self;
}
- (void)setSelectedIndex:(NSInteger)selectedIndex {
    if(selectedIndex<0 || selectedIndex>=5) return;
    _selectedIndex=selectedIndex;
    UIColor *normal=DriftColor(DriftMuted,self.driftDark,NO);
    UIColor *selected=DriftColor(DriftAccent,self.driftDark,NO);
    for(DriftNavigationItemView *item in self.items) {
        BOOL on=item.tag==selectedIndex;
        NSString *name=self.iconNames[item.tag];
        item.glyph.image=DriftIcon(name,YES);item.selectedMark.hidden=!on;item.selectedMark.backgroundColor=selected;
        item.glyph.tintColor=on?selected:normal;
        item.caption.textColor=on?DriftColor(DriftText,self.driftDark,NO):normal;
        item.backgroundColor=on?[selected colorWithAlphaComponent:0.16]:UIColor.clearColor;
        item.accessibilityTraits=UIAccessibilityTraitButton|(on?UIAccessibilityTraitSelected:0);
    }
    self.brand.tintColor=selected;
}
- (void)setLiquid:(BOOL)liquid dark:(BOOL)dark {
    if(self.driftLiquid!=liquid || self.driftDark!=dark){
        self.driftLiquid=liquid;self.driftDark=dark;
        DriftSetGlassContrast(self,liquid,dark,NO,self.contrastStrength);
        [self setSelectedIndex:self.selectedIndex];
    }
}
- (void)setBackdropContrast:(CGFloat)strength{if(fabs(self.contrastStrength-strength)<.025)return;self.contrastStrength=strength;DriftSetGlassContrast(self,self.driftLiquid,self.driftDark,NO,strength);}
- (void)setDriftLayout:(DriftLayout)layout {
    _driftLayout=layout;
    DriftRect r=layout.navigation;
    self.frame=CGRectMake(r.x,r.y,r.w,r.h);
    self.layer.cornerRadius=layout.landscape?28:32;
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    DriftLayout l=self.driftLayout;
    self.brand.hidden=!l.landscape||l.shortDevice;
    self.brand.frame=CGRectMake((l.navigation.w-19)/2,11,19,19);
    for(DriftNavigationItemView *item in self.items){
        DriftRect r=DriftNavigationItem(l,(int)item.tag);
        item.landscape=l.landscape;item.frame=CGRectMake(r.x,r.y,r.w,r.h);
        item.layer.cornerRadius=l.landscape?18:26;
        item.caption.font=[UIFont systemFontOfSize:l.narrow?9:9.2 weight:UIFontWeightSemibold];
    }
}
- (void)tapped:(DriftNavigationItemView *)sender {
    DriftSelectionFeedback();if(self.didSelect) self.didSelect(sender.tag);
}
@end
