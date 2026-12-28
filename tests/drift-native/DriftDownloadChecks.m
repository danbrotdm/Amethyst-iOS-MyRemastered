#import <UIKit/UIKit.h>
#import "../../Natives/Drift/DriftDownloadCenterViewController.h"

static void Require(BOOL condition,NSString *message){if(!condition)@throw [NSException exceptionWithName:@"DriftDownloadsCheck" reason:message userInfo:nil];}
static void Find(UIView *view,NSString *identifier,NSMutableArray<UIView *> *matches){
    if([view.accessibilityIdentifier isEqual:identifier])[matches addObject:view];
    for(UIView *v in view.subviews)Find(v,identifier,matches);
}
static NSArray *Matches(UIView *view,NSString *identifier){NSMutableArray *m=[NSMutableArray array];Find(view,identifier,m);return m;}
static UIButton *FindButton(UIView *view,NSString *title){
    if([view isKindOfClass:UIButton.class]&&[((UIButton *)view) titleForState:UIControlStateNormal]&&[[((UIButton *)view) titleForState:UIControlStateNormal] isEqualToString:title])return (UIButton *)view;
    for(UIView *v in view.subviews){UIButton *b=FindButton(v,title);if(b)return b;}return nil;
}

void DriftCheckDownloads(DriftDownloadCenterViewController *center){
    [center.view layoutIfNeeded];
    NSArray *pills=Matches(center.view,@"drift.download.history-pill");
    Require(pills.count==2,@"Expected two history pills");
    UIView *a=pills[0],*b=pills[1];
    CGRect ar=[a convertRect:a.bounds toView:center.view],br=[b convertRect:b.bounds toView:center.view];
    Require(fabs(ar.origin.x-br.origin.x)<1&&fabs(ar.size.width-br.size.width)<1,@"History must be one column");
    Require(ar.size.width>center.view.bounds.size.width-4&&CGRectGetMaxY(ar)<CGRectGetMinY(br),@"History rows must be full-width stacked pills");
    Require(ar.size.height>=44&&br.size.height>=44,@"History row touch targets too small");
    Require(Matches(center.view,@"drift.download.transfer-card").count==1,@"Missing transfer card");
    UIButton *pause=FindButton(center.view,@"Pause");
    Require(pause!=nil&&pause.bounds.size.height>=44,@"Missing valid Pause action");
    __block BOOL dispatched=NO;
    center.didAct=^(DriftTransferAction action,NSString *identifier){dispatched=action==DriftTransferPause&&[identifier isEqualToString:@"fixture-transfer"];};
    [pause sendActionsForControlEvents:UIControlEventTouchUpInside];Require(dispatched,@"Pause did not dispatch fixture identity");
    center.didAct=nil;
    UIButton *history=FindButton(center.view,@"View all");
    Require(history!=nil,@"Missing View all action");
    [history sendActionsForControlEvents:UIControlEventTouchUpInside];[center.view layoutIfNeeded];
    Require(Matches(center.view,@"drift.download.history-pill").count==3,@"History route lost records");
    [FindButton(center.view,@"Back") sendActionsForControlEvents:UIControlEventTouchUpInside];[center.view layoutIfNeeded];
    Require(Matches(center.view,@"drift.download.history-pill").count==2,@"Back failed to restore Download Center");
    UIControl *transfer=Matches(center.view,@"drift.download.transfer").firstObject;
    Require(transfer!=nil,@"Missing task detail entry");
    [transfer sendActionsForControlEvents:UIControlEventTouchUpInside];[center.view layoutIfNeeded];
    Require(Matches(center.view,@"drift.download.history-pill").count==0,@"Task detail did not open");
    [FindButton(center.view,@"Back") sendActionsForControlEvents:UIControlEventTouchUpInside];[center.view layoutIfNeeded];
    Require(Matches(center.view,@"drift.download.history-pill").count==2,@"Task detail back failed");
}
