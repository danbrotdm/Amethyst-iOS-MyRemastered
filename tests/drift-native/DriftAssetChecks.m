#import <UIKit/UIKit.h>
#import "../../Natives/Drift/DriftAssetDetailViewController.h"
#import "../../Natives/Drift/DriftDownloadTabViewController.h"
static void Require(BOOL ok,NSString *reason){if(!ok)@throw [NSException exceptionWithName:@"DriftAssetCheck" reason:reason userInfo:nil];}
static UIControl *Find(UIView *v,NSString *identifier){
    if([v.accessibilityIdentifier isEqual:identifier]&&[v isKindOfClass:UIControl.class])return (UIControl *)v;
    for(UIView *child in v.subviews){UIControl *found=Find(child,identifier);if(found)return found;}return nil;
}
static void Tap(UIView *v,NSString *identifier){UIControl *control=Find(v,identifier);Require(control!=nil,[@"Missing " stringByAppendingString:identifier]);[control sendActionsForControlEvents:UIControlEventTouchUpInside];}
void DriftCheckAssetReview(DriftDownloadTabViewController *tab){
    // All data in this isolated host is synthetic and no service call is made.
    DriftCatalogRecord *record=[DriftCatalogRecord project:@{@"id":@"fixture-project",@"title":@"Example performance mod",@"description":@"An example result for visual verification.",@"apiSource":@1,@"projectType":@"mod"} requestedSource:DriftCatalogModrinth];
    DriftAssetRelease *release=[DriftAssetRelease new];release.identifier=@"fixture-file";release.projectIdentifier=record.identifier;release.name=@"Example 1.2";release.versionNumber=@"1.2";release.releaseType=@"release";release.source=DriftCatalogModrinth;release.gameVersions=@[@"1.21.1"];release.loaders=@[@"fabric"];release.primaryFile=@{@"url":@"https://example.invalid/fixture.jar",@"filename":@"fixture.jar",@"hashes":@{@"sha1":@"0123456789012345678901234567890123456789"}};
    DriftAssetRelease *wrongSource=[DriftAssetRelease new];wrongSource.identifier=@"bad-source";wrongSource.projectIdentifier=record.identifier;wrongSource.source=DriftCatalogCurseForge;
    Require(![wrongSource matchesRecord:record],@"A release cannot cross provider identity");
    DriftProfileLibrary *profiles=[[DriftProfileLibrary alloc]initWithProfiles:@{
        @"target-real":@{@"name":@"Fabric",@"lastVersionId":@"fabric-loader-0.16.0-1.21.1",@"javaVersion":@21},
        @"target-other":@{@"name":@"Fabric",@"lastVersionId":@"fabric-loader-0.16.0-1.20.4"},
        @"target-wrong-loader":@{@"name":@"Forge",@"lastVersionId":@"1.21.1-forge-50.0"}
    } selectedIdentifier:@"target-other"];
    Require([release compatibleWithProfile:[profiles profileWithIdentifier:@"target-real"] category:@"mod"],@"Correct target should match");
    Require(![release compatibleWithProfile:[profiles profileWithIdentifier:@"target-other"] category:@"mod"]&&![release compatibleWithProfile:[profiles profileWithIdentifier:@"target-wrong-loader"] category:@"mod"],@"Game and loader compatibility must reject wrong target");
    __block BOOL prepared=NO,installed=NO;
    tab.makeAssetDetail=^DriftAssetDetailViewController *(DriftCatalogRecord *r){
        DriftAssetDetailViewController *vc=[[DriftAssetDetailViewController alloc]initWithRecord:r dark:YES];
        vc.fetchReleases=^(DriftCatalogRecord *request,DriftAssetReleaseReply reply){reply(@[release,wrongSource],nil);};
        vc.profileLibrary=^DriftProfileLibrary *{return profiles;};
        vc.prepareReview=^(DriftCatalogRecord *r,DriftAssetRelease *file,DriftInstanceSummary *target,DriftAssetReviewReply reply){
            prepared=[r.identifier isEqual:record.identifier]&&[file.identifier isEqual:release.identifier]&&[target.identifier isEqual:@"target-real"];
            DriftAssetReview *review=[DriftAssetReview new];review.record=r;review.assetRelease=file;review.target=target;review.required=@[@"Example required library"];review.optional=@[@"Example optional library"];reply(review,nil);
        };
        vc.installReview=^(DriftAssetReview *review,void (^reply)(NSError *)){
            installed=[review.target.identifier isEqual:@"target-real"]&&[review.assetRelease.fileSHA1 isEqual:release.fileSHA1]&&review.required.count==1;reply(nil);
        };
        return vc;
    };
    Require([tab showAssetRecord:record],@"Community record must open native detail");
    UIView *view=tab.assetDetail.view;Tap(view,@"drift.asset.versions");
    Require(!Find(view,@"drift.asset.release.bad-source"),@"Mismatched provider release must not render");
    Tap(view,@"drift.asset.release.fixture-file");Tap(view,@"drift.asset.target.target-other");Require(!prepared,@"Incompatible target cannot start review");
    Tap(view,@"drift.asset.target.target-real");Require(prepared&&!installed,@"Review must use exact chosen profile without starting install");
    Tap(view,@"drift.asset.dependencies");Tap(view,@"drift.asset.back");Tap(view,@"drift.asset.install");Require(installed,@"Install confirmation must dispatch reviewed file/target and hash");
    // Restore the pre-install review for the screenshot.
    Tap(view,@"drift.asset.back");Tap(view,@"drift.asset.target.target-real");[view layoutIfNeeded];
}
