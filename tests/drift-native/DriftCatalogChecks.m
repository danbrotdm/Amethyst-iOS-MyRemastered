#import <UIKit/UIKit.h>
#import "../../Natives/Drift/DriftCatalogViewController.h"
#import "../../Natives/Drift/DriftDownloadTabViewController.h"
static void Require(BOOL ok,NSString *reason){if(!ok)@throw [NSException exceptionWithName:@"DriftCatalogCheck" reason:reason userInfo:nil];}
void DriftCheckCatalogData(void){
    NSDictionary *raw=@{@"id":@"42",@"title":@"Same name",@"description":@"description",@"apiSource":@2,@"projectType":@"mod"};
    DriftCatalogRecord *result=[DriftCatalogRecord project:raw requestedSource:DriftCatalogCurseForge];
    Require([result.identifier isEqual:@"42"]&&result.source==DriftCatalogCurseForge&&[result.raw isEqual:raw],@"Catalog identity and source must travel together");
    Require([DriftCatalogRecord project:raw requestedSource:DriftCatalogModrinth]==nil,@"Reject mismatched provider data");
    NSArray *manifest=@[@{@"id":@"26.4",@"type":@"release"},@{@"id":@"26.5-snapshot",@"type":@"snapshot"},@{@"id":@"a1.2",@"type":@"old_alpha"},@{@"type":@"release"}];
    Require([DriftCatalogRecord versions:manifest query:@"26" filter:1].count==1,@"Version prefix and release filter must both apply");
    Require([DriftCatalogRecord versions:manifest query:@"" filter:3].count==1,@"Old release filter must accept alpha/beta");
    Require([DriftCatalogRecord versions:manifest query:@"" filter:0].count==3,@"Malformed manifest entry must not become a row");
}
static UIView *FindCatalogView(UIView *view,NSString *identifier){
    if([view.accessibilityIdentifier isEqual:identifier])return view;
    for(UIView *v in view.subviews){UIView *found=FindCatalogView(v,identifier);if(found)return found;}return nil;
}
void DriftCheckCatalog(DriftCatalogViewController *controller){
    [controller.view layoutIfNeeded];
    Require(controller.records.count==3,@"Fixture versions should render");
    UIView *row=FindCatalogView(controller.view,@"drift.catalog.row");UIView *arrow=FindCatalogView(row,@"drift.catalog.chevron");
    Require(row&&arrow&&CGRectGetMaxX([arrow convertRect:arrow.bounds toView:row])>=row.bounds.size.width-20,@"Catalog chevron must align with the trailing edge");
    if(controller.view.bounds.size.width>=600){
        UIView *search=FindCatalogView(controller.view,@"drift.catalog.search"),*center=FindCatalogView(controller.view,@"drift.catalog.center");
        CGRect searchFrame=[search convertRect:search.bounds toView:controller.view],centerFrame=[center convertRect:center.bounds toView:controller.view];
        Require(searchFrame.size.width<=226&&fabs(CGRectGetMidY(searchFrame)-CGRectGetMidY(centerFrame))<3,@"Wide catalog should use compact search in top toolbar");
    }
    // Hold two responses; a late old category result must never replace the current list.
    DriftCatalogFetch fixture=controller.fetch;
    NSMutableArray *replies=[NSMutableArray array],*requests=[NSMutableArray array];
    controller.fetch=^(DriftCatalogRequest *request,DriftCatalogReply reply){[requests addObject:request];[replies addObject:[reply copy]];};
    [controller selectCategory:@"mod"];[controller selectCategory:@"shader"];
    Require(requests.count==2,@"Each category transition must fetch its own query");
    DriftCatalogRecord *fresh=[DriftCatalogRecord project:@{@"id":@"shader-a",@"title":@"Shader A",@"apiSource":@1,@"projectType":@"shader"} requestedSource:DriftCatalogModrinth];
    DriftCatalogRecord *old=[DriftCatalogRecord project:@{@"id":@"mod-a",@"title":@"Mod A",@"apiSource":@1,@"projectType":@"mod"} requestedSource:DriftCatalogModrinth];
    ((DriftCatalogReply)replies[1])(@[fresh],NO,nil);((DriftCatalogReply)replies[0])(@[old],NO,nil);
    Require(controller.records.count==1&&[controller.records.firstObject.identifier isEqual:@"shader-a"],@"Stale response must not overwrite a newer category");
    [controller selectCategory:@"world"];
    Require(((DriftCatalogRequest *)requests.lastObject).source==DriftCatalogCurseForge,@"Worlds cannot issue unsupported Modrinth queries");
    ((DriftCatalogReply)replies.lastObject)(@[],NO,nil);
    Require(controller.records.count==0&&!controller.loading,@"Empty completed result is terminal, not loading");
    controller.fetch=fixture;[controller selectCategory:@"versions"];
}

static UIControl *FindControl(UIView *v,NSString *identifier){
    if([v.accessibilityIdentifier isEqual:identifier]&&[v isKindOfClass:UIControl.class])return (UIControl *)v;
    for(UIView *child in v.subviews){UIControl *found=FindControl(child,identifier);if(found)return found;}return nil;
}
void DriftCheckCatalogNavigation(DriftDownloadTabViewController *tab,DriftCatalogViewController *catalog,DriftDownloadCenterViewController *center){
    UIControl *entry=FindControl(catalog.view,@"drift.catalog.center");Require(entry!=nil,@"Missing Download Center action");
    [entry sendActionsForControlEvents:UIControlEventTouchUpInside];Require(tab.showingCenter&&center.view.superview==tab.view,@"Download Center must open inside the existing tab");
    [FindControl(center.view,@"drift.download.back") sendActionsForControlEvents:UIControlEventTouchUpInside];
    Require(!tab.showingCenter&&catalog.view.superview==tab.view&&catalog.records.count==3,@"Back must restore the same catalog query and results");
}
