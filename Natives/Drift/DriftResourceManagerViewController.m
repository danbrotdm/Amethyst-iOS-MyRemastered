#import "DriftResourceManagerViewController.h"
#import "DriftAppearance.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
static UILabel *RMLabel(NSString *s,CGFloat size,UIFontWeight weight,UIColor *color){UILabel *l=[UILabel new];l.text=s;l.font=[UIFont systemFontOfSize:size weight:weight];l.textColor=color;l.numberOfLines=0;return l;}
static UIStackView *RMStack(NSArray *views,BOOL horizontal,CGFloat spacing){UIStackView *s=[[UIStackView alloc]initWithArrangedSubviews:views];s.axis=horizontal?UILayoutConstraintAxisHorizontal:UILayoutConstraintAxisVertical;s.spacing=spacing;s.alignment=horizontal?UIStackViewAlignmentCenter:UIStackViewAlignmentFill;return s;}
@interface DriftResourceManagerViewController ()<UIDocumentPickerDelegate>
@property(nonatomic,copy) NSString *pageTitle,*profileName,*kind,*viewed,*target;
@property(nonatomic) BOOL dark,wide,busy;
@property(nonatomic,copy) NSArray<NSDictionary *> *records;
@property(nonatomic,copy) NSString *notice;
@property(nonatomic,strong) UIStackView *header,*body;
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic,strong) UISearchTextField *search;
@property(nonatomic,strong) UIDocumentPickerViewController *picker;
@end
@implementation DriftResourceManagerViewController
- (instancetype)initWithTitle:(NSString *)title profileName:(NSString *)profile kind:(NSString *)kind dark:(BOOL)dark{
    if((self=[super initWithNibName:nil bundle:nil])){_pageTitle=title;_profileName=profile;_kind=kind;_dark=dark;_records=@[];}return self;
}
- (UIColor *)ink{return DriftColor(DriftText,self.dark,NO);}
- (UIColor *)muted{return DriftColor(DriftMuted,self.dark,NO);}
- (void)viewDidLoad{
    [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;self.header=RMStack(@[],NO,8);self.scroll=[DriftHintScrollView new];self.scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;self.scroll.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;self.body=RMStack(@[],NO,8);self.body.translatesAutoresizingMaskIntoConstraints=NO;[self.scroll addSubview:self.body];
    self.search=[UISearchTextField new];self.search.placeholder=[NSString stringWithFormat:@"Search %@",self.pageTitle.lowercaseString];self.search.accessibilityIdentifier=@"drift.resources.search";self.search.textColor=self.ink;self.search.backgroundColor=DriftColor(DriftRaisedSurface,self.dark,NO);[self.search.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[self.search addTarget:self action:@selector(renderBody) forControlEvents:UIControlEventEditingChanged];
    UIStackView *root=RMStack(@[self.header,self.scroll],NO,12);root.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:root];[NSLayoutConstraint activateConstraints:@[[root.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[root.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[root.topAnchor constraintEqualToAnchor:self.view.topAnchor],[root.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[self.body.leadingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.leadingAnchor],[self.body.trailingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.trailingAnchor],[self.body.topAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.topAnchor],[self.body.bottomAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.bottomAnchor constant:-10],[self.body.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor]]];[self render];[self refresh];
}
- (void)viewWillAppear:(BOOL)animated{[super viewWillAppear:animated];if(!self.busy&&self.isViewLoaded)[self refresh];}
- (void)setDriftContentWidth:(CGFloat)width{BOOL wide=width>=600;if(self.wide!=wide){self.wide=wide;if(self.isViewLoaded)[self render];}}
- (void)clear:(UIStackView *)s{for(UIView *v in s.arrangedSubviews.copy){[s removeArrangedSubview:v];[v removeFromSuperview];}}
- (NSDictionary *)record{for(NSDictionary *r in self.records)if([r[@"id"] isEqual:self.viewed])return r;return nil;}
- (UIButton *)button:(NSString *)title identifier:(NSString *)identifier primary:(BOOL)primary action:(dispatch_block_t)action{
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];b.accessibilityIdentifier=identifier;[b setTitleColor:DriftColor(primary?DriftPrimaryInk:DriftAccent,self.dark,NO) forState:UIControlStateNormal];b.backgroundColor=DriftColor(primary?DriftAccent:DriftSurface,self.dark,NO);b.layer.cornerRadius=16;b.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.75;b.contentEdgeInsets=UIEdgeInsetsMake(8,12,8,12);[b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;b.enabled=!self.busy;[b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){if(action)action();}] forControlEvents:UIControlEventTouchUpInside];return b;
}
- (void)row:(NSString *)title detail:(NSString *)detail identifier:(NSString *)identifier action:(dispatch_block_t)action{
    UIControl *row=[UIControl new];row.backgroundColor=DriftColor(DriftSurface,self.dark,NO);row.layer.cornerRadius=20;row.layer.borderWidth=1;row.layer.borderColor=DriftColor(DriftBorder,self.dark,NO).CGColor;
    UIImageView *icon=[[UIImageView alloc]initWithImage:DriftIcon([self.kind isEqual:@"world"]?@"globe":[self.kind isEqual:@"shader"]?@"sun":@"cube",YES)];icon.tintColor=self.ink;icon.contentMode=UIViewContentModeScaleAspectFit;icon.layer.cornerRadius=12;icon.backgroundColor=DriftColor(DriftRaisedSurface,self.dark,NO);[icon.widthAnchor constraintEqualToConstant:38].active=YES;[icon.heightAnchor constraintEqualToConstant:38].active=YES;
    UILabel *chevron=RMLabel(action?@"›":@"",16,UIFontWeightRegular,self.muted);[chevron.widthAnchor constraintEqualToConstant:16].active=YES;
    UIStackView *contents=RMStack(@[icon,RMStack(@[RMLabel(title,15,UIFontWeightSemibold,self.ink),RMLabel(detail?:@"",12,UIFontWeightRegular,self.muted)],NO,3),chevron],YES,10);contents.translatesAutoresizingMaskIntoConstraints=NO;contents.userInteractionEnabled=NO;[row addSubview:contents];[NSLayoutConstraint activateConstraints:@[[contents.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:12],[contents.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-12],[contents.topAnchor constraintEqualToAnchor:row.topAnchor constant:10],[contents.bottomAnchor constraintEqualToAnchor:row.bottomAnchor constant:-10],[row.heightAnchor constraintGreaterThanOrEqualToConstant:60]]];row.accessibilityIdentifier=identifier;row.accessibilityLabel=[NSString stringWithFormat:@"%@, %@",title,detail?:@""];row.isAccessibilityElement=YES;row.accessibilityTraits=action?UIAccessibilityTraitButton:UIAccessibilityTraitStaticText;row.enabled=action&&!self.busy;if(action)[row addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){action();}] forControlEvents:UIControlEventTouchUpInside];[self.body addArrangedSubview:row];
}
- (void)render{
    [self clear:self.header];[self.search removeFromSuperview];__weak typeof(self) w=self;NSDictionary *r=[self record];if(self.viewed&&!r)self.viewed=nil;
    UIButton *back=[self button:@"‹" identifier:@"drift.resources.back" primary:NO action:^{if(w.viewed){w.viewed=nil;[w render];}else if(w.didReturn)w.didReturn();}];back.accessibilityLabel=@"Back";DriftApplyActionGlyph(back,@"back",17,YES);[back.widthAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;
    UILabel *title=RMLabel(r?r[@"name"]:self.pageTitle,25,UIFontWeightBold,self.ink);[self.header addArrangedSubview:RMStack(@[back,title],YES,10)];[self.header addArrangedSubview:RMLabel([NSString stringWithFormat:@"%@ · %@",self.profileName,r?r[@"detail"]?:@"":[NSString stringWithFormat:@"%lu installed",(unsigned long)self.records.count]],13,UIFontWeightRegular,self.muted)];if(!self.viewed)[self.header addArrangedSubview:self.search];[self renderBody];
}
- (void)renderBody{
    [self clear:self.body];__weak typeof(self) w=self;NSDictionary *r=[self record];NSString *idn=r[@"id"];
    if(self.notice.length)[self.body addArrangedSubview:RMLabel(self.notice,13,UIFontWeightRegular,self.muted)];
    if(r){
        [self row:@"File" detail:r[@"filename"] identifier:@"drift.resources.file" action:nil];
        if([r[@"canToggle"] boolValue]){[self row:@"Status" detail:[r[@"enabled"] boolValue]?@"Enabled":@"Disabled" identifier:@"drift.resources.status" action:^{[w change:idn remove:NO];}];}
        if([r[@"update"] length]){dispatch_block_t action=nil;if(self.update)action=^{[w confirmUpdate:idn name:r[@"name"] version:r[@"update"]];};[self row:@"Available update" detail:r[@"update"] identifier:@"drift.resources.update" action:action];}
        [self row:@"Browse compatible files" detail:@"Choose a version in the catalog" identifier:@"drift.resources.browse" action:^{if(w.didBrowse)w.didBrowse();}];
        [self row:@"Export copy" detail:@"Use the system file picker" identifier:@"drift.resources.export" action:^{if(!w.exportURL)return;NSURL *url=w.exportURL(idn);if(url){UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc]initForExportingURLs:@[url] asCopy:YES];[w presentViewController:p animated:YES completion:nil];}}];
        [self row:@"Remove from this instance" detail:@"Confirm permanent removal" identifier:@"drift.resources.remove" action:^{[w confirmRemove:idn name:r[@"name"]];}];return;
    }
    NSString *query=[self.search.text?:@"" stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];NSUInteger count=0;
    for(NSDictionary *entry in self.records){NSString *name=entry[@"name"],*idn=entry[@"id"];if(query.length&&![name localizedCaseInsensitiveContainsString:query]&&![idn localizedCaseInsensitiveContainsString:query])continue;count++;
        NSString *detail=entry[@"detail"]?:@"";if([entry[@"update"] length])detail=[detail stringByAppendingFormat:@" · %@",entry[@"update"]];[self row:name detail:detail identifier:[@"drift.resources.row." stringByAppendingString:idn] action:^{w.viewed=idn;[w render];}];}
    if(!count)[self.body addArrangedSubview:RMLabel(self.busy?@"Loading…":@"No matching installed resources",14,UIFontWeightRegular,self.muted)];
    UIButton *browse=[self button:@"Browse catalog" identifier:@"drift.resources.browse" primary:NO action:^{if(w.didBrowse)w.didBrowse();}];UIButton *import=[self button:@"Import file" identifier:@"drift.resources.import" primary:NO action:^{[w pickImportTarget];}];UIStackView *actions=RMStack(@[browse,import],YES,8);actions.distribution=UIStackViewDistributionFillEqually;[self.body addArrangedSubview:actions];
    if(self.checkUpdates)[self.body addArrangedSubview:[self button:@"Check updates" identifier:@"drift.resources.updates" primary:NO action:^{[w runUpdates];}]];
}
- (void)refresh{if(self.busy||!self.fetch)return;self.busy=YES;self.notice=nil;[self render];__weak typeof(self) w=self;self.fetch(^(NSArray *rows,NSString *error){w.busy=NO;w.records=rows?:@[];w.notice=error;[w render];});}
- (void)change:(NSString *)identifier remove:(BOOL)remove{if(self.busy||!self.mutate)return;self.busy=YES;[self render];__weak typeof(self) w=self;self.mutate(identifier,remove,^(NSString *error){w.busy=NO;if(error.length){w.notice=error;[w render];return;}w.viewed=nil;[w refresh];});}
- (void)confirmRemove:(NSString *)identifier name:(NSString *)name{
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Remove resource?" message:[NSString stringWithFormat:@"Permanently remove %@ from %@?",name,self.profileName] preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];__weak typeof(self) w=self;[a addAction:[UIAlertAction actionWithTitle:@"Remove" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *x){[w change:identifier remove:YES];}]];[self presentViewController:a animated:YES completion:nil];
}
- (void)confirmUpdate:(NSString*)identifier name:(NSString*)name version:(NSString*)version{
    if(self.busy||!self.update)return;UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Update mod?" message:[NSString stringWithFormat:@"%@ · %@. The replacement must verify first; the original file is kept as a backup.",name,version] preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self)w=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Update" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){if(w.busy)return;w.busy=YES;w.notice=@"Verifying update…";[w render];w.update(identifier,^(NSString*error){w.busy=NO;w.notice=error?:@"Update installed; the original was backed up.";if(!error){w.viewed=nil;[w refresh];}else [w render];});}]];[self presentViewController:a animated:YES completion:nil];
}
- (void)runUpdates{if(self.busy||!self.checkUpdates)return;self.busy=YES;self.notice=@"Checking available updates…";[self render];__weak typeof(self) w=self;self.checkUpdates(^(NSArray *rows,NSString *error){w.busy=NO;w.records=rows?:w.records;w.notice=error?:@"Update check completed. Open a resource for details.";[w render];});}
- (void)pickImportTarget{
    if(!self.importFile||self.busy)return;NSArray *targets=self.importTargets?self.importTargets():@[];
    if(targets.count<=1){[self pickImport:targets.firstObject[@"id"]?:@""];return;}
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Choose import destination" message:nil preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self) w=self;for(NSDictionary *t in targets){NSString *identifier=t[@"id"];[a addAction:[UIAlertAction actionWithTitle:t[@"name"] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){[w pickImport:identifier];}]];}[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (void)pickImport:(NSString *)target{
    self.target=target;UTType *jar=[UTType typeWithFilenameExtension:@"jar"];NSArray *types=[self.kind isEqual:@"mod"]?@[jar?:UTTypeData]:@[UTTypeZIP];self.picker=[[UIDocumentPickerViewController alloc]initForOpeningContentTypes:types asCopy:YES];self.picker.delegate=self;[self presentViewController:self.picker animated:YES completion:nil];
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller{if(controller==self.picker)self.picker=nil;}
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls{
    if(controller!=self.picker)return;self.picker=nil;NSURL *url=urls.firstObject;if(!url||!self.importFile)return;self.busy=YES;[self render];__weak typeof(self) w=self;self.importFile(url,self.target?:@"",^(NSString *error){w.busy=NO;if(error.length){w.notice=error;[w render];return;}[w refresh];});
}
@end
