#import "DriftLaunchProgressViewController.h"
#import "DriftAppearance.h"
#include <math.h>
static UILabel *LPLabel(NSString *text,CGFloat size,UIFontWeight weight,UIColor *color){UILabel *l=[UILabel new];l.text=text;l.font=[UIFont systemFontOfSize:size weight:weight];l.textColor=color;l.numberOfLines=0;return l;}
static UIStackView *LPStack(NSArray *views,BOOL wide,CGFloat spacing){UIStackView *s=[[UIStackView alloc]initWithArrangedSubviews:views];s.axis=wide?UILayoutConstraintAxisHorizontal:UILayoutConstraintAxisVertical;s.spacing=spacing;s.alignment=wide?UIStackViewAlignmentCenter:UIStackViewAlignmentFill;return s;}
@interface DriftLaunchProgressViewController ()
@property(nonatomic) BOOL dark,verified,jitReady,cancellable;
@property(nonatomic) double progress;
@property(nonatomic,copy) NSString *profile,*version,*phase;
@property(nonatomic,strong) UILabel *heading,*subtitle,*phaseLabel,*fraction,*files,*jit;
@property(nonatomic,strong) UIProgressView *bar;
@property(nonatomic,strong) UIActivityIndicatorView *spinner;
@property(nonatomic,strong) UIButton *cancel;
@end
@implementation DriftLaunchProgressViewController
- (instancetype)initWithDark:(BOOL)dark{if((self=[super initWithNibName:nil bundle:nil])){_dark=dark;_progress=-1;_profile=@"";_version=@"";_phase=@"";}return self;}
- (UIButton *)button:(NSString *)title identifier:(NSString *)identifier action:(dispatch_block_t)action{
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.accessibilityIdentifier=identifier;[b setTitle:title forState:UIControlStateNormal];[b setTitleColor:DriftColor(DriftAccent,self.dark,NO) forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];b.backgroundColor=DriftColor(DriftSurface,self.dark,NO);b.layer.cornerRadius=16;[b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){if(action)action();}] forControlEvents:UIControlEventTouchUpInside];return b;
}
- (UIView *)statusRow:(NSString *)name label:(UILabel *)value{UILabel *l=LPLabel(name,15,UIFontWeightSemibold,DriftColor(DriftText,self.dark,NO));[value setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];UIStackView *row=LPStack(@[l,value],YES,10);row.backgroundColor=DriftColor(DriftSurface,self.dark,NO);row.layer.cornerRadius=18;row.layoutMarginsRelativeArrangement=YES;row.layoutMargins=UIEdgeInsetsMake(12,12,12,12);return row;}
- (void)viewDidLoad{
    [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;UIColor *ink=DriftColor(DriftText,self.dark,NO),*muted=DriftColor(DriftMuted,self.dark,NO);
    self.heading=LPLabel(self.jarMode?@"Preparing Java archive":@"Preparing Minecraft",25,UIFontWeightBold,ink);self.subtitle=LPLabel(@"",13,UIFontWeightRegular,muted);
    self.phaseLabel=LPLabel(@"",16,UIFontWeightSemibold,ink);self.fraction=LPLabel(@"",13,UIFontWeightSemibold,muted);self.bar=[UIProgressView new];self.bar.progressTintColor=DriftColor(DriftAccent,self.dark,NO);self.bar.trackTintColor=DriftColor(DriftRaisedSurface,self.dark,NO);self.spinner=[[UIActivityIndicatorView alloc]initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];self.spinner.hidesWhenStopped=YES;
    UIStackView *card=LPStack(@[LPStack(@[self.phaseLabel,self.spinner,self.fraction],YES,10),self.bar],NO,12);card.backgroundColor=DriftColor(DriftSurface,self.dark,NO);card.layer.cornerRadius=20;card.layoutMarginsRelativeArrangement=YES;card.layoutMargins=UIEdgeInsetsMake(14,14,14,14);
    self.files=LPLabel(@"",13,UIFontWeightMedium,muted);self.jit=LPLabel(@"",13,UIFontWeightMedium,muted);
    UIScrollView *scroll=[DriftHintScrollView new];scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;__weak typeof(self) weak=self;
    self.cancel=[self button:@"Cancel preparation" identifier:@"drift.launch.cancel" action:^{if(weak.didCancel)weak.didCancel();}];
    UIButton *center=[self button:@"Download center" identifier:@"drift.launch.transfers" action:^{if(weak.didOpenTransfers)weak.didOpenTransfers();}];
    UIStackView *body=LPStack(@[self.heading,self.subtitle,card,[self statusRow:self.jarMode?@"Archive files":@"Game files" label:self.files],[self statusRow:@"Runtime acceleration" label:self.jit],LPStack(@[center,self.cancel],YES,8)],NO,10);((UIStackView *)body.arrangedSubviews.lastObject).distribution=UIStackViewDistributionFillEqually;
    scroll.translatesAutoresizingMaskIntoConstraints=NO;body.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:scroll];[scroll addSubview:body];[NSLayoutConstraint activateConstraints:@[[scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[scroll.topAnchor constraintEqualToAnchor:self.view.topAnchor],[scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[body.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor],[body.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor],[body.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],[body.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-10],[body.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor]]];[self render];
}
- (void)applyProfile:(NSString *)profile version:(NSString *)version phase:(NSString *)phase progress:(double)progress verified:(BOOL)verified jitReady:(BOOL)jitReady cancellable:(BOOL)cancellable{
    self.profile=profile?:@"";self.version=version?:@"";self.phase=phase?:@"";self.progress=progress;self.verified=verified;self.jitReady=jitReady;self.cancellable=cancellable;if(self.isViewLoaded)[self render];
}
- (void)render{self.subtitle.text=[NSString stringWithFormat:@"%@ · %@",self.profile,self.version];self.phaseLabel.text=self.phase;BOOL measured=isfinite(self.progress)&&self.progress>=0;self.fraction.text=measured?[NSString stringWithFormat:@"%.0f%%",MIN(1,self.progress)*100]:@"";self.bar.hidden=!measured;if(measured){self.bar.progress=(float)MIN(1,self.progress);[self.spinner stopAnimating];}else [self.spinner startAnimating];self.files.text=self.verified?@"Verified":@"Checking";self.jit.text=self.jitReady?@"Ready":@"Not ready";self.cancel.enabled=self.cancellable;}
@end
