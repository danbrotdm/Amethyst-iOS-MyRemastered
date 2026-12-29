#import "../../Natives/Drift/DriftRouteStack.h"
static void Require(BOOL ok,NSString *reason){if(!ok)@throw [NSException exceptionWithName:@"DriftRouteStack" reason:reason userInfo:nil];}
void DriftCheckRouteStack(void){
    DriftShellViewController *shell=[[DriftShellViewController alloc]initWithTitles:@[@"Home",@"Downloads",@"AI",@"Instances",@"Settings"] liquid:NO dark:YES];
    NSMutableArray<UIViewController *> *roots=[NSMutableArray array];for(NSUInteger i=0;i<5;i++)[roots addObject:[UIViewController new]];
    DriftRouteStack *stack=[[DriftRouteStack alloc]initWithShell:shell roots:roots];[shell loadViewIfNeeded];
    Require(shell.allDestinationsRegistered&&shell.visibleDestination==roots[0]&&shell.childViewControllers.count==1,@"Exactly one native route mounted");
    UIViewController *account=[UIViewController new];Require([stack push:account tab:0]&&shell.visibleDestination==account&&roots[0].parentViewController==nil,@"Native account replaces Home without a hidden child");
    UIViewController *detail=[UIViewController new];Require([stack push:detail tab:3]&&shell.visibleDestination==detail&&account.parentViewController==nil,@"Switching tab unmounts previous content");
    Require([shell selectDestination:0]&&shell.visibleDestination==account,@"Returning to tab must preserve its route");
    Require([stack popTab:0]&&shell.visibleDestination==roots[0],@"Back restores the same Home controller");
    Require([stack resetTab:3]&&shell.visibleDestination==roots[3]&&shell.childViewControllers.count==1,@"Reset restores the actual root and mounts only one controller");
    Require(![stack push:roots[2] tab:0],@"A controller must not appear in multiple tab stacks");
}
