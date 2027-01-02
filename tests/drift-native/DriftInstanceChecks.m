#import <UIKit/UIKit.h>
#import "../../Natives/Drift/DriftInstancesViewController.h"
static void Require(BOOL ok,NSString *reason){if(!ok)@throw [NSException exceptionWithName:@"DriftInstanceCheck" reason:reason userInfo:nil];}
static void Find(UIView *v,NSString *idString,NSMutableArray *out){
    if([v.accessibilityIdentifier isEqual:idString])[out addObject:v];
    for(UIView *child in v.subviews)Find(child,idString,out);
}
static NSArray *Matches(UIView *v,NSString *identifier){NSMutableArray *r=[NSMutableArray array];Find(v,identifier,r);return r;}
void DriftCheckInstances(DriftInstancesViewController *controller){
    [controller.view layoutIfNeeded];
    NSArray *rows=Matches(controller.view,@"drift.instance.row");
    Require(rows.count==3,@"Instance screen must show all three fixture profiles");
    Require(Matches(controller.view,@"drift.instance.create").count==1,@"Instances must have one New Instance action");
    UIControl *row=rows.firstObject;
    Require(row.bounds.size.height>=44,@"Instance touch target must be at least 44pt");
    [row sendActionsForControlEvents:UIControlEventTouchUpInside];
    Require(Matches(controller.view,@"drift.instance.play").count==1,@"Instance row must open overview with Play");
    [controller.view layoutIfNeeded];
    UIView *back=Matches(controller.view,@"drift.instance.back").firstObject,*play=Matches(controller.view,@"drift.instance.play").firstObject,*options=Matches(controller.view,@"drift.instance.options").firstObject;
    Require(back.bounds.size.width>=44&&back.bounds.size.width<=45&&options.bounds.size.width>=44&&options.bounds.size.width<=45,@"Overview header controls must stay compact");
    Require(play.bounds.size.width>=110&&play.bounds.size.height>=44,@"Play must be a proper primary action, not a tiny chip");
    __block NSString *actionIdentifier=nil;
    controller.didAct=^(DriftInstanceAction action,NSString *identifier,NSString *route){if(action==DriftInstancePlay)actionIdentifier=identifier;};
    [Matches(controller.view,@"drift.instance.play").firstObject sendActionsForControlEvents:UIControlEventTouchUpInside];
    Require([actionIdentifier isEqual:@"fabric-profile"],@"Play must target looked-at instance, not currently selected profile");
    controller.didAct=nil;
    [Matches(controller.view,@"drift.instance.back").firstObject sendActionsForControlEvents:UIControlEventTouchUpInside];
    UISearchTextField *search=Matches(controller.view,@"drift.instance.search").firstObject;
    search.text=@"Fabric";[search sendActionsForControlEvents:UIControlEventEditingChanged];
    Require(Matches(controller.view,@"drift.instance.row").count==1,@"Search should filter existing records");
    search.text=@"";[search sendActionsForControlEvents:UIControlEventEditingChanged];
    Require(Matches(controller.view,@"drift.instance.row").count==3,@"Clearing search must restore rows");
}
