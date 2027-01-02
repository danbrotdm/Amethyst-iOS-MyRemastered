#import "DriftSettingsViewController.h"
#import "DriftAppearance.h"
#include <math.h>
static UILabel *DriftSettingsLabel(NSString *text,CGFloat size,UIFontWeight weight,UIColor *color){
    UILabel *l=[UILabel new];l.text=text;l.font=[UIFont systemFontOfSize:size weight:weight];l.textColor=color;l.numberOfLines=0;return l;
}
static UIStackView *DriftSettingsStack(NSArray *views,UILayoutConstraintAxis axis,CGFloat spacing){
    UIStackView *s=[[UIStackView alloc]initWithArrangedSubviews:views];s.axis=axis;s.spacing=spacing;s.alignment=axis==UILayoutConstraintAxisVertical?UIStackViewAlignmentFill:UIStackViewAlignmentCenter;return s;
}
static UIButton *DriftSettingsButton(NSString *title,BOOL dark){
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];[b setTitleColor:DriftColor(DriftAccent,dark,NO) forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.75;b.contentEdgeInsets=UIEdgeInsetsMake(7,10,7,10);[b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;return b;
}
static void DriftSettingsSurface(UIView *v,BOOL dark){v.backgroundColor=DriftColor(DriftSurface,dark,NO);v.layer.cornerRadius=20;v.layer.cornerCurve=kCACornerCurveContinuous;v.layer.borderWidth=1;v.layer.borderColor=DriftColor(DriftBorder,dark,NO).CGColor;}

@interface DriftSettingsDirectoryRow : UIControl
- (instancetype)initWithDescriptor:(NSDictionary *)entry dark:(BOOL)dark;
@end
@implementation DriftSettingsDirectoryRow
- (instancetype)initWithDescriptor:(NSDictionary *)entry dark:(BOOL)dark{
    if((self=[super initWithFrame:CGRectZero])){
        DriftSettingsSurface(self,dark);UIColor *ink=DriftColor(DriftText,dark,NO),*muted=DriftColor(DriftMuted,dark,NO);
        NSDictionary *tones=@{@"palette":@0x83c8f8,@"download":@0x85d8c0,@"monitor":@0xb4b8fe,@"controller":@0xf1ba8c,@"java":@0xe5cb93,@"bolt":@0xb4ddf8,@"ai":@0xc4aff5,@"folder":@0xa6d1c9,@"info":@0xb8c9dc};
        NSString *name=entry[@"icon"]?:@"settings";unsigned rgb=[tones[name] unsignedIntValue];UIColor *tone=rgb&&dark?[UIColor colorWithRed:((rgb>>16)&255)/255.0 green:((rgb>>8)&255)/255.0 blue:(rgb&255)/255.0 alpha:1]:DriftColor(DriftAccent,dark,NO);
        UIView *icon=DriftIconWell(name,dark,tone);
        UILabel *title=DriftSettingsLabel(NSLocalizedString(entry[@"title"],nil),14,UIFontWeightSemibold,ink),*subtitle=DriftSettingsLabel(NSLocalizedString(entry[@"subtitle"],nil),11.5,UIFontWeightRegular,muted);
        UIImageView *arrow=[[UIImageView alloc]initWithImage:DriftActionGlyph(@"chevron",13)];arrow.tintColor=muted;arrow.contentMode=UIViewContentModeScaleAspectFit;[arrow.widthAnchor constraintEqualToConstant:14].active=YES;[arrow.heightAnchor constraintEqualToConstant:14].active=YES;
        UIStackView *row=DriftSettingsStack(@[icon,DriftSettingsStack(@[title,subtitle],UILayoutConstraintAxisVertical,3),arrow],UILayoutConstraintAxisHorizontal,11);row.translatesAutoresizingMaskIntoConstraints=NO;row.userInteractionEnabled=NO;[self addSubview:row];
        [NSLayoutConstraint activateConstraints:@[[row.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:12],[row.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-12],[row.topAnchor constraintGreaterThanOrEqualToAnchor:self.topAnchor constant:10],[row.bottomAnchor constraintLessThanOrEqualToAnchor:self.bottomAnchor constant:-10],[row.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],[self.heightAnchor constraintGreaterThanOrEqualToConstant:66]]];
        self.isAccessibilityElement=YES;self.accessibilityTraits=UIAccessibilityTraitButton;self.accessibilityLabel=[NSString stringWithFormat:@"%@, %@",title.text,subtitle.text];self.accessibilityIdentifier=[@"drift.settings.route." stringByAppendingString:entry[@"route"]];
    }return self;
}
@end
@interface DriftSettingsViewController ()
@property(nonatomic) BOOL dark,wide;
@property(nonatomic,copy,nullable) NSString *route;
@property(nonatomic,strong) NSMutableArray<NSString *> *routeStack;
@property(nonatomic,strong) UILabel *heading,*subtitle;
@property(nonatomic,strong) UIButton *back;
@property(nonatomic,strong) UISearchTextField *search;
@property(nonatomic,strong) NSLayoutConstraint *wideSearchWidth;
@property(nonatomic,strong) UIStackView *toolbar,*body;
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic,weak) UIViewController *editorController;
@property(nonatomic,strong) UITextView *editingText;
@property(nonatomic,copy) NSDictionary *editingField;
@end
@implementation DriftSettingsViewController
- (instancetype)initWithDark:(BOOL)dark{if((self=[super initWithNibName:nil bundle:nil])){_dark=dark;_routeStack=[NSMutableArray array];}return self;}
- (void)viewDidLoad{
    [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;
    self.heading=DriftSettingsLabel(@"",25,UIFontWeightBold,DriftColor(DriftText,self.dark,NO));self.subtitle=DriftSettingsLabel(NSLocalizedString(@"Find the preferences you actually need.",nil),13,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO));
    self.back=DriftSettingsButton(NSLocalizedString(@"Back",nil),self.dark);self.back.accessibilityIdentifier=@"drift.settings.back";[self.back addTarget:self action:@selector(backAction) forControlEvents:UIControlEventTouchUpInside];[self.back setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    self.search=[UISearchTextField new];self.search.accessibilityIdentifier=@"drift.settings.search";self.search.attributedPlaceholder=[[NSAttributedString alloc]initWithString:NSLocalizedString(@"Find a setting",nil) attributes:@{NSForegroundColorAttributeName:DriftColor(DriftMuted,self.dark,NO)}];self.search.textColor=DriftColor(DriftText,self.dark,NO);self.search.backgroundColor=DriftColor(DriftRaisedSurface,self.dark,NO);[self.search.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;self.wideSearchWidth=[self.search.widthAnchor constraintEqualToConstant:280];self.wideSearchWidth.priority=UILayoutPriorityDefaultHigh;[self.search addTarget:self action:@selector(renderBody) forControlEvents:UIControlEventEditingChanged];
    self.toolbar=DriftSettingsStack(@[],UILayoutConstraintAxisVertical,10);
    self.scroll=[DriftHintScrollView new];self.scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;self.scroll.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;
    self.body=DriftSettingsStack(@[],UILayoutConstraintAxisVertical,8);self.body.translatesAutoresizingMaskIntoConstraints=NO;[self.scroll addSubview:self.body];
    UIStackView *root=DriftSettingsStack(@[self.toolbar,self.scroll],UILayoutConstraintAxisVertical,12);root.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:root];
    [NSLayoutConstraint activateConstraints:@[[root.topAnchor constraintEqualToAnchor:self.view.topAnchor],[root.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[root.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[root.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[self.body.topAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.topAnchor],[self.body.bottomAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.bottomAnchor constant:-12],[self.body.leadingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.leadingAnchor],[self.body.trailingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.trailingAnchor],[self.body.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor]]];
    [self render];
}
- (void)setDriftContentWidth:(CGFloat)width{BOOL wide=width>=600;if(wide==self.wide)return;self.wide=wide;if(self.isViewLoaded)[self render];}
- (void)refreshSettings{if(self.isViewLoaded)[self renderBody];}
- (void)clear:(UIStackView *)stack{for(UIView *v in stack.arrangedSubviews.copy){[stack removeArrangedSubview:v];[v removeFromSuperview];}}
- (void)render{
    [self clear:self.toolbar];for(UIView *v in @[self.heading,self.subtitle,self.back,self.search])[v removeFromSuperview];
    self.heading.text=self.route?NSLocalizedString(DriftSettingsRoute(self.route)[@"title"],nil):NSLocalizedString(@"Settings",nil);
    if(self.route)[self.toolbar addArrangedSubview:DriftSettingsStack(@[self.back,self.heading],UILayoutConstraintAxisHorizontal,10)];
    else{
        UIStackView *title=DriftSettingsStack(@[self.heading,self.subtitle],UILayoutConstraintAxisVertical,4);
        self.wideSearchWidth.active=self.wide;
        if(self.wide){[self.toolbar addArrangedSubview:DriftSettingsStack(@[title,self.search],UILayoutConstraintAxisHorizontal,12)];}
        else{[self.toolbar addArrangedSubview:title];[self.toolbar addArrangedSubview:self.search];}
    }[self renderBody];
}
- (NSString*)currentRoute{return self.route;}
- (BOOL)showSettingsRoute:(NSString *)route{
    if(!DriftSettingsRoute(route))return NO;
    if(self.route)[self.routeStack addObject:self.route];self.route=route;[self.search resignFirstResponder];self.scroll.contentOffset=CGPointZero;if(self.isViewLoaded)[self render];return YES;
}
- (void)backAction{self.route=self.routeStack.lastObject;if(self.routeStack.count)[self.routeStack removeLastObject];self.scroll.contentOffset=CGPointZero;[self render];}
- (DriftSettingsDirectoryRow *)directoryRow:(NSDictionary *)entry{
    DriftSettingsDirectoryRow *row=[[DriftSettingsDirectoryRow alloc]initWithDescriptor:entry dark:self.dark];__weak typeof(self) weakSelf=self;
    [row addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){[weakSelf showSettingsRoute:entry[@"route"]];}] forControlEvents:UIControlEventTouchUpInside];return row;
}
- (void)renderBody{
    [self clear:self.body];NSString *query=[self.search.text?:@"" stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if(!self.route&&!query.length){
        NSArray *directory=DriftSettingsDirectory();UIView *first=nil;for(NSUInteger i=0;i<directory.count;){
            UIView *a=[self directoryRow:directory[i++]];if(!first)first=a;if(self.wide&&directory.count>1){
                UIView *b=i<directory.count?[self directoryRow:directory[i++]]:[UIView new];UIStackView *pair=DriftSettingsStack(@[a,b],UILayoutConstraintAxisHorizontal,8);pair.distribution=UIStackViewDistributionFillEqually;pair.alignment=UIStackViewAlignmentFill;[self.body addArrangedSubview:pair];
            }else [self.body addArrangedSubview:a];
            if(a!=first)[a.heightAnchor constraintEqualToAnchor:first.heightAnchor].active=YES;
        }return;
    }
    for(NSDictionary *child in DriftSettingsChildRoutes(self.route?:@""))[self.body addArrangedSubview:[self directoryRow:child]];
    for(NSDictionary *f in DriftSettingsFields()){
        if([f[@"legacyHidden"] boolValue])continue;
        if(self.route&&![f[@"route"] isEqual:self.route])continue;
        if(!self.route&&![f[@"title"] localizedCaseInsensitiveContainsString:query]&&![f[@"id"] localizedCaseInsensitiveContainsString:query])continue;
        [self.body addArrangedSubview:[self fieldRow:f]];
    }
    if([self.route isEqual:@"settings-data"]||(!self.route&&query.length&&[@"Manage game directories" localizedCaseInsensitiveContainsString:query]))[self.body addArrangedSubview:[self fieldRow:@{@"id":@"route.game-directory",@"title":@"Manage game directories",@"kind":@"route",@"destination":@"game-directory"}]];
    if([self.route isEqual:@"settings-data"]||(!self.route&&query.length&&[@"Version isolation wizard" localizedCaseInsensitiveContainsString:query]))[self.body addArrangedSubview:[self fieldRow:@{@"id":@"route.isolation-wizard",@"title":@"Version isolation wizard",@"kind":@"route",@"destination":@"isolation-wizard"}]];
    if([self.route isEqual:@"about"]||(!self.route&&query.length&&[@"Licenses" localizedCaseInsensitiveContainsString:query]))[self.body addArrangedSubview:[self fieldRow:@{@"id":@"route.licenses",@"title":@"Third-party licenses",@"kind":@"route",@"destination":@"licenses"}]];
    if([self.route isEqual:@"about"]||(!self.route&&query.length&&[@"Release notes" localizedCaseInsensitiveContainsString:query]))[self.body addArrangedSubview:[self fieldRow:@{@"id":@"route.about-announcements",@"title":@"Release notes & announcements",@"kind":@"route",@"destination":@"about-announcements"}]];
    if([self.route isEqual:@"about"]||(!self.route&&query.length&&[@"Build information" localizedCaseInsensitiveContainsString:query]))[self.body addArrangedSubview:[self fieldRow:@{@"id":@"route.build-info",@"title":@"Build information",@"kind":@"route",@"destination":@"build-info"}]];
    if(!self.body.arrangedSubviews.count)[self.body addArrangedSubview:DriftSettingsLabel(NSLocalizedString(@"No matching settings",nil),14,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO))];
}
- (NSArray<NSDictionary *> *)options:(NSDictionary *)field{
    if(self.optionsForField){NSArray *o=self.optionsForField(field);if(o)return o;}
    NSArray *values=field[@"options"],*labels=field[@"labels"];NSMutableArray *r=[NSMutableArray array];for(NSUInteger i=0;i<values.count;i++)[r addObject:@{@"value":values[i],@"label":i<labels.count?labels[i]:[values[i] description]}];return r;
}
- (UIView *)fieldRow:(NSDictionary *)f{
    NSString *kind=f[@"kind"],*identifier=f[@"id"];id value=self.readValue?self.readValue(f):nil;BOOL enabled=self.isFieldEnabled?self.isFieldEnabled(f):YES;
    if(![kind isEqual:@"route"]&&!value)enabled=NO;
    UILabel *title=DriftSettingsLabel(NSLocalizedString(f[@"title"],nil),15,UIFontWeightSemibold,DriftColor(DriftText,self.dark,NO));
    UILabel *detail=DriftSettingsLabel(@"",12,UIFontWeightRegular,DriftColor(DriftMuted,self.dark,NO));UIStackView *text=DriftSettingsStack(@[title,detail],UILayoutConstraintAxisVertical,3);
    NSMutableArray *items=[NSMutableArray arrayWithObject:text];__weak typeof(self) weakSelf=self;
    if([kind isEqual:@"switch"]){
        UISwitch *control=[UISwitch new];control.accessibilityIdentifier=[@"drift.settings.field." stringByAppendingString:identifier];control.accessibilityLabel=title.text;control.onTintColor=DriftColor(DriftSuccess,self.dark,NO);control.on=[value respondsToSelector:@selector(boolValue)]&&[value boolValue];control.enabled=enabled;
        __weak UISwitch *weakControl=control;[control addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){[weakSelf commit:f value:@(weakControl.on)];}] forControlEvents:UIControlEventValueChanged];[items addObject:control];detail.hidden=enabled;
    }else if([kind isEqual:@"slider"]){
        NSArray *range=self.rangeForField?self.rangeForField(f):nil;if(!range)range=@[f[@"min"]?:@0,f[@"max"]?:@1];
        UISlider *slider=[UISlider new];slider.accessibilityIdentifier=[@"drift.settings.field." stringByAppendingString:identifier];slider.accessibilityLabel=title.text;slider.minimumValue=[range.firstObject floatValue];slider.maximumValue=[range.lastObject floatValue];slider.value=[value respondsToSelector:@selector(floatValue)]?[value floatValue]:slider.minimumValue;slider.continuous=NO;slider.enabled=enabled;slider.minimumTrackTintColor=DriftColor(DriftAccent,self.dark,NO);detail.text=value?[value description]:NSLocalizedString(@"Unavailable",nil);
        __weak UISlider *weakSlider=slider;[slider addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){[weakSelf commit:f value:@(lroundf(weakSlider.value))];}] forControlEvents:UIControlEventValueChanged];
        UIStackView *vertical=DriftSettingsStack(@[text,slider],UILayoutConstraintAxisVertical,8);vertical.layoutMarginsRelativeArrangement=YES;vertical.layoutMargins=UIEdgeInsetsMake(10,12,10,12);DriftSettingsSurface(vertical,self.dark);return vertical;
    }else if([kind isEqual:@"picker"]){
        NSArray *options=[self options:f];NSString *current=value?[value description]:NSLocalizedString(@"Unavailable",nil);NSMutableArray *actions=[NSMutableArray array];for(NSDictionary *option in options){
            id v=option[@"value"];NSString *label=NSLocalizedString(option[@"label"],nil);BOOL selected=[[v description] isEqual:[value description]];if(selected)current=label;
            UIAction *a=[UIAction actionWithTitle:label image:nil identifier:nil handler:^(__kindof UIAction *action){[weakSelf commit:f value:v];}];a.state=selected?UIMenuElementStateOn:UIMenuElementStateOff;[actions addObject:a];
        }
        UIButton *b=DriftSettingsButton(current,self.dark);b.accessibilityIdentifier=[@"drift.settings.field." stringByAppendingString:identifier];b.accessibilityLabel=[NSString stringWithFormat:@"%@, %@",title.text,current];b.enabled=enabled&&actions.count;b.showsMenuAsPrimaryAction=YES;b.menu=[UIMenu menuWithChildren:actions];[b setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[b.widthAnchor constraintLessThanOrEqualToConstant:175].active=YES;[items addObject:b];detail.hidden=enabled;
    }else{
        UIButton *b=DriftSettingsButton(@"›",self.dark);DriftApplyActionGlyph(b,@"chevron",15,YES);b.accessibilityIdentifier=[@"drift.settings.field." stringByAppendingString:identifier];b.accessibilityLabel=title.text;b.enabled=enabled;
        if([kind isEqual:@"text"]){detail.text=value&&[value description].length?NSLocalizedString(@"Configured",nil):NSLocalizedString(@"Not configured",nil);[b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){[weakSelf edit:f value:value];}] forControlEvents:UIControlEventTouchUpInside];}
        else{detail.hidden=YES;[b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){if(weakSelf.didOpenRoute)weakSelf.didOpenRoute(f[@"destination"]?:f[@"key"],f);}] forControlEvents:UIControlEventTouchUpInside];}
        [b.widthAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[items addObject:b];
    }
    if(!enabled){detail.hidden=NO;detail.text=NSLocalizedString(@"Unavailable with current configuration",nil);}
    UIStackView *row=DriftSettingsStack(items,UILayoutConstraintAxisHorizontal,10);row.layoutMarginsRelativeArrangement=YES;row.layoutMargins=UIEdgeInsetsMake(8,12,8,12);[row.heightAnchor constraintGreaterThanOrEqualToConstant:58].active=YES;DriftSettingsSurface(row,self.dark);return row;
}
- (void)commit:(NSDictionary *)field value:(id)value{
    NSString *key=field[@"id"];
    BOOL warning=([key isEqual:@"java.auto_ram"]&&![value boolValue])||([key isEqual:@"java.allocated_memory"]&&[value doubleValue]>=NSProcessInfo.processInfo.physicalMemory/1048576.0*.37);
    if(warning){UIAlertController *confirm=[UIAlertController alertControllerWithTitle:NSLocalizedString(@"Manual memory allocation",nil) message:NSLocalizedString(@"Increasing memory can cause iOS to terminate the game. Continue only if you understand the tradeoff.",nil) preferredStyle:UIAlertControllerStyleAlert];
        __weak typeof(self) weakSelf=self;[confirm addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel",nil) style:UIAlertActionStyleCancel handler:^(__unused UIAlertAction *a){[weakSelf renderBody];}]];
        [confirm addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Continue",nil) style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *a){[weakSelf saveField:field value:value];}]];[self presentViewController:confirm animated:YES completion:nil];return;
    }
    [self saveField:field value:value];
}
- (void)saveField:(NSDictionary *)field value:(id)value{
    NSError *error=self.writeValue?self.writeValue(field,value):nil;[self renderBody];if(error){
        UIAlertController *alert=[UIAlertController alertControllerWithTitle:NSLocalizedString(@"Could not change setting",nil) message:error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];[alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"OK",nil) style:UIAlertActionStyleDefault handler:nil]];[self presentViewController:alert animated:YES completion:nil];
    }
}
- (void)edit:(NSDictionary *)field value:(id)value{
    UIViewController *editor=[UIViewController new];editor.title=NSLocalizedString(field[@"title"],nil);editor.view.backgroundColor=DriftColor(DriftBackground,self.dark,NO);
    UITextView *text=[UITextView new];text.backgroundColor=DriftColor(DriftSurface,self.dark,NO);text.textColor=DriftColor(DriftText,self.dark,NO);text.font=[UIFont monospacedSystemFontOfSize:14 weight:UIFontWeightRegular];text.text=[value isKindOfClass:NSString.class]?value:@"";text.translatesAutoresizingMaskIntoConstraints=NO;[editor.view addSubview:text];UILayoutGuide *safe=editor.view.safeAreaLayoutGuide;[NSLayoutConstraint activateConstraints:@[[text.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:12],[text.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-12],[text.topAnchor constraintEqualToAnchor:safe.topAnchor constant:12],[text.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-12]]];
    self.editorController=editor;self.editingText=text;self.editingField=field;
    editor.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(cancelEditor)];
    editor.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc]initWithBarButtonSystemItem:UIBarButtonSystemItemSave target:self action:@selector(saveEditor)];
    UINavigationController *nav=[[UINavigationController alloc]initWithRootViewController:editor];nav.modalPresentationStyle=UIModalPresentationFormSheet;[self presentViewController:nav animated:YES completion:nil];
}
- (void)cancelEditor{[self.editorController dismissViewControllerAnimated:YES completion:nil];self.editingText=nil;self.editingField=nil;}
- (void)saveEditor{NSString *value=self.editingText.text?:@"";NSDictionary *field=self.editingField;__weak typeof(self) weakSelf=self;[self.editorController dismissViewControllerAnimated:YES completion:^{[weakSelf commit:field value:value];}];self.editingText=nil;self.editingField=nil;}
@end
