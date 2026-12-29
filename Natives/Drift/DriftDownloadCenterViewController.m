#import "DriftDownloadCenterViewController.h"
#import "DriftAppearance.h"

@implementation DriftDownloadRecord
- (instancetype)init {
    if((self=[super init])){_identifier=@"";_name=@"";_status=@"";_detail=@"";_source=@"";_stages=@[];_progress=-1;}
    return self;
}
@end

typedef NS_ENUM(NSInteger,DriftDownloadPage){DriftDownloadCenter,DriftDownloadHistory,DriftDownloadDetail,DriftDownloadQueue};

static UILabel *Label(NSString *text, CGFloat size, UIFontWeight weight, UIColor *color){
    UILabel *l=[UILabel new];l.text=text;l.font=[UIFont systemFontOfSize:size weight:weight];l.textColor=color;l.numberOfLines=0;return l;
}
static UIButton *Button(NSString *title,UIColor *ink){
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:ink forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    [b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;return b;
}
static UIStackView *Stack(NSArray<UIView *> *views, UILayoutConstraintAxis axis,CGFloat spacing){
    UIStackView *s=[[UIStackView alloc]initWithArrangedSubviews:views];s.axis=axis;s.spacing=spacing;s.alignment=axis==UILayoutConstraintAxisVertical?UIStackViewAlignmentFill:UIStackViewAlignmentCenter;return s;
}
static NSString *Nonempty(NSString *value,NSString *fallback){return value.length?value:fallback;}

@interface DriftDownloadRow:UIControl
@property(nonatomic,strong) UIImageView *icon;
@property(nonatomic,strong) UILabel *nameLabel,*subtitle,*trailing;
@property(nonatomic,strong) DriftDownloadRecord *record;
@property(nonatomic) BOOL history;
@property(nonatomic,strong) UIStackView *row;
- (instancetype)initWithRecord:(DriftDownloadRecord *)record dark:(BOOL)dark history:(BOOL)history;
@end

@implementation DriftDownloadRow
- (instancetype)initWithRecord:(DriftDownloadRecord *)r dark:(BOOL)dark history:(BOOL)history {
    if((self=[super initWithFrame:CGRectZero])){
        _record=r;_history=history;self.isAccessibilityElement=YES;self.accessibilityTraits=UIAccessibilityTraitButton;
        self.accessibilityLabel=[NSString stringWithFormat:@"%@, %@",r.name,r.status];
        UIColor *ink=DriftColor(DriftText,dark,NO),*muted=DriftColor(DriftMuted,dark,NO);
        NSString *iconName=r.successful?@"checkmark":(r.errorMessage.length?@"exclamationmark.triangle":@"arrow.down");
        _icon=[[UIImageView alloc]initWithImage:[UIImage systemImageNamed:iconName]];
        _icon.contentMode=UIViewContentModeCenter;_icon.tintColor=r.successful?DriftColor(DriftSuccess,dark,NO):ink;
        _icon.backgroundColor=DriftColor(DriftRaisedSurface,dark,NO);_icon.layer.cornerRadius=11;
        [_icon.widthAnchor constraintEqualToConstant:36].active=YES;[_icon.heightAnchor constraintEqualToConstant:36].active=YES;
        _nameLabel=Label(Nonempty(r.name,NSLocalizedString(@"Download",nil)),15,UIFontWeightSemibold,ink);_nameLabel.numberOfLines=2;
        _subtitle=Label(Nonempty(r.status,NSLocalizedString(@"Unknown status",nil)),12,UIFontWeightRegular,muted);_subtitle.numberOfLines=2;
        UIStackView *copy=Stack(@[_nameLabel,_subtitle],UILayoutConstraintAxisVertical,2);
        _trailing=Label(r.active&&r.progress>=0?[NSString stringWithFormat:@"%.0f%%",r.progress*100]:@"›",13,UIFontWeightSemibold,muted);
        _trailing.textAlignment=NSTextAlignmentRight;_trailing.numberOfLines=1;
        [_trailing setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        _row=Stack(@[_icon,copy,_trailing],UILayoutConstraintAxisHorizontal,10);_row.userInteractionEnabled=NO;_row.translatesAutoresizingMaskIntoConstraints=NO;
        [self addSubview:_row];[NSLayoutConstraint activateConstraints:@[[_row.topAnchor constraintEqualToAnchor:self.topAnchor constant:8],[_row.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-8],[_row.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:12],[_row.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-12],[self.heightAnchor constraintGreaterThanOrEqualToConstant:58]]];
        if(history){self.backgroundColor=DriftColor(DriftSurface,dark,NO);self.layer.cornerRadius=20;self.layer.cornerCurve=kCACornerCurveContinuous;self.layer.borderWidth=1;self.layer.borderColor=DriftColor(DriftBorder,dark,NO).CGColor;self.accessibilityIdentifier=@"drift.download.history-pill";}
        else self.accessibilityIdentifier=@"drift.download.transfer";
    }return self;
}
@end

// V12 uses side-by-side meter/actions on wide screens and a vertical
// stack on compact screens. The same views survive rotation.
@interface DriftTransferBottom : UIStackView
@property(nonatomic,strong) UIStackView *controls;
@property(nonatomic,copy) NSArray<NSLayoutConstraint *> *wideWidths;
- (void)adaptToWidth:(CGFloat)width;
@end
@implementation DriftTransferBottom
- (void)adaptToWidth:(CGFloat)width{
    BOOL wide=width>=600;
    UILayoutConstraintAxis axis=wide?UILayoutConstraintAxisHorizontal:UILayoutConstraintAxisVertical;
    if(self.axis==axis)return;
    self.axis=axis;self.alignment=wide?UIStackViewAlignmentCenter:UIStackViewAlignmentFill;self.spacing=wide?14:8;
    for(UIView *button in self.controls.arrangedSubviews)
        [button setContentHuggingPriority:wide?UILayoutPriorityDefaultHigh+1:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    if(wide)[NSLayoutConstraint activateConstraints:self.wideWidths];else [NSLayoutConstraint deactivateConstraints:self.wideWidths];
}
@end

@interface DriftDownloadCenterViewController ()
@property(nonatomic) BOOL dark;
@property(nonatomic) CGFloat driftContentWidth;
@property(nonatomic) DriftDownloadPage page,detailReturnPage;
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic,strong) UIStackView *stack;
@property(nonatomic,strong) UILabel *heading;
@property(nonatomic,strong) UIButton *back;
@property(nonatomic,copy) NSArray<DriftDownloadRecord *> *transfers,*history;
@property(nonatomic,strong,nullable) DriftDownloadRecord *detail;
@property(nonatomic) BOOL detailIsTransfer;
@end

@implementation DriftDownloadCenterViewController
- (instancetype)initWithDark:(BOOL)dark{
    if((self=[super initWithNibName:nil bundle:nil])){_dark=dark;_transfers=@[];_history=@[];}return self;
}
- (void)viewDidLoad{
    [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;
    self.heading=Label(NSLocalizedString(@"Download center",nil),25,UIFontWeightBold,DriftColor(DriftText,self.dark,NO));
    self.back=Button(NSLocalizedString(@"Back",nil),DriftColor(DriftAccent,self.dark,NO));[self.back addTarget:self action:@selector(goBack) forControlEvents:UIControlEventTouchUpInside];self.back.accessibilityIdentifier=@"drift.download.back";
    [self.back.widthAnchor constraintGreaterThanOrEqualToConstant:52].active=YES;
    UIStackView *header=Stack(@[self.back,self.heading],UILayoutConstraintAxisHorizontal,10);
    header.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:header];
    self.scroll=[DriftHintScrollView new];self.scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;self.scroll.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:self.scroll];
    self.stack=Stack(@[],UILayoutConstraintAxisVertical,8);self.stack.translatesAutoresizingMaskIntoConstraints=NO;[self.scroll addSubview:self.stack];
    [NSLayoutConstraint activateConstraints:@[[header.topAnchor constraintEqualToAnchor:self.view.topAnchor],[header.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[header.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[self.scroll.topAnchor constraintEqualToAnchor:header.bottomAnchor constant:12],[self.scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[self.scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[self.scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[self.stack.topAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.topAnchor],[self.stack.bottomAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.bottomAnchor constant:-12],[self.stack.leadingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.leadingAnchor],[self.stack.trailingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.trailingAnchor],[self.stack.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor]]];
    [self render];
}
- (void)applyTransfers:(NSArray<DriftDownloadRecord *> *)transfers history:(NSArray<DriftDownloadRecord *> *)history{
    self.transfers=[transfers copy];self.history=[history copy];
    if(self.page==DriftDownloadDetail&&self.detailIsTransfer){
        DriftDownloadRecord *updated=nil;for(DriftDownloadRecord *r in self.transfers)if([r.identifier isEqualToString:self.detail.identifier]){updated=r;break;}
        if(updated)self.detail=updated;else{self.detail=nil;self.page=self.detailReturnPage;}
    }
    if(self.isViewLoaded)[self render];
}
- (void)setDriftContentWidth:(CGFloat)width{
    if(fabs(_driftContentWidth-width)<.5)return;
    _driftContentWidth=width;
    for(UIView *v in self.stack.arrangedSubviews)if([v isKindOfClass:UIStackView.class]){
        for(UIView *child in ((UIStackView *)v).arrangedSubviews)if([child isKindOfClass:DriftTransferBottom.class])
            [(DriftTransferBottom *)child adaptToWidth:width];
    }
    [self.viewIfLoaded setNeedsLayout];
}
- (void)addSection:(NSString *)title action:(BOOL)historyAction{
    [self addSection:title buttonTitle:historyAction?NSLocalizedString(@"View all",nil):nil selector:@selector(showHistory)];
}
- (void)addSection:(NSString *)title buttonTitle:(NSString *)buttonTitle selector:(SEL)selector{
    UILabel *l=Label(title,16,UIFontWeightBold,DriftColor(DriftText,self.dark,NO));
    if(buttonTitle.length){
        UIButton *b=Button(buttonTitle,DriftColor(DriftAccent,self.dark,NO));[b addTarget:self action:selector forControlEvents:UIControlEventTouchUpInside];
        [b setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [b setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [l setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
        [self.stack addArrangedSubview:Stack(@[l,b],UILayoutConstraintAxisHorizontal,8)];
    }else [self.stack addArrangedSubview:l];
}
- (void)addRecord:(DriftDownloadRecord *)record history:(BOOL)history{
    [self addRecord:record history:history fromHistory:history];
}
- (void)addRecord:(DriftDownloadRecord *)record history:(BOOL)history fromHistory:(BOOL)fromHistory{
    DriftDownloadRow *row=[[DriftDownloadRow alloc]initWithRecord:record dark:self.dark history:history];
    row.history=fromHistory;
    [row addTarget:self action:@selector(showRecord:) forControlEvents:UIControlEventTouchUpInside];
    if(history){[self.stack addArrangedSubview:row];return;}
    NSMutableArray<UIView *> *contents=[NSMutableArray arrayWithObject:row],*meterViews=[NSMutableArray array];
    UIColor *muted=DriftColor(DriftMuted,self.dark,NO);
    if(record.progress>=0&&record.active){UIProgressView *meter=[UIProgressView new];meter.progress=MAX(0,MIN(1,record.progress));meter.progressTintColor=DriftColor(DriftAccent,self.dark,NO);[meter.heightAnchor constraintEqualToConstant:6].active=YES;[meterViews addObject:meter];}
    else if(record.active&&record.progress<0){UIActivityIndicatorView *spinner=[[UIActivityIndicatorView alloc]initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];[spinner startAnimating];[meterViews addObject:spinner];}
    if(record.detail.length){UILabel *detail=Label(record.detail,12,UIFontWeightRegular,muted);detail.accessibilityIdentifier=@"drift.download.progress-description";[meterViews addObject:detail];}
    UIStackView *controls=[self controlsForRecord:record];
    if(meterViews.count&&controls){
        UIStackView *meter=Stack(meterViews,UILayoutConstraintAxisVertical,6);
        DriftTransferBottom *bottom=[[DriftTransferBottom alloc]initWithArrangedSubviews:@[meter,controls]];
        bottom.axis=UILayoutConstraintAxisVertical;bottom.alignment=UIStackViewAlignmentFill;bottom.spacing=8;bottom.controls=controls;
        NSMutableArray *widths=[NSMutableArray array];for(UIView *b in controls.arrangedSubviews)[widths addObject:[b.widthAnchor constraintGreaterThanOrEqualToConstant:92]];bottom.wideWidths=widths;
        [bottom adaptToWidth:self.driftContentWidth>0?self.driftContentWidth:self.view.bounds.size.width];[contents addObject:bottom];
    }else{
        if(meterViews.count)[contents addObject:Stack(meterViews,UILayoutConstraintAxisVertical,6)];
        if(controls)[contents addObject:controls];
    }
    UIStackView *card=Stack(contents,UILayoutConstraintAxisVertical,8);card.layoutMarginsRelativeArrangement=YES;card.layoutMargins=UIEdgeInsetsMake(4,8,10,8);card.backgroundColor=DriftColor(DriftSurface,self.dark,NO);card.layer.cornerCurve=kCACornerCurveContinuous;card.layer.cornerRadius=22;card.layer.borderWidth=1;card.layer.borderColor=DriftColor(DriftBorder,self.dark,NO).CGColor;
    card.accessibilityIdentifier=@"drift.download.transfer-card";[self.stack addArrangedSubview:card];
}
- (UIStackView *)controlsForRecord:(DriftDownloadRecord *)record{
    NSMutableArray *controls=[NSMutableArray array];
    if(record.canPause)[controls addObject:[self actionButton:NSLocalizedString(@"Pause",nil) action:DriftTransferPause record:record]];
    if(record.canResume)[controls addObject:[self actionButton:NSLocalizedString(@"Resume",nil) action:DriftTransferResume record:record]];
    if(record.canRetry)[controls addObject:[self actionButton:NSLocalizedString(@"Retry",nil) action:DriftTransferRetry record:record]];
    if(record.canCancel)[controls addObject:[self actionButton:NSLocalizedString(@"Cancel",nil) action:DriftTransferCancel record:record]];
    if(record.canRemove)[controls addObject:[self actionButton:NSLocalizedString(@"Remove record",nil) action:DriftTransferRemove record:record]];
    if(!controls.count)return nil;
    UIStackView *s=Stack(controls,UILayoutConstraintAxisHorizontal,8);s.distribution=UIStackViewDistributionFillEqually;return s;
}
- (UIButton *)actionButton:(NSString *)title action:(DriftTransferAction)action record:(DriftDownloadRecord *)record{
    UIColor *ink=DriftColor((action==DriftTransferCancel||action==DriftTransferRemove)?DriftDanger:DriftAccent,self.dark,NO);
    UIButton *button=Button(title,ink);button.layer.cornerRadius=16;button.layer.cornerCurve=kCACornerCurveContinuous;button.layer.borderWidth=1;button.layer.borderColor=DriftColor(DriftBorder,self.dark,NO).CGColor;
    __weak typeof(self) weakSelf=self; NSString *identifier=record.identifier.copy;
    [button addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){[weakSelf performAction:action identifier:identifier name:record.name];}] forControlEvents:UIControlEventTouchUpInside];
    return button;
}
- (void)performAction:(DriftTransferAction)action identifier:(NSString *)identifier name:(NSString *)name{
    if(action!=DriftTransferCancel&&action!=DriftTransferRemove){if(self.didAct)self.didAct(action,identifier);return;}
    BOOL remove=action==DriftTransferRemove;
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:remove?NSLocalizedString(@"Remove transfer record?",nil):NSLocalizedString(@"Cancel download?",nil) message:name preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Keep",nil) style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf=self;
    [alert addAction:[UIAlertAction actionWithTitle:(remove?NSLocalizedString(@"Remove record",nil):NSLocalizedString(@"Cancel download",nil)) style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *a){if(weakSelf.didAct)weakSelf.didAct(action,identifier);}]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)render{
    CGFloat oldY=self.scroll.contentOffset.y;
    for(UIView *v in self.stack.arrangedSubviews.copy){[self.stack removeArrangedSubview:v];[v removeFromSuperview];}
    self.heading.text=self.page==DriftDownloadHistory?NSLocalizedString(@"Download history",nil):self.page==DriftDownloadDetail?NSLocalizedString(@"Download task",nil):self.page==DriftDownloadQueue?NSLocalizedString(@"All transfers",nil):NSLocalizedString(@"Download center",nil);
    if(self.page==DriftDownloadDetail&&self.detail){
        DriftDownloadRecord *r=self.detail;[self addRecord:r history:NO];
        if(r.source.length)[self.stack addArrangedSubview:Label(r.source,12,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO))];
        if(r.errorMessage.length)[self.stack addArrangedSubview:Label(r.errorMessage,13,UIFontWeightRegular,DriftColor(DriftDanger,self.dark,NO))];
        if(r.stages.count){[self addSection:NSLocalizedString(@"Stages",nil) action:NO];for(NSString *stage in r.stages)[self.stack addArrangedSubview:Label(stage,13,UIFontWeightRegular,DriftColor(DriftText,self.dark,NO))];}
    }else if(self.page==DriftDownloadHistory){
        if(!self.history.count)[self.stack addArrangedSubview:Label(NSLocalizedString(@"No completed downloads",nil),14,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO))];
        for(DriftDownloadRecord *r in self.history)[self addRecord:r history:YES];
    }else if(self.page==DriftDownloadQueue){
        if(!self.transfers.count)[self.stack addArrangedSubview:Label(NSLocalizedString(@"No transfers",nil),14,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO))];
        for(DriftDownloadRecord *r in self.transfers)[self addRecord:r history:NO];
    }else{
        DriftDownloadRecord *summary=nil;
        for(DriftDownloadRecord *r in self.transfers)if(r.active){summary=r;break;}
        if(!summary)summary=self.transfers.firstObject;
        BOOL fromHistory=summary==nil;
        if(fromHistory)summary=self.history.firstObject;
        [self addSection:summary.active?NSLocalizedString(@"Current transfer",nil):NSLocalizedString(@"Last transfer",nil) buttonTitle:self.transfers.count>1?NSLocalizedString(@"All transfers",nil):nil selector:@selector(showQueue)];
        if(summary)[self addRecord:summary history:NO fromHistory:fromHistory];
        else [self.stack addArrangedSubview:Label(NSLocalizedString(@"No active transfers",nil),14,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO))];
        [self addSection:NSLocalizedString(@"Recent downloads",nil) action:YES];
        NSUInteger count=0;
        for(DriftDownloadRecord *r in self.history){
            if(summary.identifier.length&&[r.identifier isEqualToString:summary.identifier])continue;
            if(fromHistory&&r==summary)continue;
            [self addRecord:r history:YES];if(++count==2)break;
        }
        if(!count)[self.stack addArrangedSubview:Label(NSLocalizedString(@"No other downloads",nil),14,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO))];
    }
    [self.view layoutIfNeeded];
    self.scroll.contentOffset=CGPointMake(0,MIN(oldY,MAX(0,self.scroll.contentSize.height-self.scroll.bounds.size.height)));
}
- (void)showQueue{self.page=DriftDownloadQueue;self.scroll.contentOffset=CGPointZero;[self render];}
- (void)showHistory{self.page=DriftDownloadHistory;self.scroll.contentOffset=CGPointZero;[self render];}
- (BOOL)showTransferIdentifier:(NSString *)identifier{
    [self loadViewIfNeeded];for(DriftDownloadRecord *record in self.transfers)if([record.identifier isEqual:identifier]){if(self.page!=DriftDownloadDetail)self.detailReturnPage=self.page;self.detail=record;self.detailIsTransfer=YES;self.page=DriftDownloadDetail;self.scroll.contentOffset=CGPointZero;[self render];return YES;}return NO;
}
- (void)showRecord:(DriftDownloadRow *)row{if(self.page==DriftDownloadDetail)return;self.detailReturnPage=self.page;self.detail=row.record;self.detailIsTransfer=!row.history;self.page=DriftDownloadDetail;self.scroll.contentOffset=CGPointZero;[self render];}
- (void)goBack{
    if(self.page==DriftDownloadDetail){self.page=self.detailReturnPage;self.detail=nil;}
    else if(self.page==DriftDownloadHistory||self.page==DriftDownloadQueue)self.page=DriftDownloadCenter;
    else{if(self.didRequestBack)self.didRequestBack();return;}
    self.scroll.contentOffset=CGPointZero;[self render];
}
@end
