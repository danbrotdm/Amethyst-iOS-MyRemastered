#import "DriftNavigationView.h"
#import "DriftAppearance.h"

@interface DriftNavigationItemView : UIControl
@property(nonatomic,strong) UIImageView *glyph;
@property(nonatomic,strong) UILabel *caption;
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
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w=CGRectGetWidth(self.bounds), h=CGRectGetHeight(self.bounds);
    const CGFloat icon=23, gap=2, labelHeight=14;
    CGFloat y=MAX(0,(h-icon-gap-labelHeight)/2);
    self.glyph.frame=CGRectMake((w-icon)/2,y,icon,icon);
    self.caption.frame=CGRectMake(1,y+icon+gap,MAX(0,w-2),labelHeight);
}
@end

@interface DriftNavigationView ()
@property(nonatomic,strong) NSArray<DriftNavigationItemView *> *items;
@property(nonatomic,strong) UIImageView *brand;
@property(nonatomic,strong) NSArray<NSString *> *iconNames;
@property(nonatomic) DriftLayout driftLayout;
@property(nonatomic) BOOL driftDark,driftLiquid;
@end

@implementation DriftNavigationView
- (instancetype)initWithTitles:(NSArray<NSString *> *)titles liquid:(BOOL)liquid dark:(BOOL)dark {
    NSParameterAssert(titles.count==5);
    if ((self=[super initWithEffect:DriftMaterial(liquid,dark,NO)])) {
        _driftDark=dark; _driftLiquid=liquid;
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
        item.glyph.image=DriftIcon(on?[name stringByAppendingString:@"-active"]:name,YES);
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
        self.effect=DriftMaterial(liquid,dark,NO);
        [self setSelectedIndex:self.selectedIndex];
    }
}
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
    self.brand.frame=CGRectMake((l.navigation.w-25)/2,9,25,25);
    for(DriftNavigationItemView *item in self.items){
        DriftRect r=DriftNavigationItem(l,(int)item.tag);
        item.frame=CGRectMake(r.x,r.y,r.w,r.h);
        item.layer.cornerRadius=l.landscape?18:26;
        item.caption.font=[UIFont systemFontOfSize:l.landscape?(l.shortDevice?9:9.6):(l.narrow?9.5:10.5) weight:UIFontWeightSemibold];
    }
}
- (void)tapped:(DriftNavigationItemView *)sender {
    if(self.didSelect) self.didSelect(sender.tag);
}
@end
