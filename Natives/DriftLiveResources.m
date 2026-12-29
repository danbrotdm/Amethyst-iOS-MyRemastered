#import "DriftLiveResources.h"
#import "PLProfiles.h"
#import "PLVersionIdentity.h"
#import "LauncherPreferences.h"
#import "ModService.h"
#import "ShaderService.h"
#import "ResourcePackService.h"
#import "DataPackService.h"
#import "WorldService.h"
#import "ModUpdateService.h"
extern NSString *amePCLVersionGameDirAbsolute(NSDictionary *,NSString *);

static NSString *RMRoot(void){const char *p=getenv("POJAV_GAME_DIR");return p?[@(p) stringByResolvingSymlinksInPath]:nil;}
static NSString *RMError(NSError *error){return error.localizedDescription?:NSLocalizedString(@"The resource operation failed.",nil);}
static BOOL RMName(NSString *name){return [name isKindOfClass:NSString.class]&&name.length&&[name isEqual:name.lastPathComponent]&&![name isEqual:@"."]&&![name isEqual:@".."]&&![name containsString:@"\\"];}
static BOOL RMInside(NSString *path,NSString *root){return path.length&&root.length&&([path isEqual:root]||[path hasPrefix:[root stringByAppendingString:@"/"]]);}
static NSString *RMAlias(NSString *raw){return [raw isEqual:@"latest-release"]?getPrefObject(@"internal.latest_version.release"):[raw isEqual:@"latest-snapshot"]?getPrefObject(@"internal.latest_version.snapshot"):raw;}
@interface DriftLiveResources ()
@property(nonatomic,readwrite,getter=isBusy) BOOL busy;
@property(nonatomic,copy) NSString *identifier,*kind,*storePath,*root,*gameDirectory,*version,*concrete;
@property(nonatomic,copy) NSDictionary<NSString *,id> *items;
@property(nonatomic,copy) NSDictionary<NSString *,NSDictionary *> *attributes;
@property(nonatomic,copy) NSArray<NSDictionary *> *records;
@end
@implementation DriftLiveResources
- (DriftResourceManagerViewController *)managerForProfile:(NSString *)identifier kind:(NSString *)kind dark:(BOOL)dark{
    NSDictionary *titles=@{@"mod":@"Mods",@"shader":@"Shader packs",@"resourcepack":@"Resource packs",@"datapack":@"Data packs",@"world":@"Worlds"};
    NSString *title=titles[kind];PLProfiles *store=PLProfiles.current;NSDictionary *profile=store.profiles[identifier?:@""];
    if(!title||![profile isKindOfClass:NSDictionary.class])return nil;self.identifier=identifier;self.kind=kind;self.storePath=store.profilePath.stringByResolvingSymlinksInPath;self.root=RMRoot();self.version=profile[@"lastVersionId"];self.concrete=RMAlias(self.version)?:self.version;
    self.gameDirectory=amePCLVersionGameDirAbsolute(profile,self.concrete).stringByResolvingSymlinksInPath;
    if(!self.gameDirectory.length||!self.storePath.length||!self.root.length)return nil;
    DriftResourceManagerViewController *vc=[[DriftResourceManagerViewController alloc]initWithTitle:title profileName:profile[@"name"]?:identifier kind:kind dark:dark];
    vc.fetch=^(DriftResourceListReply reply){[self scan:reply];};
    vc.mutate=^(NSString *identifier,BOOL remove,DriftResourceReply reply){[self mutate:identifier remove:remove reply:reply];};
    vc.importTargets=^NSArray *{return [self destinations];};
    vc.importFile=^(NSURL *url,NSString *target,DriftResourceReply reply){[self importURL:url target:target reply:reply];};
    vc.exportURL=^NSURL *(NSString *identifier){NSString *path=[self verifiedPath:identifier];return path?[NSURL fileURLWithPath:path]:nil;};
    if([kind isEqual:@"mod"])vc.checkUpdates=^(DriftResourceListReply reply){[self updates:reply];};return vc;
}
- (BOOL)targetCurrent{
    PLProfiles *store=PLProfiles.current;NSDictionary *profile=store.profiles[self.identifier];
    return [profile isKindOfClass:NSDictionary.class]&&[self.storePath isEqual:store.profilePath.stringByResolvingSymlinksInPath]&&[self.root isEqual:RMRoot()]&&[self.version isEqual:profile[@"lastVersionId"]]&&[self.concrete isEqual:RMAlias(self.version)?:self.version]&&[self.gameDirectory isEqual:amePCLVersionGameDirAbsolute(profile,self.concrete).stringByResolvingSymlinksInPath];
}
- (NSString *)directoryName{return @{@"mod":@"mods",@"shader":@"shaderpacks",@"resourcepack":@"resourcepacks",@"datapack":@"datapacks",@"world":@"saves"}[self.kind];}
- (NSArray *)destinations{
    NSString *directory=[self directoryName];if(!directory||![self targetCurrent])return @[];
    NSMutableArray *result=[NSMutableArray arrayWithObject:@{@"id":directory,@"name":[self.kind isEqual:@"datapack"]?@"Instance data packs":directory}];
    if([self.kind isEqual:@"datapack"]){
        NSString *saves=[self.gameDirectory stringByAppendingPathComponent:@"saves"];if(![saves isEqual:saves.stringByResolvingSymlinksInPath])return result;
        for(NSString *name in [NSFileManager.defaultManager contentsOfDirectoryAtPath:saves error:nil]){if(!RMName(name))continue;
            NSString *world=[saves stringByAppendingPathComponent:name],*level=[world stringByAppendingPathComponent:@"level.dat"];NSDictionary *attrs=[NSFileManager.defaultManager attributesOfItemAtPath:world error:nil],*levelAttrs=[NSFileManager.defaultManager attributesOfItemAtPath:level error:nil];
            if([attrs[NSFileType] isEqual:NSFileTypeDirectory]&&[levelAttrs[NSFileType] isEqual:NSFileTypeRegular]&&[world isEqual:world.stringByResolvingSymlinksInPath])[result addObject:@{@"id":[NSString stringWithFormat:@"saves/%@/datapacks",name],@"name":name}];
        }
    }return result;
}
- (NSString *)directoryForTarget:(NSString *)target{
    for(NSDictionary *d in [self destinations])if([d[@"id"] isEqual:target]){NSString *path=[self.gameDirectory stringByAppendingPathComponent:target];if(RMInside(path,self.gameDirectory)&&[path isEqual:path.stringByResolvingSymlinksInPath])return path;}
    return nil;
}
- (BOOL)validItemPath:(NSString *)path{
    if(!RMInside(path,self.gameDirectory)||![path isEqual:path.stringByResolvingSymlinksInPath])return NO;
    NSString *parent=path.stringByDeletingLastPathComponent;for(NSDictionary *target in [self destinations])if([parent isEqual:[self directoryForTarget:target[@"id"]]])return YES;return NO;
}
- (NSDictionary *)identity:(NSString *)path{
    NSDictionary *attr=[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];
    if(![attr[NSFileType] isEqual:NSFileTypeRegular]&&![attr[NSFileType] isEqual:NSFileTypeDirectory])return nil;
    return @{@"type":attr[NSFileType],@"inode":attr[NSFileSystemFileNumber]?:@0,@"size":attr[NSFileSize]?:@0,@"modified":attr[NSFileModificationDate]?:[NSDate distantPast]};
}
- (NSString *)verifiedPath:(NSString *)identifier{
    if(![self targetCurrent]||!self.items[identifier])return nil;
    NSString *path=[self.gameDirectory stringByAppendingPathComponent:identifier];if(![self validItemPath:path]||![[self identity:path] isEqual:self.attributes[identifier]])return nil;return path;
}
- (id)itemForPath:(NSString *)path{
    if([self.kind isEqual:@"mod"])return [[ModItem alloc]initWithFilePath:path];
    if([self.kind isEqual:@"shader"])return [[ShaderItem alloc]initWithFilePath:path];
    if([self.kind isEqual:@"resourcepack"])return [[ResourcePackItem alloc]initWithFilePath:path];
    if([self.kind isEqual:@"datapack"])return [[DataPackItem alloc]initWithFilePath:path];
    return [[WorldItem alloc]initWithFilePath:path];
}
- (void)metadata:(id)item completion:(dispatch_block_t)done{
    if([self.kind isEqual:@"mod"])[ModService.sharedService fetchMetadataForMod:item completion:^(__unused ModItem *m,__unused NSError *e){done();}];
    else if([self.kind isEqual:@"shader"])[ShaderService.sharedService fetchMetadataForShader:item completion:^(__unused ShaderItem *m,__unused NSError *e){done();}];
    else if([self.kind isEqual:@"resourcepack"])[ResourcePackService.sharedService fetchMetadataForResourcePack:item completion:^(__unused ResourcePackItem *m,__unused NSError *e){done();}];
    else if([self.kind isEqual:@"datapack"])[DataPackService.sharedService fetchMetadataForDataPack:item completion:^(__unused DataPackItem *m,__unused NSError *e){done();}];
    else done();
}
- (void)scan:(DriftResourceListReply)reply{
    if(![self targetCurrent]){reply(@[],@"The instance changed. Reopen its resource manager.");return;}
    NSArray *targets=[self destinations];NSString *root=self.gameDirectory,*kind=self.kind;dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        NSMutableDictionary *items=[NSMutableDictionary dictionary],*attributes=[NSMutableDictionary dictionary];dispatch_group_t group=dispatch_group_create();
        for(NSDictionary *target in targets){NSString *folder=[root stringByAppendingPathComponent:target[@"id"]];if(![folder isEqual:folder.stringByResolvingSymlinksInPath])continue;
            for(NSString *name in [NSFileManager.defaultManager contentsOfDirectoryAtPath:folder error:nil]){
                if(!RMName(name)||[name hasPrefix:@"."])continue;NSString *path=[folder stringByAppendingPathComponent:name];if(![path isEqual:path.stringByResolvingSymlinksInPath])continue;
                NSDictionary *identity=[self identity:path];BOOL directory=[identity[@"type"] isEqual:NSFileTypeDirectory];NSString *lower=name.lowercaseString;
                BOOL allowed=[kind isEqual:@"world"]?directory&&[[NSFileManager.defaultManager attributesOfItemAtPath:[path stringByAppendingPathComponent:@"level.dat"] error:nil][NSFileType] isEqual:NSFileTypeRegular]:[kind isEqual:@"mod"]?!directory&&([lower hasSuffix:@".jar"]||[lower hasSuffix:@".jar.disabled"]):!directory&&([lower hasSuffix:@".zip"]||[lower hasSuffix:@".zip.disabled"]);
                if(!allowed||!identity)continue;NSString *identifier=[target[@"id"] stringByAppendingPathComponent:name];id item=[self itemForPath:path];items[identifier]=item;attributes[identifier]=identity;dispatch_group_enter(group);[self metadata:item completion:^{dispatch_group_leave(group);}];
            }
        }
        dispatch_group_notify(group,dispatch_get_main_queue(),^{
            if(![self targetCurrent]){reply(@[],@"The instance changed while resources were loading.");return;}
            NSMutableDictionary *safe=[NSMutableDictionary dictionary],*ids=[NSMutableDictionary dictionary];NSMutableArray *records=[NSMutableArray array];
            for(NSString *identifier in items){NSString *path=[root stringByAppendingPathComponent:identifier];if(![self validItemPath:path]||![[self identity:path] isEqual:attributes[identifier]])continue;
                id item=items[identifier];NSString *name=[item displayName]?:path.lastPathComponent;BOOL world=[kind isEqual:@"world"];BOOL enabled=world||![(ModItem *)item disabled];NSString *detail=world?[(WorldItem *)item lastPlayed]?:@"World save":enabled?@"Enabled":@"Disabled";NSString *version=world?[(WorldItem *)item version]:[kind isEqual:@"mod"]?[(ModItem *)item version]:[kind isEqual:@"shader"]?[(ShaderItem *)item version]:[kind isEqual:@"resourcepack"]?[(ResourcePackItem *)item version]:[(DataPackItem *)item version];if(version.length)detail=[detail stringByAppendingFormat:@" · %@",version];
                if([kind isEqual:@"datapack"]&&[identifier hasPrefix:@"saves/"])detail=[detail stringByAppendingFormat:@" · %@",[identifier pathComponents][1]];
                [records addObject:@{@"id":identifier,@"name":name,@"filename":path.lastPathComponent,@"detail":detail,@"enabled":@(enabled),@"canToggle":@(!world)}];safe[identifier]=item;ids[identifier]=attributes[identifier];
            }
            [records sortUsingComparator:^NSComparisonResult(NSDictionary *a,NSDictionary *b){return [a[@"name"] localizedCaseInsensitiveCompare:b[@"name"]];}];self.items=safe;self.attributes=ids;self.records=records;reply(records,nil);
        });
    });
}
- (void)mutate:(NSString *)identifier remove:(BOOL)remove reply:(DriftResourceReply)reply{
    if(self.busy||(self.canMutate&&!self.canMutate())){reply(@"Wait until the current operation finishes.");return;}
    NSString *path=[self verifiedPath:identifier];id item=self.items[identifier];if(!path||![[item filePath] isEqual:path]){reply(@"This resource changed. Reopen the manager before editing.");return;}
    self.busy=YES;NSError *error=nil;BOOL ok=NO;
    if([self.kind isEqual:@"mod"])ok=remove?[ModService.sharedService deleteMod:item error:&error]:[ModService.sharedService toggleEnableForMod:item error:&error];
    else if([self.kind isEqual:@"shader"])ok=remove?[ShaderService.sharedService deleteShader:item error:&error]:[ShaderService.sharedService toggleEnableForShader:item error:&error];
    else if([self.kind isEqual:@"resourcepack"])ok=remove?[ResourcePackService.sharedService deleteResourcePack:item error:&error]:[ResourcePackService.sharedService toggleEnableForResourcePack:item error:&error];
    else if([self.kind isEqual:@"datapack"])ok=remove?[DataPackService.sharedService deleteDataPack:item error:&error]:[DataPackService.sharedService toggleEnableForDataPack:item error:&error];
    else if(remove&&[self.kind isEqual:@"world"])ok=[WorldService.sharedService deleteWorld:item error:&error];
    self.busy=NO;reply(ok?nil:RMError(error));
}
- (void)importURL:(NSURL *)url target:(NSString *)target reply:(DriftResourceReply)reply{
    if(self.busy||(self.canMutate&&!self.canMutate())){reply(@"Wait until the current operation finishes.");return;}
    NSString *folder=[self directoryForTarget:target];NSString *name=url.lastPathComponent;NSString *extension=name.pathExtension.lowercaseString;
    if(!folder||!url.isFileURL||!RMName(name)||!([self.kind isEqual:@"mod"]?[extension isEqual:@"jar"]:[extension isEqual:@"zip"])){reply(@"Choose a compatible local archive in the selected instance.");return;}
    self.busy=YES;
    if([self.kind isEqual:@"world"]){NSError *e=nil;NSString *saves=[WorldService.sharedService ensureWorldsFolderForProfile:self.identifier error:&e];if(![saves.stringByResolvingSymlinksInPath isEqual:folder]){self.busy=NO;reply(RMError(e));return;}
        [WorldService.sharedService importWorldFromURL:url toProfile:self.identifier progress:nil completion:^(BOOL ok,NSError *error){self.busy=NO;reply(ok&&[self targetCurrent]?nil:RMError(error));}];return;
    }
    // Copy into a unique temporary sibling, then move without replacing an existing resource.
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{
        BOOL scoped=[url startAccessingSecurityScopedResource];NSFileManager *fm=NSFileManager.defaultManager;NSError *error=nil;NSString *dest=[folder stringByAppendingPathComponent:name],*temp=[folder stringByAppendingPathComponent:[@"drift-import-" stringByAppendingString:NSUUID.UUID.UUIDString]];
        BOOL regular=[[fm attributesOfItemAtPath:url.path error:nil][NSFileType] isEqual:NSFileTypeRegular];
        BOOL ok=regular&&[self targetCurrent]&&[folder isEqual:folder.stringByResolvingSymlinksInPath]&&[fm createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:&error]&&![fm fileExistsAtPath:dest]&&[fm copyItemAtURL:url toURL:[NSURL fileURLWithPath:temp] error:&error];
        if(ok&&[[fm attributesOfItemAtPath:temp error:nil][NSFileType] isEqual:NSFileTypeRegular]&&[self targetCurrent]&&[folder isEqual:folder.stringByResolvingSymlinksInPath]&&![fm fileExistsAtPath:dest])ok=[fm moveItemAtPath:temp toPath:dest error:&error];else ok=NO;
        if(!ok&&[fm fileExistsAtPath:temp])[fm removeItemAtPath:temp error:nil];if(scoped)[url stopAccessingSecurityScopedResource];
        dispatch_async(dispatch_get_main_queue(),^{self.busy=NO;reply(ok?nil:error.localizedDescription?:@"Import target changed or a resource already uses that name.");});
    });
}
- (void)updates:(DriftResourceListReply)reply{
    if(![self targetCurrent]||self.busy){reply(self.records?:@[],@"The instance is busy or changed.");return;}NSMutableArray *mods=[NSMutableArray array];for(NSString *identifier in self.items)if([self verifiedPath:identifier])[mods addObject:self.items[identifier]];
    NSDictionary *identity=PLParseVersionIdentity(self.concrete);NSString *minecraft=identity[@"minecraft"],*loader=identity[@"loader"];if(!minecraft.length){reply(self.records?:@[],@"The game version could not be determined.");return;}
    [ModUpdateService.sharedService checkUpdatesForMods:mods gameVersion:minecraft loader:loader projectType:@"mod" progress:nil completion:^(NSArray<ModUpdateResult *> *results){
        if(![self targetCurrent]){reply(@[],@"The instance changed during the update check.");return;}NSMutableDictionary *available=[NSMutableDictionary dictionary];for(ModUpdateResult *r in results)if([[r candidateVersions] firstObject].versionNumber.length)available[r.localFilePath]=[r candidateVersions].firstObject.versionNumber;
        NSMutableArray *rows=[NSMutableArray array];for(NSDictionary *record in self.records){NSMutableDictionary *r=[record mutableCopy];NSString *path=[self.gameDirectory stringByAppendingPathComponent:r[@"id"]];NSString *candidate=available[path];if(candidate.length&&[self verifiedPath:r[@"id"]])r[@"update"]=[NSString stringWithFormat:@"Available: %@",candidate];[rows addObject:r];}self.records=rows;reply(rows,nil);
    }];
}
@end
