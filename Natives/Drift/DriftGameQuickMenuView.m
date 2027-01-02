#import "DriftGameQuickMenuView.h"
#import "DriftAppearance.h"

@interface DriftGameActionRow : UIButton
@property(nonatomic) UIImageView *glyph;
@property(nonatomic) UILabel *nameLabel,*valueLabel;
@end
@implementation DriftGameActionRow
- (BOOL)canBecomeFocused{return NO;}
- (void)layoutSubviews{
    [super layoutSubviews];CGFloat w=self.bounds.size.width;
    self.glyph.frame=CGRectMake(10,14,16,16);
    CGFloat value=MIN(78,MAX(18,[self.valueLabel sizeThatFits:CGSizeMake(85,20)].width+4));
    self.valueLabel.frame=CGRectMake(w-value-8,0,value,44);
    self.nameLabel.frame=CGRectMake(34,0,MAX(0,w-44-value),44);
}
@end
@interface DriftGameQuickMenuView ()
@property(nonatomic) UIVisualEffectView *glass;
@property(nonatomic) UILabel *heading,*subheading;
@property(nonatomic) UIButton *close;
@property(nonatomic) UIScrollView *scroll;
@property(nonatomic) UIView *content,*controlsPanel,*gamePanel;
@property(nonatomic) UILabel *controlsLabel,*gameLabel;
@property(nonatomic) NSMutableDictionary<NSNumber *,DriftGameActionRow *> *rows;
@end
@implementation DriftGameQuickMenuView
- (instancetype)initWithFrame:(CGRect)frame{
    if((self=[super initWithFrame:frame])){
        self.glass=DriftGlass(YES,YES,YES,24);
        self.glass.userInteractionEnabled=NO;[self addSubview:self.glass];
        self.heading=[self label:@"Air" size:20 weight:UIFontWeightBold color:DriftColor(DriftText,YES,NO)];
        self.subheading=[self label:@"Quick actions" size:13 weight:UIFontWeightMedium color:DriftColor(DriftMuted,YES,NO)];
        [self addSubview:self.heading];[self addSubview:self.subheading];
        self.close=[UIButton buttonWithType:UIButtonTypeSystem];[self.close setImage:[UIImage systemImageNamed:@"xmark"] forState:UIControlStateNormal];
        self.close.tintColor=DriftColor(DriftText,YES,NO);self.close.accessibilityLabel=@"Close quick actions";
        [self.close addTarget:self action:@selector(closeMenu) forControlEvents:UIControlEventTouchUpInside];[self addSubview:self.close];
        self.scroll=[UIScrollView new];self.scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;[self addSubview:self.scroll];
        self.content=[UIView new];[self.scroll addSubview:self.content];
        self.controlsLabel=[self label:@"Controls" size:12 weight:UIFontWeightSemibold color:DriftColor(DriftMuted,YES,NO)];
        self.gameLabel=[self label:@"Game" size:12 weight:UIFontWeightSemibold color:DriftColor(DriftMuted,YES,NO)];
        [self.content addSubview:self.controlsLabel];[self.content addSubview:self.gameLabel];
        self.controlsPanel=[self panel];self.gamePanel=[self panel];[self.content addSubview:self.controlsPanel];[self.content addSubview:self.gamePanel];
        self.rows=[NSMutableDictionary dictionary];
        NSArray *entries=@[@[@5,@"Touch HUD",@"gamecontroller"],@[@2,@"Edit layout",@"slider.horizontal.3"],@[@7,@"Keyboard",@"keyboard"],@[@6,@"Virtual mouse",@"cursorarrow"],@[@4,@"Performance",@"chart.line.uptrend.xyaxis"],@[@10,@"Game window",@"rectangle.inset.filled"],@[@8,@"Resolution",@"display"],@[@9,@"Game settings",@"gearshape"],@[@3,@"Multiplayer",@"globe"],@[@1,@"Logs",@"terminal"],@[@0,@"Force close",@"rectangle.portrait.and.arrow.right"]];
        for(NSArray *entry in entries){
            NSInteger action=[entry[0] integerValue];DriftGameActionRow *row=[[DriftGameActionRow alloc] initWithFrame:CGRectZero];
            row.tag=action;row.accessibilityLabel=entry[1];row.accessibilityIdentifier=[NSString stringWithFormat:@"drift.game.action.%ld",(long)action];
            row.glyph=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:entry[2]]];row.glyph.contentMode=UIViewContentModeScaleAspectFit;
            row.glyph.tintColor=DriftColor(action==0?DriftDanger:DriftAccent,YES,NO);[row addSubview:row.glyph];
            row.nameLabel=[self label:entry[1] size:13 weight:UIFontWeightSemibold color:DriftColor(action==0?DriftDanger:DriftText,YES,NO)];
            row.nameLabel.adjustsFontSizeToFitWidth=YES;row.nameLabel.minimumScaleFactor=.8;[row addSubview:row.nameLabel];
            row.valueLabel=[self label:@"›" size:11 weight:UIFontWeightMedium color:DriftColor(DriftMuted,YES,NO)];row.valueLabel.textAlignment=NSTextAlignmentRight;[row addSubview:row.valueLabel];
            [row addTarget:self action:@selector(selectRow:) forControlEvents:UIControlEventTouchUpInside];
            self.rows[@(action)]=row;
            UIView *panel=([@[@5,@2,@7,@6,@4] containsObject:@(action)])?self.controlsPanel:self.gamePanel;
            if(action==0){panel=self.content;row.layer.cornerRadius=12;row.backgroundColor=[DriftColor(DriftDanger,YES,NO) colorWithAlphaComponent:.13];}
            [panel addSubview:row];
        }
    }return self;
}
- (UILabel *)label:(NSString *)title size:(CGFloat)size weight:(UIFontWeight)weight color:(UIColor *)color{
    UILabel *l=[UILabel new];l.text=title;l.font=[UIFont systemFontOfSize:size weight:weight];l.textColor=color;l.userInteractionEnabled=NO;return l;
}
- (UIView *)panel{UIView *v=[UIView new];v.backgroundColor=[DriftColor(DriftSurface,YES,NO) colorWithAlphaComponent:.78];v.layer.cornerRadius=13;v.layer.borderWidth=1;v.layer.borderColor=DriftColor(DriftBorder,YES,NO).CGColor;return v;}
- (void)selectRow:(UIButton *)row{if(self.actionHandler)self.actionHandler(row.tag);}
- (void)closeMenu{if(self.closeHandler)self.closeHandler();}
- (void)updateValues:(NSDictionary<NSNumber *,NSString *> *)values{
    for(NSNumber *key in self.rows){DriftGameActionRow *row=self.rows[key];row.valueLabel.text=values[key]?:@"›";row.accessibilityValue=values[key];[row setNeedsLayout];}
}
- (void)layoutSubviews{
    [super layoutSubviews];CGFloat w=self.bounds.size.width,h=self.bounds.size.height;self.glass.frame=self.bounds;
    self.heading.frame=CGRectMake(16,10,45,36);self.subheading.frame=CGRectMake(64,10,MAX(0,w-108),36);self.close.frame=CGRectMake(w-48,4,44,44);
    self.scroll.frame=CGRectMake(12,49,MAX(0,w-24),MAX(0,h-57));
    CGFloat cw=self.scroll.bounds.size.width;BOOL wide=cw>=360;CGFloat col=wide?(cw-9)/2:cw;
    self.controlsLabel.frame=CGRectMake(3,0,col,20);
    self.controlsPanel.frame=CGRectMake(0,22,col,220);
    CGFloat gx=wide?col+9:0,gy=wide?0:250;
    self.gameLabel.frame=CGRectMake(gx+3,gy,col,20);self.gamePanel.frame=CGRectMake(gx,gy+22,col,220);
    NSArray *left=@[@5,@2,@7,@6,@4],*right=@[@10,@8,@9,@3,@1];
    for(NSUInteger i=0;i<5;i++){self.rows[left[i]].frame=CGRectMake(0,i*44,col,44);self.rows[right[i]].frame=CGRectMake(0,i*44,col,44);}
    CGFloat fy=gy+250;self.rows[@0].frame=CGRectMake(MAX(0,cw-160),fy,MIN(cw,160),44);
    self.content.frame=CGRectMake(0,0,cw,fy+44);self.scroll.contentSize=self.content.bounds.size;
}
@end
