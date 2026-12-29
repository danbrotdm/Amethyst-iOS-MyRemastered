#import "../../Natives/Drift/DriftResourceManagerViewController.h"
static void Require(BOOL ok,NSString *reason){if(!ok)@throw [NSException exceptionWithName:@"DriftResource" reason:reason userInfo:nil];}
static UIView *Find(UIView *v,NSString *identifier){if([v.accessibilityIdentifier isEqual:identifier])return v;for(UIView *child in v.subviews){UIView *found=Find(child,identifier);if(found)return found;}return nil;}
static void Tap(UIView *v,NSString *identifier){UIControl *c=(UIControl *)Find(v,identifier);Require([c isKindOfClass:UIControl.class],[@"Missing control " stringByAppendingString:identifier]);[c sendActionsForControlEvents:UIControlEventTouchUpInside];}
DriftResourceManagerViewController *DriftResourceFixture(void){
    DriftResourceManagerViewController *vc=[[DriftResourceManagerViewController alloc]initWithTitle:@"Mods" profileName:@"Fabric" kind:@"mod" dark:YES];
    NSMutableArray *records=[@[@{@"id":@"mods/sodium.jar",@"name":@"Sodium",@"filename":@"sodium.jar",@"detail":@"Enabled · Fabric",@"canToggle":@YES},@{@"id":@"mods/lithium.jar",@"name":@"Lithium",@"filename":@"lithium.jar",@"detail":@"Enabled",@"canToggle":@YES}] mutableCopy];
    vc.fetch=^(DriftResourceListReply reply){reply(records,nil);};vc.mutate=^(NSString *identifier,BOOL remove,DriftResourceReply reply){if([identifier isEqual:@"mods/sodium.jar"]&&!remove){NSMutableDictionary *r=[records[0] mutableCopy];r[@"detail"]=@"Disabled · Fabric";records[0]=r;reply(nil);}else reply(@"Unexpected resource operation");};
    vc.checkUpdates=^(DriftResourceListReply reply){reply(records,nil);};return vc;
}
void DriftCheckResources(DriftResourceManagerViewController *vc,BOOL detail){
    UIView *v=vc.view;Require(Find(v,@"drift.resources.row.mods/sodium.jar")&&Find(v,@"drift.resources.row.mods/lithium.jar"),@"Exact resource rows required");
    UISearchTextField *search=(UISearchTextField *)Find(v,@"drift.resources.search");search.text=@"Sodium";[search sendActionsForControlEvents:UIControlEventEditingChanged];Require(!Find(v,@"drift.resources.row.mods/lithium.jar"),@"Resource search should filter unrelated item");
    Tap(v,@"drift.resources.row.mods/sodium.jar");Require(Find(v,@"drift.resources.status")&&Find(v,@"drift.resources.remove"),@"Resource detail actions missing");
    Tap(v,@"drift.resources.status");Require(Find(v,@"drift.resources.row.mods/sodium.jar"),@"Resource mutation should refresh exact list");
    search.text=@"";[search sendActionsForControlEvents:UIControlEventEditingChanged];if(detail)Tap(v,@"drift.resources.row.mods/sodium.jar");
}
