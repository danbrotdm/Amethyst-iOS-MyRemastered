#import "DriftAIViewController.h"
#import "DriftAppearance.h"

static UILabel *AILabel(NSString *text,CGFloat size,UIFontWeight weight,UIColor *color){UILabel *l=[UILabel new];l.text=text;l.font=[UIFont systemFontOfSize:size weight:weight];l.textColor=color;l.numberOfLines=0;return l;}
static UIStackView *AIStack(NSArray *views,BOOL horizontal,CGFloat spacing){UIStackView *s=[[UIStackView alloc]initWithArrangedSubviews:views];s.axis=horizontal?UILayoutConstraintAxisHorizontal:UILayoutConstraintAxisVertical;s.spacing=spacing;s.alignment=horizontal?UIStackViewAlignmentCenter:UIStackViewAlignmentFill;return s;}
@interface DriftAIViewController ()<UITextViewDelegate>
@property(nonatomic) BOOL dark,liquid,wide,busy,providerBusy;
@property(nonatomic,copy) NSString *route;
@property(nonatomic,copy,nullable) NSString *session,*providerID,*editingProvider;
@property(nonatomic,copy) NSArray<NSDictionary *> *sessions,*providers,*messages;
@property(nonatomic,strong) UIStackView *root,*toolbar,*body,*composerRow;
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic,strong) UITextView *composer;
@property(nonatomic,strong) UIButton *send;
@property(nonatomic,strong) UILabel *notice,*chatHeading,*composerHint;
@property(nonatomic,strong) NSMutableDictionary<NSString *,UITextField *> *fields;
@property(nonatomic,strong) UISlider *temperature;
@property(nonatomic,strong) UISwitch *clearKey;
@property(nonatomic,strong) NSLayoutConstraint *bottom;
@end
@implementation DriftAIViewController
- (instancetype)initWithDark:(BOOL)dark liquid:(BOOL)liquid{if((self=[super initWithNibName:nil bundle:nil])){_dark=dark;_liquid=liquid;_route=@"ai";_sessions=@[];_providers=@[];_messages=@[];}return self;}
- (UIColor *)ink{return DriftColor(DriftText,self.dark,NO);}
- (UIColor *)muted{return DriftColor(DriftMuted,self.dark,NO);}
- (void)viewDidLoad{
    [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;
    self.toolbar=AIStack(@[],NO,8);self.body=AIStack(@[],NO,8);self.scroll=[DriftHintScrollView new];self.scroll.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;self.scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    self.body.translatesAutoresizingMaskIntoConstraints=NO;[self.scroll addSubview:self.body];
    self.composer=[UITextView new];self.composer.font=[UIFont systemFontOfSize:15];self.composer.textColor=self.ink;self.composer.backgroundColor=DriftColor(DriftSurface,self.dark,NO);self.composer.layer.cornerRadius=15;self.composer.textContainerInset=UIEdgeInsetsMake(10,10,10,10);self.composer.delegate=self;self.composer.accessibilityLabel=@"Message";self.composer.accessibilityIdentifier=@"drift.ai.message";[self.composer.heightAnchor constraintEqualToConstant:52].active=YES;
    self.composerHint=AILabel(NSLocalizedString(@"Ask Air…",nil),15,UIFontWeightRegular,self.muted);
    self.composerHint.translatesAutoresizingMaskIntoConstraints=NO;self.composerHint.userInteractionEnabled=NO;self.composerHint.isAccessibilityElement=NO;
    [self.composer addSubview:self.composerHint];
    [NSLayoutConstraint activateConstraints:@[[self.composerHint.leadingAnchor constraintEqualToAnchor:self.composer.frameLayoutGuide.leadingAnchor constant:15],[self.composerHint.topAnchor constraintEqualToAnchor:self.composer.frameLayoutGuide.topAnchor constant:10],[self.composerHint.trailingAnchor constraintLessThanOrEqualToAnchor:self.composer.frameLayoutGuide.trailingAnchor constant:-10]]];
    __weak typeof(self) weak=self;self.send=[self button:@"Send" identifier:@"drift.ai.send" primary:YES action:^{[weak sendAction];}];self.composerRow=AIStack(@[self.composer,self.send],YES,8);
    self.notice=AILabel(@"",12,UIFontWeightRegular,self.muted);self.notice.hidden=YES;
    self.root=AIStack(@[self.toolbar,self.scroll,self.notice,self.composerRow],NO,10);self.root.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:self.root];self.bottom=[self.root.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor];
    [NSLayoutConstraint activateConstraints:@[[self.root.topAnchor constraintEqualToAnchor:self.view.topAnchor],[self.root.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[self.root.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],self.bottom,[self.body.topAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.topAnchor],[self.body.bottomAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.bottomAnchor constant:-10],[self.body.leadingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.leadingAnchor],[self.body.trailingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.trailingAnchor],[self.body.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor]]];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(keyboard:) name:UIKeyboardWillChangeFrameNotification object:nil];[self render];
}
- (void)dealloc{[NSNotificationCenter.defaultCenter removeObserver:self];}
- (void)keyboard:(NSNotification *)n{if(!self.view.window)return;CGRect screen=[n.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];CGRect local=[self.view convertRect:screen fromView:nil];CGFloat overlap=MAX(0,CGRectGetMaxY(self.view.bounds)-CGRectGetMinY(local));self.bottom.constant=-MIN(overlap,self.view.bounds.size.height*.75);[UIView animateWithDuration:[n.userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue] animations:^{[self.view layoutIfNeeded];}];}
- (void)setDriftContentWidth:(CGFloat)width{BOOL wide=width>=600;if(wide!=self.wide){self.wide=wide;if(self.isViewLoaded&&![self.route isEqual:@"edit"]&&![self.route isEqual:@"chat"])[self render];}}
- (void)applySessions:(NSArray *)sessions providers:(NSArray *)providers selectedProvider:(NSString *)provider{self.sessions=[sessions copy];self.providers=[providers copy];self.providerID=[provider copy];if(self.isViewLoaded&&![self.route isEqual:@"edit"]&&![self.route isEqual:@"chat"])[self render];else if([self.route isEqual:@"chat"])self.chatHeading.text=[self sessionRecord][@"title"]?:@"Conversation";}
- (void)applyMessages:(NSArray *)messages session:(NSString *)identifier busy:(BOOL)busy{if(![self.session isEqual:identifier])return;self.messages=[messages copy];self.busy=busy;if(self.isViewLoaded&&[self.route isEqual:@"chat"]){[self renderChat];[self updateComposer];}}
- (NSDictionary *)sessionRecord{for(NSDictionary *s in self.sessions)if([s[@"id"] isEqual:self.session])return s;return nil;}
- (NSDictionary *)selectedProvider{for(NSDictionary *p in self.providers)if([p[@"id"] isEqual:self.providerID])return p;return nil;}
- (void)clear:(UIStackView *)stack{for(UIView *v in stack.arrangedSubviews.copy){[stack removeArrangedSubview:v];[v removeFromSuperview];}}
- (void)show:(NSString *)route{if(self.providerBusy)return;[self.view endEditing:YES];self.route=route;self.notice.hidden=YES;self.scroll.contentOffset=CGPointZero;[self render];}
- (void)showProviders{[self show:@"providers"];}
- (UIButton *)button:(NSString *)title identifier:(NSString *)identifier primary:(BOOL)primary action:(dispatch_block_t)action{
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.accessibilityIdentifier=identifier;[b setTitle:NSLocalizedString(title,nil) forState:UIControlStateNormal];[b setTitleColor:DriftColor(primary?DriftPrimaryInk:DriftAccent,self.dark,NO) forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.75;b.contentEdgeInsets=UIEdgeInsetsMake(8,12,8,12);b.layer.cornerRadius=16;b.layer.cornerCurve=kCACornerCurveContinuous;if(primary)DriftStylePrimary(b,self.dark,NO);else b.backgroundColor=DriftColor(DriftRaisedSurface,self.dark,NO);[b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){if(action)action();}] forControlEvents:UIControlEventTouchUpInside];return b;
}
- (UIView *)row:(NSString *)title detail:(NSString *)detail icon:(NSString *)icon identifier:(NSString *)identifier trail:(NSString *)trail action:(dispatch_block_t)action{
    UIControl *r=[UIControl new];r.accessibilityIdentifier=identifier;r.isAccessibilityElement=YES;r.accessibilityTraits=UIAccessibilityTraitButton;r.accessibilityLabel=[NSString stringWithFormat:@"%@, %@",title,detail];r.backgroundColor=DriftColor(DriftSurface,self.dark,NO);r.layer.cornerRadius=20;r.layer.borderColor=DriftColor(DriftBorder,self.dark,NO).CGColor;r.layer.borderWidth=1;
    UIView *i=DriftIconWell(icon,self.dark,nil);
    UILabel *end=AILabel(trail,13,UIFontWeightSemibold,DriftColor(DriftAccent,self.dark,NO));[end setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *s=AIStack(@[i,AIStack(@[AILabel(title,14,UIFontWeightSemibold,self.ink),AILabel(detail,12,UIFontWeightRegular,self.muted)],NO,3),end],YES,10);s.userInteractionEnabled=NO;s.translatesAutoresizingMaskIntoConstraints=NO;[r addSubview:s];[NSLayoutConstraint activateConstraints:@[[s.topAnchor constraintEqualToAnchor:r.topAnchor constant:10],[s.bottomAnchor constraintEqualToAnchor:r.bottomAnchor constant:-10],[s.leadingAnchor constraintEqualToAnchor:r.leadingAnchor constant:12],[s.trailingAnchor constraintEqualToAnchor:r.trailingAnchor constant:-12],[r.heightAnchor constraintGreaterThanOrEqualToConstant:60]]];[r addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){if(action)action();}] forControlEvents:UIControlEventTouchUpInside];return r;
}
- (void)addRows:(NSArray<UIView *> *)rows{for(NSUInteger i=0;i<rows.count;){UIView *a=rows[i++];if(self.wide&&rows.count>1){UIView *b=i<rows.count?rows[i++]:[UIView new];UIStackView *pair=AIStack(@[a,b],YES,8);pair.distribution=UIStackViewDistributionFillEqually;pair.alignment=UIStackViewAlignmentFill;[self.body addArrangedSubview:pair];}else [self.body addArrangedSubview:a];}}
- (void)section:(NSString *)title{[self.body addArrangedSubview:AILabel(title,13,UIFontWeightSemibold,self.muted)];}
- (void)render{
    [self clear:self.toolbar];[self clear:self.body];self.composerRow.hidden=![self.route isEqual:@"chat"];__weak typeof(self) weak=self;
    NSString *title=[@{@"ai":@"AI",@"chat":@"Conversation",@"providers":@"Providers",@"edit":@"Provider configuration"} objectForKey:self.route]?:@"AI";
    if([self.route isEqual:@"ai"]){
        UILabel *heading=AILabel(title,25,UIFontWeightBold,self.ink),*subtitle=AILabel(NSLocalizedString(@"Ask about your instances and launcher.",nil),13,UIFontWeightRegular,self.muted);
        UIButton *newChat=[self button:@"New chat" identifier:@"drift.ai.new" primary:YES action:^{if(weak.createSession&&!weak.busy){NSString *identifier=weak.createSession();if(identifier.length)[weak open:identifier];}}];DriftApplyActionGlyph(newChat,@"plus",15,NO);
        [newChat setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[newChat setContentCompressionResistancePriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisHorizontal];
        [self.toolbar addArrangedSubview:AIStack(@[heading,newChat],YES,10)];[self.toolbar addArrangedSubview:subtitle];
        [self section:@"Recent conversations"];NSMutableArray *rows=[NSMutableArray array];for(NSDictionary *s in self.sessions){NSString *identifier=s[@"id"];[rows addObject:[self row:s[@"title"]?:@"Chat" detail:s[@"date"]?:@"" icon:@"message" identifier:[@"drift.ai.session." stringByAppendingString:identifier] trail:[s[@"pinned"] boolValue]?@"•":@"›" action:^{[weak open:identifier];}]];}if(rows.count)[self addRows:rows];else [self.body addArrangedSubview:AILabel(@"No conversations yet",14,UIFontWeightRegular,self.muted)];
        [self section:@"Assistant settings"];[self addRows:@[[self row:@"Provider settings" detail:@"Configure available providers" icon:@"settings" identifier:@"drift.ai.providers" trail:@"›" action:^{[weak show:@"providers"];}],[self row:@"Safety mode" detail:@"Review allowed actions" icon:@"shield" identifier:@"drift.ai.safety" trail:@"›" action:^{if(weak.openSafety)weak.openSafety();}]]];return;
    }
    UIButton *back=[self button:@"‹" identifier:@"drift.ai.back" primary:NO action:^{[weak show:[weak.route isEqual:@"edit"]?@"providers":@"ai"];}];back.accessibilityLabel=@"Back";DriftApplyActionGlyph(back,@"back",17,YES);[back.widthAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;
    UILabel *heading=AILabel([self.route isEqual:@"chat"]?[self sessionRecord][@"title"]?:title:title,24,UIFontWeightBold,self.ink);
    [self.toolbar addArrangedSubview:AIStack(@[back,heading],YES,10)];
    if([self.route isEqual:@"chat"]){
        self.chatHeading=heading;NSDictionary *p=[self selectedProvider];UIButton *model=[self button:p?[NSString stringWithFormat:@"%@ ▾",p[@"model"]?:p[@"name"]]:@"Choose provider" identifier:@"drift.ai.model" primary:NO action:^{[weak showProviders];}];
        NSMutableArray *options=[NSMutableArray array];for(NSDictionary *record in self.providers){NSString *identifier=record[@"id"];UIAction *a=[UIAction actionWithTitle:record[@"name"] image:nil identifier:nil handler:^(__kindof UIAction *a){if(!weak.busy&&weak.selectProvider){weak.selectProvider(identifier);[weak render];}}];a.state=[identifier isEqual:self.providerID]?UIMenuElementStateOn:UIMenuElementStateOff;[options addObject:a];}
        if(options.count){model.menu=[UIMenu menuWithChildren:options];model.showsMenuAsPrimaryAction=YES;}model.enabled=!self.busy;
        UIButton *safety=[self button:@"Safety" identifier:@"drift.ai.chat.safety" primary:NO action:^{if(weak.openSafety)weak.openSafety();}];
        UIButton *more=[self button:@"•••" identifier:@"drift.ai.chat.more" primary:NO action:nil];more.accessibilityLabel=@"Conversation options";DriftApplyActionGlyph(more,@"more",17,YES);more.enabled=!self.busy;more.showsMenuAsPrimaryAction=YES;
        UIAction *rename=[UIAction actionWithTitle:@"Rename" image:DriftActionGlyph(@"edit",17) identifier:nil handler:^(__kindof UIAction *a){[weak rename];}];UIAction *pin=[UIAction actionWithTitle:[[self sessionRecord][@"pinned"] boolValue]?@"Unpin":@"Pin" image:nil identifier:nil handler:^(__kindof UIAction *a){if(weak.pinSession)weak.pinSession(weak.session,![[weak sessionRecord][@"pinned"] boolValue]);}];UIAction *remove=[UIAction actionWithTitle:@"Delete chat" image:DriftActionGlyph(@"trash",17) identifier:nil handler:^(__kindof UIAction *a){[weak confirmDelete:NO];}];remove.attributes=UIMenuElementAttributesDestructive;more.menu=[UIMenu menuWithChildren:@[rename,pin,remove]];
        [more.widthAnchor constraintEqualToConstant:44].active=YES;
        [model setContentHuggingPriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisHorizontal];[safety setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [model setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
        [self.toolbar addArrangedSubview:AIStack(@[model,safety,[UIView new],more],YES,8)];[self renderChat];[self updateComposer];return;
    }
    if([self.route isEqual:@"providers"]){
        [self.body addArrangedSubview:AILabel(@"Manage local provider configuration.",13,UIFontWeightRegular,self.muted)];NSMutableArray *rows=[NSMutableArray array];
        for(NSDictionary *p in self.providers){NSString *identifier=p[@"id"];[rows addObject:[self row:p[@"name"] detail:p[@"model"]?:@"Not configured" icon:@"ai" identifier:[@"drift.ai.provider." stringByAppendingString:identifier] trail:[identifier isEqual:self.providerID]?@"✓":@"›" action:^{weak.editingProvider=identifier;[weak show:@"edit"];}]];}
        [rows addObject:[self row:@"Add provider" detail:@"Provider name and endpoint" icon:@"plus" identifier:@"drift.ai.add-provider" trail:@"›" action:^{weak.editingProvider=nil;[weak show:@"edit"];}]];[self addRows:rows];return;
    }
    [self renderProviderEditor];
}
- (void)open:(NSString *)identifier{if(self.busy&&![identifier isEqual:self.session])return;self.session=identifier;self.messages=@[];self.composer.text=@"";[self show:@"chat"];if(self.openSession)self.openSession(identifier);}
- (void)renderChat{
    [self clear:self.body];
    if(!self.messages.count){UILabel *empty=AILabel(@"How can I help?\nAsk about settings, mods or a launch problem.",15,UIFontWeightMedium,self.muted);empty.textAlignment=NSTextAlignmentCenter;[self.body addArrangedSubview:empty];return;}
    BOOL nearBottom=self.scroll.contentSize.height<=self.scroll.bounds.size.height||self.scroll.contentOffset.y+self.scroll.bounds.size.height>=self.scroll.contentSize.height-56;
    for(NSDictionary *m in self.messages){BOOL user=[m[@"role"] isEqual:@"user"];NSString *content=m[@"content"]?:@"";if(!content.length&&[m[@"streaming"] boolValue])content=@"Thinking…";if(!content.length)continue;
        UILabel *text=AILabel(content,15,UIFontWeightRegular,self.ink);
        if(!user&&self.formatMessage&&![m[@"role"] isEqual:@"tool"])text.attributedText=self.formatMessage(content);
        UIView *bubble=[UIView new];bubble.backgroundColor=DriftColor(user?DriftRaisedSurface:DriftSurface,self.dark,NO);bubble.layer.cornerRadius=18;text.translatesAutoresizingMaskIntoConstraints=NO;[bubble addSubview:text];[NSLayoutConstraint activateConstraints:@[[text.topAnchor constraintEqualToAnchor:bubble.topAnchor constant:12],[text.bottomAnchor constraintEqualToAnchor:bubble.bottomAnchor constant:-12],[text.leadingAnchor constraintEqualToAnchor:bubble.leadingAnchor constant:12],[text.trailingAnchor constraintEqualToAnchor:bubble.trailingAnchor constant:-12]]];UIStackView *row=AIStack(user?@[[UIView new],bubble]:@[bubble,[UIView new]],YES,0);[bubble.widthAnchor constraintLessThanOrEqualToAnchor:row.widthAnchor multiplier:.90].active=YES;[bubble setContentHuggingPriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisHorizontal];[self.body addArrangedSubview:row];
    }
    [self.view layoutIfNeeded];if(nearBottom)[self.scroll setContentOffset:CGPointMake(0,MAX(0,self.scroll.contentSize.height-self.scroll.bounds.size.height)) animated:NO];
}
- (void)textViewDidChange:(UITextView *)textView{self.composerHint.hidden=textView.text.length>0;}
- (void)updateComposer{self.composerHint.hidden=self.composer.text.length>0;[self.send setTitle:self.busy?@"Stop":@"Send" forState:UIControlStateNormal];DriftApplyActionGlyph(self.send,self.busy?@"stop":@"send",14,NO);self.composer.editable=!self.busy;self.send.enabled=self.busy||[[self selectedProvider][@"configured"] boolValue];}
- (void)sendAction{
    if(self.busy){if(self.stopMessage)self.stopMessage();return;}
    NSString *text=[self.composer.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];if(!text.length||!self.session.length||!self.sendMessage)return;self.composer.text=@"";self.composerHint.hidden=NO;self.notice.hidden=YES;__weak typeof(self) weak=self;self.sendMessage(self.session,text,^(NSString *error){if(error.length){weak.notice.text=error;weak.notice.hidden=NO;}});
}
- (UITextField *)field:(NSString *)key label:(NSString *)label value:(NSString *)value secure:(BOOL)secure{
    [self section:label];UITextField *field=[UITextField new];field.text=value;field.borderStyle=UITextBorderStyleNone;field.backgroundColor=DriftColor(DriftSurface,self.dark,NO);field.textColor=self.ink;field.layer.cornerRadius=14;field.layer.borderWidth=1;field.layer.borderColor=DriftColor(DriftBorder,self.dark,NO).CGColor;field.leftView=[[UIView alloc]initWithFrame:CGRectMake(0,0,12,1)];field.leftViewMode=UITextFieldViewModeAlways;field.secureTextEntry=secure;field.autocorrectionType=UITextAutocorrectionTypeNo;field.autocapitalizationType=UITextAutocapitalizationTypeNone;field.accessibilityIdentifier=[@"drift.ai.field." stringByAppendingString:key];[field.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[self.body addArrangedSubview:field];self.fields[key]=field;return field;
}
- (void)renderProviderEditor{
    NSDictionary *record=self.editingProvider&&self.providerDetails?self.providerDetails(self.editingProvider):@{};self.fields=[NSMutableDictionary dictionary];__weak typeof(self) weak=self;
    [self field:@"name" label:@"Display name" value:record[@"name"]?:@"" secure:NO];[self field:@"baseURL" label:@"API endpoint" value:record[@"baseURL"]?:@"" secure:NO].keyboardType=UIKeyboardTypeURL;
    UITextField *key=[self field:@"apiKey" label:@"API key" value:@"" secure:YES];key.textContentType=UITextContentTypePassword;key.placeholder=[record[@"hasKey"] boolValue]?@"Leave blank to keep existing key":@"Optional API key";
    self.clearKey=[UISwitch new];self.clearKey.accessibilityLabel=@"Clear stored key";self.clearKey.enabled=[record[@"hasKey"] boolValue];[self.body addArrangedSubview:AIStack(@[AILabel(@"Remove existing key",13,UIFontWeightRegular,self.muted),self.clearKey],YES,10)];
    [self field:@"model" label:@"Model" value:record[@"model"]?:@"" secure:NO];[self field:@"maxTokens" label:@"Max tokens" value:[record[@"maxTokens"] description]?:@"4096" secure:NO].keyboardType=UIKeyboardTypeNumberPad;[self field:@"contextWindow" label:@"Context size" value:[record[@"contextWindow"] description]?:@"8192" secure:NO].keyboardType=UIKeyboardTypeNumberPad;
    [self section:@"Temperature"];self.temperature=[UISlider new];self.temperature.minimumValue=0;self.temperature.maximumValue=2;self.temperature.value=record[@"temperature"]?[record[@"temperature"] floatValue]:.7;[self.body addArrangedSubview:self.temperature];
    [self.body addArrangedSubview:[self button:@"Test connection" identifier:@"drift.ai.test-provider" primary:NO action:^{[weak submitProvider:YES];}]];[self.body addArrangedSubview:[self button:@"Save" identifier:@"drift.ai.save-provider" primary:YES action:^{[weak submitProvider:NO];}]];
    if(self.editingProvider.length)[self.body addArrangedSubview:[self button:@"Delete provider" identifier:@"drift.ai.delete-provider" primary:NO action:^{[weak confirmDelete:YES];}]];
}
- (void)submitProvider:(BOOL)test{
    if(self.providerBusy)return;NSMutableDictionary *values=[NSMutableDictionary dictionary];for(NSString *key in self.fields)values[key]=self.fields[key].text?:@"";values[@"temperature"]=@(self.temperature.value);values[@"clearKey"]=@(self.clearKey.on);
    void (^action)(NSString *,NSDictionary *,DriftAIReply)=test?self.testProvider:self.saveProvider;if(!action)return;self.providerBusy=YES;[self.view endEditing:YES];self.notice.text=test?@"Testing connection…":@"Saving…";self.notice.hidden=NO;__weak typeof(self) weak=self;
    action(self.editingProvider,values,^(NSString *error){weak.providerBusy=NO;weak.notice.text=error?:@"Connection succeeded";weak.notice.hidden=NO;if(!test&&!error)[weak show:@"providers"];});
}
- (void)rename{if(!self.session.length||!self.renameSession||self.busy)return;UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Rename chat" message:nil preferredStyle:UIAlertControllerStyleAlert];[a addTextFieldWithConfigurationHandler:^(UITextField *f){f.text=[self sessionRecord][@"title"];}];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];__weak typeof(self) weak=self;[a addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){NSString *title=[a.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];if(title.length){weak.renameSession(weak.session,title);[weak render];}}]];[self presentViewController:a animated:YES completion:nil];}
- (void)confirmDelete:(BOOL)provider{
    if(self.busy||self.providerBusy)return;NSString *identifier=provider?self.editingProvider:self.session;if(!identifier.length)return;UIAlertController *a=[UIAlertController alertControllerWithTitle:provider?@"Delete provider?":@"Delete chat?" message:@"This removes the saved item." preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];__weak typeof(self) weak=self;[a addAction:[UIAlertAction actionWithTitle:@"Delete" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *x){if(provider){if(weak.deleteProvider)weak.deleteProvider(identifier);[weak show:@"providers"];}else{if(weak.deleteSession)weak.deleteSession(identifier);weak.session=nil;[weak show:@"ai"];}}]];[self presentViewController:a animated:YES completion:nil];
}
@end
