#import "DriftLiveCatalog.h"
#import "DriftLiveDownloadCenterViewController.h"
#import "DriftLiveAssetInstaller.h"
#import "PLPreferences.h"
#import "PLVersionManifest.h"
#import "IconLoader.h"
#import "Drift/DriftAppearance.h"
#import "installer/modpack/ModrinthAPI.h"
#import "installer/modpack/CurseForgeAPI.h"

@implementation DriftLiveCatalog
- (DriftDownloadTabViewController *)makeDownloadTabWithDark:(BOOL)dark liquid:(BOOL)liquid{
    DriftCatalogViewController *catalog=[[DriftCatalogViewController alloc]initWithDark:dark liquid:liquid];
    [self bindController:catalog];DriftLiveDownloadCenterViewController *center=[[DriftLiveDownloadCenterViewController alloc]initWithDark:dark];
    DriftDownloadTabViewController *tab=[[DriftDownloadTabViewController alloc]initWithCatalog:catalog center:center];
    tab.makeAssetDetail=^DriftAssetDetailViewController *(DriftCatalogRecord *record){return [[[DriftLiveAssetInstaller alloc]init] detailForRecord:record dark:dark];};return tab;
}
- (void)bindController:(DriftCatalogViewController *)controller{
    controller.sourceForCategory=^DriftCatalogSource(NSString *category){
        return [category isEqual:@"world"]||[[PLPreferences currentDownloadSourceForType:category] isEqual:@"curseforge"]?DriftCatalogCurseForge:DriftCatalogModrinth;
    };
    controller.didSetSource=^(NSString *category,DriftCatalogSource source){
        if([category isEqual:@"world"])return;[PLPreferences setDownloadSource:source==DriftCatalogCurseForge?@"curseforge":@"modrinth" forType:category];
    };
    controller.cancelIcon=^(UIImageView *imageView){[IconLoader cancelLoadingForImageView:imageView];};
    controller.bindIcon=^(UIImageView *imageView,DriftCatalogRecord *record){
        [IconLoader cancelLoadingForImageView:imageView];imageView.contentMode=UIViewContentModeScaleAspectFit;
        NSString *url=[record.raw[@"imageUrl"] isKindOfClass:NSString.class]?record.raw[@"imageUrl"]:nil;
        if(record.source==DriftCatalogMinecraft)url=DriftMinecraftArtworkURL(record.raw[@"type"]);
        if(!url.length)return;
        UIImage *placeholder=imageView.image;__weak UIImageView *weakView=imageView;
        [IconLoader loadIconForImageView:imageView URL:url placeholder:placeholder fallback:placeholder targetSize:record.source==DriftCatalogMinecraft?CGSizeMake(40,40):CGSizeMake(36,36) options:record.source==DriftCatalogMinecraft?IconLoaderOptionsNoMirror:IconLoaderOptionsDefault completion:^(UIImage *image){if(image)weakView.contentMode=record.source==DriftCatalogMinecraft?UIViewContentModeScaleAspectFit:UIViewContentModeScaleAspectFill;}];
    };
    controller.fetch=^(DriftCatalogRequest *r,DriftCatalogReply reply){
        if(r.source==DriftCatalogMinecraft){
            [PLVersionManifest fetchWithCompletion:^(NSDictionary *manifest,NSError *error){
                if(![manifest[@"versions"] isKindOfClass:NSArray.class]){reply(nil,NO,error);return;}
                reply([DriftCatalogRecord versions:manifest[@"versions"] query:r.query filter:r.versionFilter],NO,nil);
            }];return;
        }
        NSMutableDictionary *filters=[@{@"projectType":r.category,@"limit":@30,@"offset":@(r.offset)} mutableCopy];
        if(r.query.length)filters[@"query"]=r.query;
        if(r.gameVersion.length)filters[@"version"]=r.gameVersion;
        if(r.loader.length&&[r.category isEqual:@"mod"])filters[@"loader"]=r.loader;
        if(r.sort.length)filters[@"sort"]=r.sort;
        void (^completion)(NSArray *,NSError *)=^(NSArray *projects,NSError *error){
            if(!projects){reply(nil,NO,error);return;}
            NSMutableArray *rows=[NSMutableArray array];for(id p in projects){DriftCatalogRecord *record=[DriftCatalogRecord project:p requestedSource:r.source];if(record)[rows addObject:record];}
            reply(rows,projects.count>=30,nil);
        };
        if(r.source==DriftCatalogCurseForge)[CurseForgeAPI.sharedInstance searchModWithFilters:filters completion:completion];
        else [ModrinthAPI.sharedInstance searchModWithFilters:filters completion:completion];
    };
}
@end
