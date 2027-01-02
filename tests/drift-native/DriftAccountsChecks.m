#import "../../Natives/Drift/DriftAccountsViewController.h"
static void Require(BOOL ok,NSString *reason){if(!ok)@throw [NSException exceptionWithName:@"DriftAccountCheck" reason:reason userInfo:nil];}
static UIView *Find(UIView *v,NSString *identifier){
    if([v.accessibilityIdentifier isEqual:identifier])return v;for(UIView *child in v.subviews){UIView *found=Find(child,identifier);if(found)return found;}return nil;
}
static void Tap(UIView *v,NSString *identifier){UIControl *c=(UIControl *)Find(v,identifier);Require([c isKindOfClass:UIControl.class],[@"Missing control " stringByAppendingString:identifier]);[c sendActionsForControlEvents:UIControlEventTouchUpInside];}
DriftAccountsViewController *DriftAccountsFixture(void){
    DriftAccountsViewController *vc=[[DriftAccountsViewController alloc]initWithDark:YES];
    DriftAccountSummary *a=[DriftAccountSummary summaryWithIdentifier:@"account-ms" record:@{@"username":@"Sample player",@"xuid":@"fixture",@"accessToken":@"test-token-never-display"}];
    DriftAccountSummary *b=[DriftAccountSummary summaryWithIdentifier:@"account-local" record:@{@"username":@"Offline profile"}];
    [vc applyAccounts:@[a,b] selected:a.identifier];return vc;
}
void DriftCheckAccounts(DriftAccountsViewController *vc,BOOL showAdd){
    UIView *v=vc.view;Require(Find(v,@"drift.accounts.add")!=nil,@"Single Add account action missing");
    Require(Find(v,@"drift.accounts.select.account-ms")!=nil&&Find(v,@"drift.accounts.select.account-local")!=nil,@"Account identifiers must stay distinct");
    [v layoutIfNeeded];
    if(v.bounds.size.width>=600){
        UIView *a=Find(v,@"drift.accounts.select.account-ms"),*b=Find(v,@"drift.accounts.select.account-local");
        UIView *c=Find(v,@"drift.accounts.avatar"),*d=Find(v,@"drift.accounts.details");
        CGRect ar=[a convertRect:a.bounds toView:v],br=[b convertRect:b.bounds toView:v],cr=[c convertRect:c.bounds toView:v],dr=[d convertRect:d.bounds toView:v];
        Require(fabs(ar.origin.y-br.origin.y)<1&&CGRectGetMaxX(ar)<=CGRectGetMinX(br)&&fabs(cr.origin.y-dr.origin.y)<1,@"Landscape account groups must pair logically, with equal aligned rows");
    }
    DriftAccountSummary *third=[DriftAccountSummary summaryWithIdentifier:@"third" record:@{@"username":@"Same name",@"clientToken":@"fixture"}];Require([third.kind isEqual:@"Third-party"],@"Third-party with no expiration must not be local");
    Require([DriftAccountSummary summaryWithIdentifier:@"bad" record:@{}]==nil,@"Corrupt account should not be shown");
    __block NSString *selected=nil;
    vc.selectAccount=^(NSString *identity,DriftAccountResult result){selected=identity;result(NO,@"Working");result(YES,@"Fixture failure");};
    Tap(v,@"drift.accounts.select.account-local");Require([selected isEqual:@"account-local"],@"Exact account selection not dispatched");
    Require(Find(v,@"drift.accounts.add")!=nil&&[(UIControl *)Find(v,@"drift.accounts.add") isEnabled],@"Failed sign-in must restore interaction");
    Tap(v,@"drift.accounts.add");Require(Find(v,@"drift.accounts.kind.microsoft")&&Find(v,@"drift.accounts.kind.local")&&Find(v,@"drift.accounts.kind.demo")&&Find(v,@"drift.accounts.kind.third"),@"Account choices incomplete");
    Tap(v,@"drift.accounts.kind.local");Require(Find(v,@"drift.accounts.continue")!=nil,@"Native local account form missing");
    Tap(v,@"drift.accounts.back");if(!showAdd)Tap(v,@"drift.accounts.back");vc.selectAccount=nil;
}
