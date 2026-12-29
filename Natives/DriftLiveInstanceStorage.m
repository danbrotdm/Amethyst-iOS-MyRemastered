#import "DriftLiveInstanceStorage.h"
#import "PLProfiles.h"
#import "ModpackExportService.h"
#import <QuickLook/QuickLook.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
extern NSString *amePCLVersionGameDirAbsolute(NSDictionary *,NSString *);
static NSString *StorageRoot(void){const char*p=getenv("POJAV_GAME_DIR");return p?[@(p) stringByResolvingSymlinksInPath]:nil;}
static NSDictionary *StorageField(NSString *key,NSString *title,NSString *kind,NSString *value,NSArray *options){NSMutableDictionary*f=[@{@"key":key,@"title":title,@"kind":kind,@"value":value?:@""} mutableCopy];if(options){f[@"options"]=options;for(NSDictionary*o in options)if([o[@"value"] isEqual:value])f[@"display"]=o[@"label"];}return f;}
static NSArray *StorageOptions(NSArray*labels){NSMutableArray*items=[NSMutableArray array];for(NSUInteger n=0;n<labels.count;n++)[items addObject:@{@"value":[@(n) stringValue],@"label":labels[n]}];return items;}
static BOOL StorageSafePath(NSString*base,NSString*path){return base.length&&path.length&&([path isEqual:base]||[path hasPrefix:[base stringByAppendingString:@"/"]])&&[path.stringByStandardizingPath isEqual:path]&&[path.stringByResolvingSymlinksInPath isEqual:path];}
static BOOL StorageSameFile(NSString*path,NSDictionary *old){NSDictionary *a=[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];return a&&[a[NSFileType] isEqual:old[NSFileType]]&&[a[NSFileSystemFileNumber] isEqual:old[NSFileSystemFileNumber]]&&[a[NSFileModificationDate] isEqual:old[NSFileModificationDate]]&&[a[NSFileSize] isEqual:old[NSFileSize]];}
@interface DriftLiveInstanceStorage ()<QLPreviewControllerDataSource,QLPreviewControllerDelegate,UIDocumentPickerDelegate>
@property(nonatomic,readwrite,getter=isBusy) BOOL busy;
@property(nonatomic,copy) NSString *identifier,*store,*root,*directory,*folder,*previewPath,*tempDirectory,*stage;
@property(nonatomic,copy) NSDictionary *expected;
@property(nonatomic,weak) DriftProfileConfigViewController *controller;
@property(nonatomic,strong) NSMutableDictionary *form;
@property(nonatomic,strong) NSDictionary<NSString*,NSDictionary*> *entries;
@property(nonatomic) BOOL exportMode;
@property(nonatomic,strong) ModpackExportService *exporter;
@property(nonatomic,strong) UIDocumentPickerViewController *picker;
@end
@implementation DriftLiveInstanceStorage
- (DriftProfileConfigViewController *)pageForProfile:(NSString *)identifier export:(BOOL)exportMode dark:(BOOL)dark{
    PLProfiles*p=PLProfiles.current;NSDictionary*profile=p.profiles[identifier?:@""];if(![profile isKindOfClass:NSDictionary.class])return nil;NSString*root=StorageRoot(),*dir=amePCLVersionGameDirAbsolute(profile,nil).stringByResolvingSymlinksInPath;
    if(!profile||!StorageSafePath(root,dir)||![[NSFileManager.defaultManager attributesOfItemAtPath:dir error:nil][NSFileType] isEqual:NSFileTypeDirectory])return nil;
    self.identifier=identifier;self.expected=profile.copy;self.store=p.profilePath.stringByResolvingSymlinksInPath;self.root=root;self.directory=dir;self.folder=dir;self.exportMode=exportMode;
    self.form=[@{@"name":profile[@"name"]?:identifier,@"version":@"1.0",@"author":@"",@"format":@"0",@"mods":@"1",@"config":@"1",@"resources":@"1",@"shaders":@"1",@"saves":@"0",@"settings":@"1",@"servers":@"0",@"scripts":@"1"} mutableCopy];
    DriftProfileConfigViewController*vc=[[DriftProfileConfigViewController alloc]initWithTitle:exportMode?@"Export modpack":@"Instance files" dark:dark];self.controller=vc;__weak typeof(self) w=self;
    vc.didReturn=^{if(w.busy)return;if(!w.exportMode&&![w.folder isEqual:w.directory]){w.folder=w.folder.stringByDeletingLastPathComponent;[w refresh];}else if(w.didReturn)w.didReturn();};
    vc.didOpenRoute=^(NSString *route){[w open:route];};
    vc.writeValue=^(NSString *key,NSString *value,void(^reply)(NSString*)){if(!w||w.busy||![w current]||!w.form[key]){reply(@"The instance changed.");return;}if([@[@"name",@"version"] containsObject:key]&&!value.length){reply(@"Enter a value.");return;}w.form[key]=value;[w refresh];reply(nil);};
    [self refresh];return vc;
}
- (BOOL)current{return [self.store isEqual:PLProfiles.current.profilePath.stringByResolvingSymlinksInPath]&&[self.root isEqual:StorageRoot()]&&[PLProfiles.current.profiles[self.identifier] isEqual:self.expected]&&[amePCLVersionGameDirAbsolute(self.expected,nil).stringByResolvingSymlinksInPath isEqual:self.directory]&&StorageSafePath(self.root,self.directory);}
- (void)refresh{
    NSMutableArray *fields=[NSMutableArray array];NSString *name=self.expected[@"name"]?:self.identifier;
    if(![self current]){[self.controller applyName:@"Instance changed. Reopen this page." fields:@[]];return;}
    if(self.exportMode){
        if(self.busy){[fields addObject:StorageField(@"status",@"Export progress",@"read",self.stage?:@"Preparing…",nil)];if(self.exporter)[fields addObject:StorageField(@"cancel",@"Cancel export",@"route",@"Cancel",nil)];}
        else {NSArray *formats=StorageOptions(@[@"Modrinth (.mrpack)",@"CurseForge (.zip)",@"MultiMC / Prism (.zip)",@"Plain ZIP (.zip)",@"Link template (.txt)"]);[fields addObject:StorageField(@"format",@"Export format",@"picker",self.form[@"format"],formats)];
            for(NSArray*entry in @[@[@"name",@"Name"],@[@"version",@"Version"],@[@"author",@"Author"]])[fields addObject:StorageField(entry[0],entry[1],@"text",self.form[entry[0]],nil)];
            BOOL link=[self.form[@"format"] integerValue]==ModpackExportFormatLinkList;NSArray *choices=StorageOptions(@[@"Exclude",@"Include"]);
            for(NSArray *entry in @[@[@"mods",@"Mods"],@[@"config",@"Configuration"],@[@"resources",@"Resource packs"],@[@"shaders",@"Shader packs"],@[@"saves",@"World saves (private)"],@[@"settings",@"Game settings"],@[@"servers",@"Server addresses (private)"],@[@"scripts",@"Scripts"]]){if(link&&![entry[0] isEqual:@"mods"])continue;[fields addObject:StorageField(entry[0],entry[1],@"picker",self.form[entry[0]],choices)];}
            [fields addObject:StorageField(@"export",link?@"Create link template (no actual URLs or archive)":@"Create archive",@"route",@"Export",nil)];
        }
    }else {
        name=[NSString stringWithFormat:@"%@ · %@",name,[self.folder isEqual:self.directory]?@"Instance root":[self.folder substringFromIndex:self.directory.length+1]];
        if(!StorageSafePath(self.directory,self.folder)){[self.controller applyName:@"Folder no longer available" fields:@[]];return;}
        NSError *error=nil;NSArray *names=[NSFileManager.defaultManager contentsOfDirectoryAtPath:self.folder error:&error];NSMutableDictionary *entries=[NSMutableDictionary dictionary];if(error)[fields addObject:StorageField(@"empty",error.localizedDescription,@"read",@"",nil)];
        for(NSString *n in [names sortedArrayUsingSelector:@selector(localizedStandardCompare:)]){
            NSString*path=[self.folder stringByAppendingPathComponent:n];NSDictionary*a=[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];BOOL dir=[a[NSFileType] isEqual:NSFileTypeDirectory];if(!StorageSafePath(self.directory,path)||(!dir&&![a[NSFileType] isEqual:NSFileTypeRegular]))continue;
            NSString*key=NSUUID.UUID.UUIDString;entries[key]=@{@"path":path,@"attr":a};[fields addObject:StorageField(key,n,@"route",dir?@"Folder ›":[NSByteCountFormatter stringFromByteCount:[a[NSFileSize] longLongValue] countStyle:NSByteCountFormatterCountStyleFile],nil)];
        }self.entries=entries.copy;if(!fields.count)[fields addObject:StorageField(@"empty",@"No files in this directory",@"read",@"",nil)];
    }
    [self.controller applyName:name fields:fields];
}
- (void)message:(NSString*)message{UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Instance storage" message:message preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];[self.controller presentViewController:a animated:YES completion:nil];}
- (BOOL)validEntry:(NSDictionary*)entry{return [self current]&&StorageSafePath(self.directory,entry[@"path"])&&StorageSameFile(entry[@"path"],entry[@"attr"]);}
- (void)open:(NSString *)route{
    if([route isEqual:@"cancel"]&&self.exporter){self.exporter.cancelled=YES;self.stage=@"Cancelling…";[self refresh];return;}
    if(self.busy||![self current])return;
    if(self.exportMode){if([route isEqual:@"export"])[self startExport];return;}
    NSDictionary*entry=self.entries[route];if(!entry||![self validEntry:entry]){[self refresh];return;}
    NSString*path=entry[@"path"];if([entry[@"attr"][NSFileType] isEqual:NSFileTypeDirectory]){self.folder=path;[self refresh];return;}
    UIAlertController*a=[UIAlertController alertControllerWithTitle:path.lastPathComponent message:@"Choose a file action." preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self) w=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Preview" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){if(![w validEntry:entry])return;w.previewPath=path;QLPreviewController*vc=[QLPreviewController new];vc.dataSource=w;vc.delegate=w;[w.controller presentViewController:vc animated:YES completion:nil];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Save a copy" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){if([w validEntry:entry])[w exportURL:[NSURL fileURLWithPath:path]];}]];
    if(![path.lastPathComponent isEqual:@"launcher_profiles.json"])[a addAction:[UIAlertAction actionWithTitle:@"Delete file…" style:UIAlertActionStyleDestructive handler:^(UIAlertAction*x){[w confirmDelete:entry];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[self.controller presentViewController:a animated:YES completion:nil];
}
- (void)confirmDelete:(NSDictionary*)entry{
    if(![self validEntry:entry]||(self.canMutate&&!self.canMutate()))return;
    UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Delete this file?" message:[entry[@"path"] lastPathComponent] preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self) w=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Delete" style:UIAlertActionStyleDestructive handler:^(UIAlertAction*x){if(![w validEntry:entry]||(w.canMutate&&!w.canMutate()))return;NSError*e=nil;if(![NSFileManager.defaultManager removeItemAtPath:entry[@"path"] error:&e])[w message:e.localizedDescription?:@"Delete failed."];[w refresh];}]];
    [self.controller presentViewController:a animated:YES completion:nil];
}
- (NSInteger)numberOfPreviewItemsInPreviewController:(QLPreviewController*)controller{return self.previewPath.length?1:0;}
- (id<QLPreviewItem>)previewController:(QLPreviewController*)controller previewItemAtIndex:(NSInteger)index{return [NSURL fileURLWithPath:self.previewPath];}
- (void)previewControllerDidDismiss:(QLPreviewController*)controller{self.previewPath=nil;}
- (void)startExport{
    if(self.busy||![self current]||(self.canMutate&&!self.canMutate()))return;
    ModpackExportFormat format=[self.form[@"format"] integerValue];ModpackExportFileOptions flags=0;NSArray*keys=@[@"mods",@"config",@"resources",@"shaders",@"saves",@"settings",@"servers",@"scripts"];for(NSUInteger i=0;i<keys.count;i++)if([self.form[keys[i]] boolValue])flags|=(1<<i);
    if(format==ModpackExportFormatLinkList)flags&=ModpackExportFileMods;
    NSString *folder=[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];NSError *error=nil;if(![NSFileManager.defaultManager createDirectoryAtPath:folder withIntermediateDirectories:NO attributes:nil error:&error]){[self message:error.localizedDescription];return;}
    NSString *filename=[@"Air-modpack" stringByAppendingPathExtension:format==ModpackExportFormatLinkList?@"txt":format==ModpackExportFormatModrinth?@"mrpack":@"zip"];NSString *path=[folder stringByAppendingPathComponent:filename];
    self.tempDirectory=folder;self.exporter=[ModpackExportService new];[self.exporter resetCancelState];self.busy=YES;self.stage=@"Preparing…";[self refresh];NSDictionary*form=self.form.copy;ModpackExportService*service=self.exporter;NSString*identifier=self.identifier;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{NSError*e=nil;BOOL ok=[service exportModpackForProfile:identifier toPath:path name:form[@"name"] version:form[@"version"] author:form[@"author"] format:format fileOptions:flags progress:^(double progress,NSString*stage){dispatch_async(dispatch_get_main_queue(),^{if(self.exporter==service&&!service.cancelled){self.stage=[NSString stringWithFormat:@"%d%% · %@",(int)(MAX(0,MIN(1,progress))*100),stage?:@""];[self refresh];}});} error:&e];dispatch_async(dispatch_get_main_queue(),^{NSDictionary*a=[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];BOOL valid=ok&&!service.cancelled&&[self current]&&[a[NSFileType] isEqual:NSFileTypeRegular]&&[a[NSFileSize] unsignedLongLongValue]>0;self.exporter=nil;if(valid){[self exportURL:[NSURL fileURLWithPath:path]];}else{[self finishShare];[self message:e.localizedDescription?:@"Export cancelled, failed, or the source instance changed. No archive was shared."];}});});
}
- (void)exportURL:(NSURL*)url{self.busy=YES;self.stage=@"Choose where to save your copy.";self.picker=[[UIDocumentPickerViewController alloc]initForExportingURLs:@[url] asCopy:YES];self.picker.delegate=self;[self.controller presentViewController:self.picker animated:YES completion:nil];[self refresh];}
- (void)finishShare{self.picker=nil;if(self.tempDirectory.length)[NSFileManager.defaultManager removeItemAtPath:self.tempDirectory error:nil];self.tempDirectory=nil;self.busy=NO;self.stage=nil;[self refresh];}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController*)controller{if(controller==self.picker)[self finishShare];}
- (void)documentPicker:(UIDocumentPickerViewController*)controller didPickDocumentsAtURLs:(NSArray<NSURL*>*)urls{if(controller==self.picker)[self finishShare];}
@end
