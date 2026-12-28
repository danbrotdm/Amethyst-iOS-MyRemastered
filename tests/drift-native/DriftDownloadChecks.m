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

static DriftDownloadRecord *Record(NSString *identifier,NSString *status,BOOL active,BOOL success){
    DriftDownloadRecord *r=[DriftDownloadRecord new];r.identifier=identifier;r.name=identifier;r.status=status;r.active=active;r.successful=success;return r;
}
static BOOL HasRecord(NSArray<UIView *> *rows,NSString *name){
    for(UIView *row in rows)if([row.accessibilityLabel hasPrefix:[name stringByAppendingString:@","]])return YES;
    return NO;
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
    // The approved V12 wide layout places the meter and controls side by side.
    if(center.view.bounds.size.width>=600){
        UIView *meter=Matches(center.view,@"drift.download.progress-description").firstObject;
        CGRect meterFrame=[meter convertRect:meter.bounds toView:center.view],pauseFrame=[pause convertRect:pause.bounds toView:center.view];
        Require(CGRectGetMaxX(meterFrame)<=CGRectGetMinX(pauseFrame)+1&&CGRectIntersectsRect(CGRectMake(meterFrame.origin.x,meterFrame.origin.y,center.view.bounds.size.width,meterFrame.size.height),pauseFrame),[NSString stringWithFormat:@"Landscape meter and controls must share a row: width %.1f meter %@ pause %@",center.view.bounds.size.width,NSStringFromCGRect(meterFrame),NSStringFromCGRect(pauseFrame)]);
    }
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

    // A completed manager entry is also kept in persisted history. The center
    // must not turn the entire manager snapshot into full-size cards.
    DriftDownloadRecord *first=Record(@"fixture-transfer",@"Downloading",YES,NO);first.canPause=YES;first.progress=.65;first.detail=@"65 MB / 100 MB";
    DriftDownloadRecord *second=Record(@"Second active",@"Paused",YES,NO);second.canResume=YES;
    DriftDownloadRecord *completed=Record(@"Completed task",@"Completed",NO,YES);completed.canRemove=YES;
    DriftDownloadRecord *failed=Record(@"Failed task",@"Failed",NO,NO);failed.canRetry=YES;failed.canRemove=YES;
    DriftDownloadRecord *recent=Record(@"Earlier download",@"Completed",NO,YES);
    NSArray *historyRecords=@[completed,recent,Record(@"Old download",@"Completed",NO,YES)];
    [center applyTransfers:@[first,second,completed,failed] history:historyRecords];
    [center.view layoutIfNeeded];
    Require(Matches(center.view,@"drift.download.transfer-card").count==1,@"Center must show one summary despite concurrent, completed and retryable tasks");
    Require(Matches(center.view,@"drift.download.history-pill").count==2,@"Mixed snapshot must retain two recent pills");
    UIButton *queue=FindButton(center.view,@"All transfers");Require(queue!=nil,@"Concurrent and failed tasks need an explicit queue route");
    [queue sendActionsForControlEvents:UIControlEventTouchUpInside];[center.view layoutIfNeeded];
    Require(Matches(center.view,@"drift.download.transfer-card").count==4,@"Queue lost manager tasks");
    __block BOOL retried=NO;center.didAct=^(DriftTransferAction action,NSString *identifier){retried=action==DriftTransferRetry&&[identifier isEqualToString:@"Failed task"];};
    [FindButton(center.view,@"Retry") sendActionsForControlEvents:UIControlEventTouchUpInside];Require(retried,@"Failed entry cannot retry with its real identifier");center.didAct=nil;
    [FindButton(center.view,@"Back") sendActionsForControlEvents:UIControlEventTouchUpInside];

    [center applyTransfers:@[completed,recent] history:historyRecords];[center.view layoutIfNeeded];
    Require(Matches(center.view,@"drift.download.transfer-card").count==1,@"No-active state must have one last-transfer summary");
    NSArray *recentRows=Matches(center.view,@"drift.download.history-pill");
    Require(recentRows.count==2&&!HasRecord(recentRows,@"Completed task"),@"Last transfer must not be duplicated in recents");
    [FindButton(center.view,@"View all") sendActionsForControlEvents:UIControlEventTouchUpInside];
    Require(HasRecord(Matches(center.view,@"drift.download.history-pill"),@"Completed task"),@"History must retain the summarized completed task");
    [FindButton(center.view,@"Back") sendActionsForControlEvents:UIControlEventTouchUpInside];

    [center applyTransfers:@[] history:historyRecords];[center.view layoutIfNeeded];
    Require(Matches(center.view,@"drift.download.transfer-card").count==1,@"Persisted last transfer must remain visible after manager empties");
    UIControl *last=Matches(center.view,@"drift.download.transfer").firstObject;
    [last sendActionsForControlEvents:UIControlEventTouchUpInside];
    [center applyTransfers:@[] history:historyRecords];
    Require(Matches(center.view,@"drift.download.history-pill").count==0,@"Persisted summary detail must survive refresh");
    [FindButton(center.view,@"Back") sendActionsForControlEvents:UIControlEventTouchUpInside];

    // Restore the initial fixture for the standard screenshot.
    first.name=@"Minecraft 26.4";first.canCancel=YES;
    NSMutableArray *restored=[NSMutableArray array];for(NSString *name in @[@"Java 21",@"Fabric Loader",@"Resource pack"])[restored addObject:Record(name,@"Completed",NO,YES)];
    [center applyTransfers:@[first] history:restored];
}
