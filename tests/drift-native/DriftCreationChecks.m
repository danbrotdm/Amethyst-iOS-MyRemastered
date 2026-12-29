#import <UIKit/UIKit.h>
#import "../../Natives/Drift/DriftCreateInstanceViewController.h"
static void Require(BOOL ok,NSString *reason){if(!ok)@throw [NSException exceptionWithName:@"DriftCreationCheck" reason:reason userInfo:nil];}
static UIControl *Find(UIView *v,NSString *identifier){
 if([v.accessibilityIdentifier isEqual:identifier]&&[v isKindOfClass:UIControl.class])return (UIControl *)v;
 for(UIView *child in v.subviews){UIControl *r=Find(child,identifier);if(r)return r;}return nil;
}
static void Tap(UIView *v,NSString *identifier){UIControl *b=Find(v,identifier);Require(b!=nil,[@"Missing " stringByAppendingString:identifier]);[b sendActionsForControlEvents:UIControlEventTouchUpInside];}
DriftCreateInstanceViewController *DriftCreationFixture(void){
 DriftCreateInstanceViewController *vc=[[DriftCreateInstanceViewController alloc]initWithDark:YES version:nil];
 vc.fetchVersions=^(void (^reply)(NSArray<DriftCatalogRecord *> *,NSError *)){reply([DriftCatalogRecord versions:@[@{@"id":@"26.4",@"type":@"release"},@{@"id":@"1.21.1",@"type":@"release"}] query:@"" filter:0],nil);};
 return vc;
}
void DriftCheckCreation(DriftCreateInstanceViewController *vc){
 __block BOOL created=NO;vc.createVanilla=^(NSString *name,DriftCatalogRecord *version,void (^reply)(NSString *,NSError *)){created=[name isEqual:@"Fixture instance"]&&[version.identifier isEqual:@"1.21.1"];reply(@"new-fixture-id",nil);};
 UIView *v=vc.view;
 Tap(v,@"drift.create.review");Require(!Find(v,@"drift.create.confirm"),@"Missing version/name must not reach confirm");
 Tap(v,@"drift.create.version");Tap(v,@"drift.create.version.1.21.1");
 ((UITextField *)Find(v,@"drift.create.name")).text=@"Fixture instance";
 Tap(v,@"drift.create.review");Require(!created,@"Review must not create a profile");
 Tap(v,@"drift.create.confirm");Require(created,@"Confirm must dispatch exact picked game version and name");
 [v layoutIfNeeded];
}
DriftModpackReviewViewController *DriftModpackFixture(void){
 DriftModpackReviewViewController *vc=[[DriftModpackReviewViewController alloc]initWithDark:YES];
 vc.loadInfo=^(void (^reply)(NSDictionary *,NSError *)){reply(@{@"id":@"fixture-pack",@"name":@"Example modpack",@"minecraftVersion":@"1.21.1",@"loader":@"Fabric",@"loaderVersion":@"0.16.0"},nil);};return vc;
}
void DriftCheckModpackReview(DriftModpackReviewViewController *vc){
 __block BOOL imported=NO;vc.importInfo=^(NSDictionary *info,void (^reply)(NSError *)){imported=[info[@"id"] isEqual:@"fixture-pack"];reply(nil);};
 Require(!imported&&Find(vc.view,@"drift.modpack.confirm"),@"Parsed manifest review must not auto-import");Tap(vc.view,@"drift.modpack.confirm");Require(imported,@"Confirm must dispatch exact reviewed pack");
}
