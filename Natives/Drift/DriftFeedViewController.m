#import "DriftFeedViewController.h"
#import "DriftAppearance.h"
static UILabel *FeedLabel(NSString*s,CGFloat size,UIFontWeight weight,UIColor*c){UILabel*l=[UILabel new];l.text=s;l.font=[UIFont systemFontOfSize:size weight:weight];l.textColor=c;l.numberOfLines=0;return l;}
static UIStackView *FeedStack(NSArray*v,BOOL horizontal,CGFloat spacing){UIStackView*s=[[UIStackView alloc]initWithArrangedSubviews:v];s.axis=horizontal?UILayoutConstraintAxisHorizontal:UILayoutConstraintAxisVertical;s.alignment=horizontal?UIStackViewAlignmentCenter:UIStackViewAlignmentFill;s.spacing=spacing;return s;}
@interface DriftFeedViewController ()
@property(nonatomic,copy) NSString*heading,*message;
@property(nonatomic,copy) NSArray<NSDictionary*>*items;
@property(nonatomic) BOOL dark,loading,more;
@property(nonatomic,strong) UIStackView*body;
@end
@implementation DriftFeedViewController
- (instancetype)initWithTitle:(NSString*)title dark:(BOOL)dark{if((self=[super initWithNibName:nil bundle:nil])){_heading=title;_dark=dark;_items=@[];}return self;}
- (void)viewDidLoad{[super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;UIScrollView*s=[DriftHintScrollView new];s.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;s.translatesAutoresizingMaskIntoConstraints=NO;self.body=FeedStack(@[],NO,10);self.body.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:s];[s addSubview:self.body];[NSLayoutConstraint activateConstraints:@[[s.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[s.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[s.topAnchor constraintEqualToAnchor:self.view.topAnchor],[s.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[self.body.leadingAnchor constraintEqualToAnchor:s.contentLayoutGuide.leadingAnchor],[self.body.trailingAnchor constraintEqualToAnchor:s.contentLayoutGuide.trailingAnchor],[self.body.topAnchor constraintEqualToAnchor:s.contentLayoutGuide.topAnchor],[self.body.bottomAnchor constraintEqualToAnchor:s.contentLayoutGuide.bottomAnchor constant:-12],[self.body.widthAnchor constraintEqualToAnchor:s.frameLayoutGuide.widthAnchor]]];[self render];}
- (void)applyItems:(NSArray*)items message:(NSString*)message loading:(BOOL)loading more:(BOOL)more{self.items=items.copy?:@[];self.message=message;self.loading=loading;self.more=more;if(self.isViewLoaded)[self render];}
- (UIButton*)button:(NSString*)title action:(dispatch_block_t)action{UIButton*b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];[b setTitleColor:DriftColor(DriftAccent,self.dark,NO) forState:UIControlStateNormal];[b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[b addAction:[UIAction actionWithHandler:^(__kindof UIAction*x){if(action)action();}] forControlEvents:UIControlEventTouchUpInside];return b;}
- (void)render{
    for(UIView*v in self.body.arrangedSubviews.copy){[self.body removeArrangedSubview:v];[v removeFromSuperview];}
    UIColor*ink=DriftColor(DriftText,self.dark,NO),*muted=DriftColor(DriftMuted,self.dark,NO);__weak typeof(self)w=self;
    UIButton*back=[self button:@"Back" action:^{if(w.didReturn)w.didReturn();}];DriftApplyActionGlyph(back,@"back",15,NO);[back setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    UIButton*refresh=[self button:@"Refresh" action:^{if(w.didRefresh)w.didRefresh();}];refresh.enabled=!self.loading;[refresh setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [self.body addArrangedSubview:FeedStack(@[back,FeedLabel(self.heading,25,UIFontWeightBold,ink),refresh],YES,10)];
    if(self.message.length||self.loading)[self.body addArrangedSubview:FeedLabel(self.message?:@"Loading…",13,UIFontWeightRegular,muted)];
    for(NSDictionary*item in self.items){
        UILabel*title=FeedLabel(item[@"title"]?:@"Untitled",17,UIFontWeightSemibold,ink);
        UILabel*meta=FeedLabel(item[@"meta"]?:@"",12,UIFontWeightRegular,muted);
        UILabel*summary=FeedLabel(item[@"summary"]?:@"",14,UIFontWeightRegular,muted);summary.numberOfLines=3;
        UIButton*open=[self button:@"Read more ›" action:^{if(w.didChoose)w.didChoose(item);}];open.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeading;open.accessibilityIdentifier=@"drift.feed.article";
        UIStackView*card=FeedStack(@[title,meta,summary,open],NO,5);card.backgroundColor=DriftColor(DriftSurface,self.dark,NO);card.layer.cornerRadius=22;card.layoutMarginsRelativeArrangement=YES;card.layoutMargins=UIEdgeInsetsMake(14,16,8,16);[self.body addArrangedSubview:card];
    }
    if(self.more){UIButton*more=[self button:@"Load more" action:^{if(w.didLoadMore)w.didLoadMore();}];more.enabled=!self.loading;[self.body addArrangedSubview:more];}
}
@end

@interface DriftArticleViewController ()
@property(nonatomic,copy) NSString*heading,*subtitle,*linkTitle;
@property(nonatomic,copy) NSAttributedString*body;
@property(nonatomic) BOOL dark;
@end
@implementation DriftArticleViewController
- (instancetype)initWithTitle:(NSString*)title subtitle:(NSString*)subtitle body:(NSAttributedString*)body linkTitle:(NSString*)linkTitle dark:(BOOL)dark{if((self=[super initWithNibName:nil bundle:nil])){_heading=title;_subtitle=subtitle;_body=body;_linkTitle=linkTitle;_dark=dark;}return self;}
- (void)viewDidLoad{
    [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;UIColor*ink=DriftColor(DriftText,self.dark,NO),*muted=DriftColor(DriftMuted,self.dark,NO);__weak typeof(self)w=self;
    UIButton*back=[UIButton buttonWithType:UIButtonTypeSystem];[back setTitle:@"Back" forState:UIControlStateNormal];[back setTitleColor:DriftColor(DriftAccent,self.dark,NO) forState:UIControlStateNormal];DriftApplyActionGlyph(back,@"back",15,NO);[back.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[back addAction:[UIAction actionWithHandler:^(__kindof UIAction*x){if(w.didReturn)w.didReturn();}] forControlEvents:UIControlEventTouchUpInside];[back setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    UILabel*title=FeedLabel(self.heading,25,UIFontWeightBold,ink);title.numberOfLines=2;UIStackView*bar=FeedStack(@[back,title],YES,10);bar.translatesAutoresizingMaskIntoConstraints=NO;
    UIScrollView*scroll=[DriftHintScrollView new];scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;scroll.translatesAutoresizingMaskIntoConstraints=NO;
    UILabel*body=[UILabel new];NSMutableAttributedString*safe=[self.body mutableCopy];if(safe.length){[safe removeAttribute:NSLinkAttributeName range:NSMakeRange(0,safe.length)];[safe addAttribute:NSForegroundColorAttributeName value:ink range:NSMakeRange(0,safe.length)];}body.attributedText=safe;body.numberOfLines=0;body.accessibilityIdentifier=@"drift.article.body";
    UIStackView*content=FeedStack(@[FeedLabel(self.subtitle,13,UIFontWeightRegular,muted),body],NO,12);content.translatesAutoresizingMaskIntoConstraints=NO;content.backgroundColor=DriftColor(DriftSurface,self.dark,NO);content.layer.cornerRadius=22;content.layoutMarginsRelativeArrangement=YES;content.layoutMargins=UIEdgeInsetsMake(16,16,16,16);
    if(self.linkTitle.length){UIButton*b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:self.linkTitle forState:UIControlStateNormal];[b setTitleColor:DriftColor(DriftAccent,self.dark,NO) forState:UIControlStateNormal];[b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[b addAction:[UIAction actionWithHandler:^(__kindof UIAction*x){if(w.didOpenLink)w.didOpenLink();}] forControlEvents:UIControlEventTouchUpInside];[content addArrangedSubview:b];}
    [self.view addSubview:bar];[self.view addSubview:scroll];[scroll addSubview:content];[NSLayoutConstraint activateConstraints:@[[bar.topAnchor constraintEqualToAnchor:self.view.topAnchor],[bar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[bar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[scroll.topAnchor constraintEqualToAnchor:bar.bottomAnchor constant:8],[scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[content.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor],[content.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor],[content.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],[content.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-12],[content.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor]]];
}
@end
