#import "DriftAccountsViewController.h"
#import "DriftAppearance.h"

static NSString *AccountString(id v){return [v isKindOfClass:NSString.class]?v:@"";}
@implementation DriftAccountSummary
+ (instancetype)summaryWithIdentifier:(NSString *)identifier record:(NSDictionary *)record{
    if(!identifier.length||![record isKindOfClass:NSDictionary.class])return nil;
    NSString *name=AccountString(record[@"username"]);if(!name.length)return nil;
    DriftAccountSummary *a=[self new];a.identifier=identifier;a.name=name;a.gamertag=AccountString(record[@"xboxGamertag"]);
    BOOL third=record[@"clientToken"]!=nil,ms=record[@"xuid"]!=nil||a.gamertag.length||[record[@"expiresAt"] respondsToSelector:@selector(longLongValue)]&&[record[@"expiresAt"] longLongValue]>0;
    a.kind=[name hasPrefix:@"Demo."]?@"Demo":third?@"Third-party":ms?@"Microsoft":@"Local account";
    a.status=third||ms?NSLocalizedString(@"Saved sign-in",nil):NSLocalizedString(@"Offline profile",nil);return a;
}
@end

static UILabel *AccountLabel(NSString *title,CGFloat size,UIFontWeight weight,UIColor *color){
    UILabel *l=[UILabel new];l.text=title;l.font=[UIFont systemFontOfSize:size weight:weight];l.textColor=color;l.numberOfLines=0;return l;
}
static UIStackView *AccountStack(NSArray *views,BOOL horizontal,CGFloat spacing){
    UIStackView *s=[[UIStackView alloc]initWithArrangedSubviews:views];s.axis=horizontal?UILayoutConstraintAxisHorizontal:UILayoutConstraintAxisVertical;s.spacing=spacing;s.alignment=horizontal?UIStackViewAlignmentCenter:UIStackViewAlignmentFill;return s;
}
@interface DriftAccountsViewController ()
@property(nonatomic) BOOL dark,wide,busy;
@property(nonatomic,copy) NSArray<DriftAccountSummary *> *accounts;
@property(nonatomic,copy,nullable) NSString *selected,*route,*viewed;
@property(nonatomic,strong) UIStackView *body,*header;
@property(nonatomic,strong) UIScrollView *scroll;
@property(nonatomic,strong) UILabel *status;
@property(nonatomic,strong) UITextField *username,*password,*server;
@end
@implementation DriftAccountsViewController
- (instancetype)initWithDark:(BOOL)dark{if((self=[super initWithNibName:nil bundle:nil])){_dark=dark;_accounts=@[];_route=@"accounts";}return self;}
- (UIColor *)ink{return DriftColor(DriftText,self.dark,NO);}
- (UIColor *)muted{return DriftColor(DriftMuted,self.dark,NO);}
- (void)viewDidLoad{
    [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;
    self.header=AccountStack(@[],YES,10);self.scroll=[DriftHintScrollView new];self.scroll.keyboardDismissMode=UIScrollViewKeyboardDismissModeOnDrag;self.scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    self.body=AccountStack(@[],NO,8);self.body.translatesAutoresizingMaskIntoConstraints=NO;[self.scroll addSubview:self.body];
    UIStackView *root=AccountStack(@[self.header,self.scroll],NO,12);root.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:root];
    [NSLayoutConstraint activateConstraints:@[[root.topAnchor constraintEqualToAnchor:self.view.topAnchor],[root.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],[root.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],[root.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],[self.body.topAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.topAnchor],[self.body.bottomAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.bottomAnchor constant:-12],[self.body.leadingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.leadingAnchor],[self.body.trailingAnchor constraintEqualToAnchor:self.scroll.contentLayoutGuide.trailingAnchor],[self.body.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor]]];[self render];
}
- (void)setDriftContentWidth:(CGFloat)width{BOOL wide=width>=600;if(wide==self.wide)return;self.wide=wide;if(self.isViewLoaded&&!self.busy&&[@[@"accounts",@"add"] containsObject:self.route])[self render];}
- (void)applyAccounts:(NSArray *)accounts selected:(NSString *)identifier{self.accounts=[accounts copy];self.selected=[identifier copy];if(self.isViewLoaded&&!self.busy)[self render];}
- (DriftAccountSummary *)account:(NSString *)identifier{for(DriftAccountSummary *a in self.accounts)if([a.identifier isEqual:identifier])return a;return nil;}
- (void)clear:(UIStackView *)s{for(UIView *v in s.arrangedSubviews.copy){[s removeArrangedSubview:v];[v removeFromSuperview];}}
- (void)routeTo:(NSString *)route{if(self.busy)return;self.route=route;self.scroll.contentOffset=CGPointZero;[self render];}
- (UIButton *)button:(NSString *)title id:(NSString *)identifier primary:(BOOL)primary action:(dispatch_block_t)action{
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];b.accessibilityIdentifier=identifier;[b setTitle:NSLocalizedString(title,nil) forState:UIControlStateNormal];[b setTitleColor:DriftColor(primary?DriftPrimaryInk:DriftAccent,self.dark,NO) forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.8;b.contentEdgeInsets=UIEdgeInsetsMake(8,12,8,12);b.layer.cornerRadius=16;if(primary)DriftStylePrimary(b,self.dark,NO);[b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[b addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){if(action)action();}] forControlEvents:UIControlEventTouchUpInside];b.enabled=!self.busy;return b;
}
- (void)section:(NSString *)title{[self.body addArrangedSubview:AccountLabel(NSLocalizedString(title,nil),13,UIFontWeightSemibold,self.muted)];}
- (void)row:(NSString *)title detail:(NSString *)detail icon:(NSString *)icon trail:(NSString *)trail identifier:(NSString *)identifier action:(dispatch_block_t)action{
    UIControl *row=[UIControl new];row.backgroundColor=DriftColor(DriftSurface,self.dark,NO);row.layer.borderColor=DriftColor(DriftBorder,self.dark,NO).CGColor;row.layer.borderWidth=1;row.layer.cornerRadius=20;
    UIView *i=DriftIconWell(icon,self.dark,nil);
    UILabel *t=AccountLabel(trail,13,UIFontWeightSemibold,DriftColor(DriftAccent,self.dark,NO));[t setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *content=AccountStack(@[i,AccountStack(@[AccountLabel(title,14,UIFontWeightSemibold,self.ink),AccountLabel(detail,12,UIFontWeightRegular,self.muted)],NO,3),t],YES,10);content.userInteractionEnabled=NO;content.translatesAutoresizingMaskIntoConstraints=NO;[row addSubview:content];
    [NSLayoutConstraint activateConstraints:@[[content.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:12],[content.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-12],[content.topAnchor constraintEqualToAnchor:row.topAnchor constant:10],[content.bottomAnchor constraintEqualToAnchor:row.bottomAnchor constant:-10],[row.heightAnchor constraintGreaterThanOrEqualToConstant:60]]];row.isAccessibilityElement=YES;row.accessibilityIdentifier=identifier;row.accessibilityLabel=[NSString stringWithFormat:@"%@, %@, %@",title,detail,trail];row.accessibilityTraits=action?UIAccessibilityTraitButton:UIAccessibilityTraitStaticText;row.enabled=action&&!self.busy;
    if(action)[row addAction:[UIAction actionWithHandler:^(__kindof UIAction *a){action();}] forControlEvents:UIControlEventTouchUpInside];[self.body addArrangedSubview:row];
}
- (UITextField *)field:(NSString *)placeholder secure:(BOOL)secure{
    UITextField *f=[UITextField new];f.placeholder=NSLocalizedString(placeholder,nil);f.borderStyle=UITextBorderStyleRoundedRect;f.autocorrectionType=UITextAutocorrectionTypeNo;f.autocapitalizationType=UITextAutocapitalizationTypeNone;f.secureTextEntry=secure;f.textContentType=secure?UITextContentTypePassword:UITextContentTypeUsername;[f.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[self.body addArrangedSubview:f];return f;
}
- (void)back{
    if(self.busy)return;if([self.route isEqual:@"accounts"]){if(self.didReturn)self.didReturn();return;}
    [self routeTo:[@[@"microsoft",@"local",@"demo",@"third"] containsObject:self.route]?@"add":@"accounts"];
}
- (void)render{
    [self clear:self.header];[self clear:self.body];self.username=nil;self.password=nil;self.server=nil;__weak typeof(self) weak=self;
    NSDictionary *titles=@{@"accounts":@"Accounts",@"add":@"Add account",@"microsoft":@"Sign in",@"local":@"Offline account",@"demo":@"Minecraft demo",@"third":@"Third-party sign-in",@"details":@"Account details",@"avatar":@"Avatar"};
    UILabel *title=AccountLabel(NSLocalizedString(titles[self.route]?:@"Accounts",nil),25,UIFontWeightBold,self.ink);
    UIButton *back=[self button:@"‹" id:@"drift.accounts.back" primary:NO action:^{[weak back];}];back.accessibilityLabel=NSLocalizedString(@"Back",nil);DriftApplyActionGlyph(back,@"back",17,YES);[back setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[back.widthAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[self.header addArrangedSubview:back];[self.header addArrangedSubview:title];
    if([self.route isEqual:@"accounts"]){
        UIButton *add=[self button:@"Add account" id:@"drift.accounts.add" primary:YES action:^{[weak routeTo:@"add"];}];DriftApplyActionGlyph(add,@"plus",15,NO);[add setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];[add setContentCompressionResistancePriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisHorizontal];[self.header addArrangedSubview:add];
        [self.body addArrangedSubview:AccountLabel(NSLocalizedString(@"Choose the identity used to launch Minecraft.",nil),13,UIFontWeightRegular,self.muted)];
        [self section:@"Available accounts"];NSUInteger availableStart=self.body.arrangedSubviews.count;if(!self.accounts.count)[self.body addArrangedSubview:AccountLabel(NSLocalizedString(@"No saved accounts",nil),14,UIFontWeightRegular,self.muted)];
        for(DriftAccountSummary *a in self.accounts){NSString *identity=[a.identifier copy];BOOL selected=[identity isEqual:self.selected];[self row:a.name detail:[NSString stringWithFormat:@"%@ · %@",a.kind,a.status] icon:@"account" trail:selected?@"✓":@"›" identifier:[@"drift.accounts.select." stringByAppendingString:identity] action:^{[weak select:identity];}];}
        if(self.wide&&self.accounts.count>1)DriftPairTrailingRows(self.body,availableStart);
        [self section:@"Account settings"];NSUInteger settingsStart=self.body.arrangedSubviews.count;
        [self row:@"Customize avatar" detail:@"Image, crop, or reset" icon:@"image" trail:@"›" identifier:@"drift.accounts.avatar" action:self.selected.length?(dispatch_block_t)^{weak.viewed=weak.selected;[weak routeTo:@"avatar"];}:(dispatch_block_t)nil];
        [self row:@"Account details" detail:@"Access and sign-in status" icon:@"shield" trail:@"›" identifier:@"drift.accounts.details" action:self.selected.length?(dispatch_block_t)^{weak.viewed=weak.selected;[weak routeTo:@"details"];}:(dispatch_block_t)nil];
        if(self.wide)DriftPairTrailingRows(self.body,settingsStart);
    }else if([self.route isEqual:@"add"]){
        NSArray *choices=@[@[@"Microsoft",@"Sign in with Microsoft",@"account",@"microsoft"],@[@"Local account",@"Offline play",@"account",@"local"],@[@"Demo account",@"Try Minecraft demo mode",@"play",@"demo"],@[@"Third-party account",@"Custom authentication server",@"globe",@"third"]];
        NSUInteger choicesStart=self.body.arrangedSubviews.count;for(NSArray *choice in choices){NSString *route=choice[3];[self row:choice[0] detail:choice[1] icon:choice[2] trail:@"›" identifier:[@"drift.accounts.kind." stringByAppendingString:route] action:^{[weak routeTo:route];}];}
        if(self.wide)DriftPairTrailingRows(self.body,choicesStart);
    }else if([self.route isEqual:@"details"]){
        DriftAccountSummary *a=[self account:self.viewed];if(!a)return;[self row:a.kind detail:a.status icon:@"shield" trail:@"" identifier:@"drift.accounts.info" action:nil];[self row:a.gamertag.length?a.gamertag:a.name detail:@"Account identity" icon:@"account" trail:@"" identifier:@"drift.accounts.identity" action:nil];
        [self.body addArrangedSubview:[self button:@"Sign out" id:@"drift.accounts.signout" primary:NO action:^{[weak confirmSignOut:a.identifier];}]];
    }else if([self.route isEqual:@"avatar"]){
        DriftAccountSummary *a=[self account:self.viewed];if(!a)return;
        UIImageView *avatar=[[UIImageView alloc]initWithImage:a.avatar?:DriftActionGlyph(@"account",45)];avatar.contentMode=UIViewContentModeScaleAspectFit;avatar.tintColor=self.ink;[avatar.heightAnchor constraintEqualToConstant:92].active=YES;[self.body addArrangedSubview:avatar];
        for(NSArray *item in @[@[@"Choose photo",@"photo",@"image"],@[@"Choose file",@"file",@"folder"],@[@"Reset avatar",@"reset",@"refresh"]]){NSString *action=item[1];[self row:item[0] detail:@"" icon:item[2] trail:@"›" identifier:[@"drift.accounts.avatar." stringByAppendingString:action] action:^{if(weak.avatarAction)weak.avatarAction(a.identifier,action);}];}
    }else{
        BOOL local=[self.route isEqual:@"local"],third=[self.route isEqual:@"third"],demo=[self.route isEqual:@"demo"];
        if(local){[self.body addArrangedSubview:AccountLabel(@"Offline mode: multiplayer authentication may not be available.",14,UIFontWeightRegular,self.muted)];self.username=[self field:@"Username" secure:NO];}
        else if(third){self.server=[self field:@"HTTPS authentication server" secure:NO];self.server.keyboardType=UIKeyboardTypeURL;self.server.textContentType=UITextContentTypeURL;self.username=[self field:@"Account name" secure:NO];self.password=[self field:@"Password" secure:YES];}
        else [self.body addArrangedSubview:AccountLabel(demo?@"Continue with Microsoft to verify demo eligibility.":@"Continue securely using the system sign-in sheet.",14,UIFontWeightRegular,self.muted)];
        [self.body addArrangedSubview:[self button:local?@"Add local account":third?@"Continue":@"Continue with Microsoft" id:@"drift.accounts.continue" primary:YES action:^{[weak submit];}]];
    }
    self.status=AccountLabel(@"",13,UIFontWeightRegular,self.muted);[self.body addArrangedSubview:self.status];
}
- (DriftAccountResult)result{
    __weak typeof(self) weak=self;return ^(BOOL terminal,NSString *message){dispatch_block_t update=^{if(!weak)return;if(!terminal){weak.status.text=message;return;}weak.busy=NO;if(!message.length)weak.route=@"accounts";[weak render];weak.status.text=message?:@"";};if(NSThread.isMainThread)update();else dispatch_async(dispatch_get_main_queue(),update);};
}
- (void)select:(NSString *)identity{if(self.busy||!self.selectAccount)return;self.busy=YES;[self render];self.status.text=@"Verifying account…";self.selectAccount(identity,[self result]);}
- (void)submit{
    if(self.busy||!self.signIn)return;NSString *kind=self.route,*name=self.username.text?:@"",*password=self.password.text?:@"",*server=self.server.text?:@"";
    if(([kind isEqual:@"local"]&&(name.length<3||name.length>16))||([kind isEqual:@"third"]&&(!name.length||!password.length||![NSURL URLWithString:server].host.length||![[NSURL URLWithString:server].scheme.lowercaseString isEqual:@"https"]))){self.status.text=@"Check the account information.";return;}
    [self.view endEditing:YES];self.busy=YES;[self render];self.status.text=@"Signing in…";self.signIn(kind,@{@"name":name,@"password":password,@"server":server},[self result]);
}
- (void)confirmSignOut:(NSString *)identity{
    if(self.busy||!self.signOut)return;UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Sign out?" message:@"Remove this saved account from Air?" preferredStyle:UIAlertControllerStyleAlert];[alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];__weak typeof(self) weak=self;[alert addAction:[UIAlertAction actionWithTitle:@"Sign out" style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *a){if(!weak)return;weak.busy=YES;[weak render];weak.signOut(identity,[weak result]);}]];[self presentViewController:alert animated:YES completion:nil];
}
@end
