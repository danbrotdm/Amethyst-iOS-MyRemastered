#import "DriftLiveAssetInstaller.h"
#include <stdlib.h>
#import "DriftLiveProfileLibrary.h"
#import "PLProfiles.h"
#import "ModVersion.h"
#import "ModDependencyResolver.h"
#import "ModService.h"
#import "ShaderService.h"
#import "ResourcePackService.h"
#import "DataPackService.h"
#import "WorldService.h"
#import "installer/modpack/ModrinthAPI.h"
#import "installer/modpack/CurseForgeAPI.h"

// Existing path authority from utils.h; this declaration avoids importing the
// JNI bridge into this presentation adapter. The resolver performs no writes.
extern NSString *amePCLVersionGameDirAbsolute(NSDictionary *prof,NSString *concreteVersionId);

@interface DriftLiveAssetPlan : NSObject
@property(nonatomic,copy) NSDictionary *targetStamp;
@property(nonatomic,copy) NSArray<ModDependencyItem *> *dependencies;
@end
@implementation DriftLiveAssetPlan
@end
static NSError *DriftInstallError(NSString *message){return [NSError errorWithDomain:@"DriftAssetInstall" code:1 userInfo:@{NSLocalizedDescriptionKey:message}];}
static NSString *DriftAssetString(id value){
    return [value isKindOfClass:NSString.class]?value:[value isKindOfClass:NSNumber.class]?[value stringValue]:@"";
}
static NSArray<NSString *> *DriftAssetStrings(NSArray *values){
    NSMutableArray *s=[NSMutableArray array];for(id v in values)if([v isKindOfClass:NSString.class]&&[v length])[s addObject:v];return s;
}
static DriftAssetRelease *DriftReleaseFromModel(ModVersion *v,DriftCatalogRecord *record){
    if(v.apiSource!=record.source)return nil;
    NSString *project=DriftAssetString(v.apiSource==DriftCatalogCurseForge?v.projectId:v.rawDictionary[@"project_id"]);
    if(project.length&&![project isEqual:record.identifier])return nil;
    NSString *identifier=DriftAssetString(v.apiSource==DriftCatalogCurseForge?v.fileId:v.rawDictionary[@"id"]);
    if(!identifier.length)return nil;
    DriftAssetRelease *r=[DriftAssetRelease new];r.identifier=identifier;r.projectIdentifier=record.identifier;r.source=record.source;
    r.name=v.name?:identifier;r.versionNumber=v.versionNumber?:@"";r.releaseType=v.versionType?:@"";r.gameVersions=DriftAssetStrings(v.gameVersions);r.loaders=DriftAssetStrings(v.loaders);r.primaryFile=v.primaryFile?:@{};r.raw=v.rawDictionary?:@{};return r;
}
/// Read-only exact profile and resolved path fence. Never use current selection
/// as a fallback, and reject a vanished/mutated target at each async boundary.
static NSDictionary *DriftTargetStamp(DriftInstanceSummary *target){
    PLProfiles *store=PLProfiles.current;NSDictionary *profile=store.profiles[target.identifier];
    if(![profile isKindOfClass:NSDictionary.class]||![profile[@"lastVersionId"] isEqual:target.version]||!store.profilePath.length||!getenv("POJAV_GAME_DIR"))return nil;
    NSString *dir=amePCLVersionGameDirAbsolute(profile,nil).stringByResolvingSymlinksInPath;
    if(!dir.length)return nil;
    return @{@"store":store.profilePath.stringByResolvingSymlinksInPath,@"version":target.version,@"baseVersion":target.displayVersion,@"directory":dir};
}
static BOOL DriftTargetCurrent(DriftAssetReview *review,DriftLiveAssetPlan *plan){
    DriftProfileLibrary *library=[[[DriftLiveProfileLibrary alloc]init] snapshot];
    DriftInstanceSummary *fresh=[library profileWithIdentifier:review.target.identifier];
    return fresh&&[fresh.displayVersion isEqual:review.target.displayVersion]&&[DriftTargetStamp(fresh) isEqual:plan.targetStamp];
}
static NSString *DriftSafeFilename(NSDictionary *file){
    NSString *name=DriftAssetString(file[@"filename"]);
    if(!name.length||[name isEqual:@"."]||[name isEqual:@".."]||![name isEqual:name.lastPathComponent]||[name containsString:@"\\"])return nil;
    return name;
}
static BOOL DriftFileValid(DriftAssetRelease *release){return release.downloadURL.length&&DriftSafeFilename(release.primaryFile).length>0;}
static void DriftFinishOnMain(void (^reply)(NSError *),NSError *error){if(NSThread.isMainThread)reply(error);else dispatch_async(dispatch_get_main_queue(),^{reply(error);});}
static BOOL DriftEnsureTargetFolder(DriftLiveAssetPlan *plan,NSString *category,NSError **error){
    NSString *folderName=@{@"mod":@"mods",@"shader":@"shaderpacks",@"resourcepack":@"resourcepacks",@"datapack":@"datapacks",@"world":@"saves"}[category];
    NSString *root=plan.targetStamp[@"directory"];if(!root.length||!folderName.length)return NO;
    NSString *folder=[root stringByAppendingPathComponent:folderName];NSFileManager *fm=NSFileManager.defaultManager;
    if(![folder isEqual:folder.stringByResolvingSymlinksInPath]){if(error)*error=DriftInstallError(@"The target resource folder is a symbolic link.");return NO;}
    BOOL isDir=NO;if([fm fileExistsAtPath:folder isDirectory:&isDir]){if(!isDir&&error)*error=DriftInstallError(@"The target resource path is not a directory.");return isDir;}
    return [fm createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:error];
}
static void DriftInstallMainFile(DriftAssetReview *review,DriftLiveAssetPlan *plan,void (^reply)(NSError *)){
    if(!DriftTargetCurrent(review,plan)){reply(DriftInstallError(NSLocalizedString(@"The target instance changed. Review it again before installing.",nil)));return;}
    DriftAssetRelease *release=review.assetRelease;DriftCatalogRecord *record=review.record;NSString *target=review.target.identifier;
    NSString *filename=DriftSafeFilename(release.primaryFile),*url=release.downloadURL,*sha1=release.fileSHA1;
    if(![release matchesRecord:record]||!filename.length||!url.length){reply(DriftInstallError(NSLocalizedString(@"Selected file is no longer valid.",nil)));return;}
    NSError *folderError=nil;if(!DriftEnsureTargetFolder(plan,record.category,&folderError)){reply(folderError?:DriftInstallError(@"Could not prepare the exact target resource directory."));return;}
    if([record.category isEqual:@"mod"]){
        ModItem *item=[[ModItem alloc]initWithOnlineData:record.raw];item.selectedVersionDownloadURL=url;item.fileName=filename;item.fileSHA1=sha1;
        [ModService.sharedService downloadMod:item toProfile:target expectedSHA1:sha1 progress:nil completion:^(NSError *error){DriftFinishOnMain(reply,error);}];return;
    }
    if([record.category isEqual:@"shader"]){
        ShaderItem *item=[[ShaderItem alloc]initWithOnlineData:record.raw];item.selectedVersionDownloadURL=url;item.fileName=filename;item.fileSHA1=sha1;
        [ShaderService.sharedService downloadShader:item toProfile:target expectedSHA1:sha1 progress:nil completion:^(NSError *error){DriftFinishOnMain(reply,error);}];return;
    }
    void (^done)(BOOL,NSError *)=^(BOOL ok,NSError *error){DriftFinishOnMain(reply,error?:(!ok?DriftInstallError(NSLocalizedString(@"Installation failed.",nil)):nil));};
    if([record.category isEqual:@"resourcepack"]){
        ResourcePackItem *item=[[ResourcePackItem alloc]initWithOnlineData:record.raw];item.selectedVersionDownloadURL=url;item.fileName=filename;item.fileSHA1=sha1;
        [ResourcePackService.sharedService downloadResourcePack:item toProfile:target expectedSHA1:sha1 progress:nil completion:done];
    }else if([record.category isEqual:@"datapack"]){
        DataPackItem *item=[[DataPackItem alloc]initWithOnlineData:record.raw];item.selectedVersionDownloadURL=url;item.fileName=filename;item.fileSHA1=sha1;
        [DataPackService.sharedService downloadDataPack:item toProfile:target worldName:nil expectedSHA1:sha1 progress:nil completion:done];
    }else if([record.category isEqual:@"world"]){
        WorldItem *item=[[WorldItem alloc]initWithOnlineData:record.raw];item.selectedVersionDownloadURL=url;item.fileSHA1=sha1;
        [WorldService.sharedService downloadWorld:item toProfile:target progress:nil completion:done];
    }else reply(DriftInstallError(NSLocalizedString(@"This item requires the instance creation flow.",nil)));
}
static void DriftInstallRequired(DriftAssetReview *review,DriftLiveAssetPlan *plan,NSUInteger index,void (^reply)(NSError *)){
    if(!DriftTargetCurrent(review,plan)){reply(DriftInstallError(NSLocalizedString(@"The target instance changed. Review it again before installing.",nil)));return;}
    if(index>=plan.dependencies.count){DriftInstallMainFile(review,plan,reply);return;}
    ModDependencyItem *dep=plan.dependencies[index];ModVersion *version=dep.resolvedVersion;
    NSDictionary *file=version.primaryFile;NSString *filename=DriftSafeFilename(file);
    NSString *url=DriftAssetString(file[@"url"]);NSURL *parsed=[NSURL URLWithString:url];
    if(!filename.length||!parsed.host.length||![@[@"https",@"http"] containsObject:parsed.scheme.lowercaseString]){reply(DriftInstallError(NSLocalizedString(@"A required dependency has no valid downloadable file.",nil)));return;}
    id hashes=file[@"hashes"];NSString *sha1=[hashes isKindOfClass:NSDictionary.class]?DriftAssetString(hashes[@"sha1"]):nil;
    NSError *folderError=nil;if(!DriftEnsureTargetFolder(plan,@"mod",&folderError)){reply(folderError?:DriftInstallError(@"Could not prepare the exact target mods folder."));return;}
    ModItem *item=[ModItem new];item.displayName=version.name?:dep.projectId;item.fileName=filename;item.selectedVersionDownloadURL=url;item.fileSHA1=sha1.length?sha1:nil;
    [ModService.sharedService downloadMod:item toProfile:review.target.identifier expectedSHA1:item.fileSHA1 progress:nil completion:^(NSError *error){
        dispatch_async(dispatch_get_main_queue(),^{if(error){reply(error);return;}DriftInstallRequired(review,plan,index+1,reply);});
    }];
}
@implementation DriftLiveAssetInstaller
- (DriftAssetDetailViewController *)detailForRecord:(DriftCatalogRecord *)record dark:(BOOL)dark{
    DriftAssetDetailViewController *controller=[[DriftAssetDetailViewController alloc]initWithRecord:record dark:dark];
    controller.profileLibrary=^DriftProfileLibrary *{return [[[DriftLiveProfileLibrary alloc]init] snapshot];};
    controller.fetchReleases=^(DriftCatalogRecord *project,DriftAssetReleaseReply reply){
        void (^done)(NSArray<ModVersion *> *,NSError *)=^(NSArray<ModVersion *> *versions,NSError *error){
            if(!versions){reply(nil,error);return;}NSMutableArray *releases=[NSMutableArray array];for(ModVersion *v in versions){DriftAssetRelease *r=DriftReleaseFromModel(v,project);if(r)[releases addObject:r];}reply(releases,nil);
        };
        if(project.source==DriftCatalogCurseForge)[CurseForgeAPI.sharedInstance getVersionsForModWithID:project.identifier completion:done];
        else if(project.source==DriftCatalogModrinth)[ModrinthAPI.sharedInstance getVersionsForModWithID:project.identifier completion:done];
        else reply(nil,DriftInstallError(NSLocalizedString(@"Choose a Minecraft version through instance creation.",nil)));
    };
    controller.prepareReview=^(DriftCatalogRecord *project,DriftAssetRelease *release,DriftInstanceSummary *target,DriftAssetReviewReply reply){
        NSDictionary *stamp=DriftTargetStamp(target);
        if(!stamp||![release matchesRecord:project]||![release compatibleWithProfile:target category:project.category]||!DriftFileValid(release)){
            reply(nil,DriftInstallError(NSLocalizedString(@"The selected file or instance is no longer compatible.",nil)));return;
        }
        DriftAssetReview *review=[DriftAssetReview new];review.record=project;review.assetRelease=release;review.target=target;review.required=@[];review.optional=@[];
        DriftLiveAssetPlan *plan=[DriftLiveAssetPlan new];plan.targetStamp=stamp;plan.dependencies=@[];review.serviceContext=plan;
        if(![project.category isEqual:@"mod"]){reply(review,nil);return;}
        [[[ModDependencyResolver alloc]init] resolveDependenciesFromVersionDetail:release.raw apiSource:release.source installedProjectIds:nil loader:target.loader.lowercaseString gameVersion:target.displayVersion completion:^(ModDependencyPlan *resolved,NSError *error){
            if(error||resolved.truncated.count||!DriftTargetCurrent(review,plan)){reply(nil,error?:DriftInstallError(NSLocalizedString(@"Could not verify all required dependencies and target.",nil)));return;}
            NSMutableArray *required=[NSMutableArray array],*optional=[NSMutableArray array];
            for(ModDependencyItem *dep in resolved.required){
                NSDictionary *file=dep.resolvedVersion.primaryFile;if(!DriftSafeFilename(file).length||!DriftAssetString(file[@"url"]).length){reply(nil,DriftInstallError(NSLocalizedString(@"Required dependency unavailable.",nil)));return;}
                [required addObject:dep.displayName?:dep.resolvedVersion.name?:dep.projectId?:NSLocalizedString(@"Required file",nil)];
            }
            for(ModDependencyItem *dep in resolved.optional)[optional addObject:dep.displayName?:dep.projectId?:NSLocalizedString(@"Optional file",nil)];
            review.required=required;review.optional=optional;plan.dependencies=resolved.required?:@[];reply(review,nil);
        }];
    };
    controller.installReview=^(DriftAssetReview *review,void (^reply)(NSError *error)){
        if(![review.serviceContext isKindOfClass:DriftLiveAssetPlan.class]){reply(DriftInstallError(NSLocalizedString(@"Review the installation again.",nil)));return;}
        DriftInstallRequired(review,review.serviceContext,0,reply);
    };
    return controller;
}
@end
