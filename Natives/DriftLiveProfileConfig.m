#import "DriftLiveProfileConfig.h"
#import "PLProfiles.h"
#import "PLVersionManifest.h"
#import "LauncherPreferences.h"
#import "VersionDataMigration.h"
extern NSString *amePCLVersionGameDirAbsolute(NSDictionary *,NSString *);
extern NSString *amePCLSharedGameDirForProfile(NSDictionary *,NSString *);
extern BOOL amePCLVersionIsolationForProfile(NSDictionary *,NSString *);
static NSString *PCString(id v){return [v isKindOfClass:NSString.class]?v:[v respondsToSelector:@selector(stringValue)]?[v stringValue]:[v isKindOfClass:NSDictionary.class]?[v[@"majorVersion"] description]?:@"":@"";}
static NSString *PCRoot(void){const char *p=getenv("POJAV_GAME_DIR");return p?[@(p) stringByResolvingSymlinksInPath]:nil;}
static NSDictionary *PCField(NSString *key,NSString *title,NSString *kind,NSString *value,NSArray *options,BOOL confirm){NSMutableDictionary*f=[@{@"key":key,@"title":title,@"kind":kind,@"value":value?:@"",@"confirm":@(confirm)} mutableCopy];if(options){f[@"options"]=options;for(NSDictionary*o in options)if([o[@"value"] isEqual:value]){f[@"display"]=o[@"label"];break;}}return f;}
static NSArray *PCOptions(NSArray *values,NSArray *labels){NSMutableArray*a=[NSMutableArray array];for(NSUInteger i=0;i<values.count;i++){NSString *v=PCString(values[i]);if(v.length||[values[i] isKindOfClass:NSString.class])[a addObject:@{@"value":v,@"label":i<labels.count?PCString(labels[i]):v}];}return a;}
@interface DriftLiveProfileConfig ()
@property(nonatomic,readwrite,getter=isBusy) BOOL busy;
@property(nonatomic,copy) NSString *identifier,*route,*store,*root;
@property(nonatomic,copy) NSDictionary *expected;
@property(nonatomic,weak) DriftProfileConfigViewController *controller;
@end
@implementation DriftLiveProfileConfig
- (DriftProfileConfigViewController *)editorForProfile:(NSString *)identifier route:(NSString *)route dark:(BOOL)dark{
    NSDictionary*titles=@{@"profile-version":@"Version & storage",@"profile-performance":@"Memory & performance",@"profile-java":@"Java & launch options",@"profile-controls":@"Controls",@"profile-autojoin":@"Automatic server join"};
    PLProfiles *store=PLProfiles.current;NSDictionary *profile=store.profiles[identifier?:@""];if(!titles[route]||![profile isKindOfClass:NSDictionary.class])return nil;
    self.identifier=identifier;self.route=route;self.store=store.profilePath.stringByResolvingSymlinksInPath;self.root=PCRoot();self.expected=[profile copy];DriftProfileConfigViewController*vc=[[DriftProfileConfigViewController alloc]initWithTitle:titles[route] dark:dark];self.controller=vc;
    vc.writeValue=^(NSString *key,NSString*value,void(^reply)(NSString*)){[self write:key value:value reply:reply];};vc.didOpenRoute=^(NSString*route){if([route isEqual:@"migration"])[self migrate];else if(self.didOpenSettings)self.didOpenSettings(route);};[self refresh];return vc;
}
- (BOOL)current{return [self.store isEqual:PLProfiles.current.profilePath.stringByResolvingSymlinksInPath]&&[self.root isEqual:PCRoot()]&&[PLProfiles.current.profiles[self.identifier] isEqual:self.expected];}
- (NSString *)value:(NSString *)key fallback:(NSString *)fallback{NSString *value=PCString(self.expected[key]);return value.length?value:fallback;}
- (NSArray *)controls:(BOOL)gamepad{const char *home=getenv("POJAV_HOME");NSString *root=home?[@(home) stringByAppendingPathComponent:gamepad?@"controlmap/gamepads":@"controlmap"]:nil;NSMutableArray *values=[NSMutableArray arrayWithObject:@""];for(NSString*file in root?[NSFileManager.defaultManager contentsOfDirectoryAtPath:root error:nil]:@[])if([file.pathExtension.lowercaseString isEqual:@"json"])[values addObject:file];NSMutableArray *labels=[values mutableCopy];labels[0]=@"Inherit global";return PCOptions(values,labels);}
- (void)refresh{
    NSDictionary *p=self.expected;NSMutableArray*f=[NSMutableArray array];
    if([self.route isEqual:@"profile-version"]){
        [f addObject:PCField(@"name",@"Name",@"text",p[@"name"]?:self.identifier,nil,NO)];[f addObject:PCField(@"lastVersionId",@"Game version",@"text",[self value:@"lastVersionId" fallback:@""],nil,YES)];
        [f addObject:PCField(@"gameDir",@"Game directory",@"text",[self value:@"gameDir" fallback:@"."],nil,YES)];
        [f addObject:PCField(@"versionIsolation",@"Version isolation",@"picker",[self value:@"versionIsolation" fallback:@"auto"],PCOptions(@[@"auto",@"0",@"1"],@[@"Automatic",@"Shared",@"Isolated"]),YES)];
        NSString *directory=amePCLVersionGameDirAbsolute(p,nil);[f addObject:PCField(@"effective",@"Resolved directory",@"read",directory.lastPathComponent?:@"Unavailable",nil,NO)];
        [f addObject:PCField(@"isolation-wizard",@"Version isolation wizard",@"route",@"",nil,NO)];[f addObject:PCField(@"migration",@"Review data migration",@"route",@"",nil,NO)];[f addObject:PCField(@"game-directory",@"Manage game libraries",@"route",@"",nil,NO)];
    }else if([self.route isEqual:@"profile-performance"]){
        [f addObject:PCField(@"autoRam",@"Memory allocation mode",@"picker",[self value:@"autoRam" fallback:@""],PCOptions(@[@"",@"1",@"0"],@[@"Inherit global",@"Automatic",@"Manual"]),NO)];
        [f addObject:PCField(@"allocatedMemory",@"Manual memory (MB)",@"number",[self value:@"allocatedMemory" fallback:@""],nil,NO)];
        NSArray*keys=getRendererKeys(YES),*labels=getRendererNames(YES);NSMutableArray*options=[PCOptions(keys,labels) mutableCopy];[options insertObject:@{@"value":@"",@"label":@"Inherit global"} atIndex:0];
        [f addObject:PCField(@"renderer",@"Renderer",@"picker",[self value:@"renderer" fallback:@""],options,NO)];
        [f addObject:PCField(@"graphicsApi",@"Graphics API",@"picker",[self value:@"graphicsApi" fallback:@""],PCOptions(@[@"",@"default",@"prefer_vulkan",@"prefer_opengl"],@[@"Inherit global",@"Automatic",@"Prefer Vulkan",@"Prefer OpenGL"]),NO)];
        [f addObject:PCField(@"settings-mobileglues",@"MobileGlues (global)",@"route",@"",nil,NO)];
    }else if([self.route isEqual:@"profile-java"]){
        NSMutableArray*java=[NSMutableArray arrayWithObject:@"0"];for(id key in [getPrefObject(@"java.java_homes") allKeys])if([PCString(key) integerValue]>0)[java addObject:PCString(key)];[java sortUsingSelector:@selector(localizedStandardCompare:)];NSMutableArray*labels=[java mutableCopy];NSUInteger zero=[java indexOfObject:@"0"];if(zero!=NSNotFound)labels[zero]=@"Automatic";
        [f addObject:PCField(@"javaVersion",@"Java version",@"picker",[self value:@"javaVersion" fallback:@"0"],PCOptions(java,labels),NO)];
        [f addObject:PCField(@"javaArgs",@"JVM launch arguments",@"text",[self value:@"javaArgs" fallback:@""],nil,NO)];
        [f addObject:PCField(@"envVariables",@"Environment variables",@"text",[self value:@"envVariables" fallback:@""],nil,NO)];
        [f addObject:PCField(@"lwjglVersion",@"LWJGL version",@"picker",[self value:@"lwjglVersion" fallback:@"auto"],PCOptions(@[@"auto",@"333",@"341"],@[@"Automatic",@"3.3.3",@"3.4.1"]),NO)];
    }else if([self.route isEqual:@"profile-controls"]){
        [f addObject:PCField(@"defaultTouchCtrl",@"Touch controls",@"picker",[self value:@"defaultTouchCtrl" fallback:@""],[self controls:NO],NO)];
        [f addObject:PCField(@"defaultGamepadCtrl",@"Gamepad controls",@"picker",[self value:@"defaultGamepadCtrl" fallback:@""],[self controls:YES],NO)];
        [f addObject:PCField(@"settings-controls",@"Global control preferences",@"route",@"",nil,NO)];
    }else [f addObject:PCField(@"serverIp",@"Automatically join server",@"text",[self value:@"serverIp" fallback:@""],nil,NO)];
    [self.controller applyName:p[@"name"]?:self.identifier fields:f];
}
- (void)write:(NSString *)key value:(NSString *)value reply:(void(^)(NSString *))reply{
    if(self.busy||![self current]||(self.canEdit&&!self.canEdit())){reply(@"The instance changed or another operation is running.");return;}
    if([key isEqual:@"lastVersionId"]){
        if(!value.length||![value isEqual:value.lastPathComponent]||[value isEqual:@"."]||[value isEqual:@".."]||[value containsString:@"\\"]){reply(@"Enter an exact Minecraft version ID.");return;}
        self.busy=YES;[PLVersionManifest fetchWithCompletion:^(NSDictionary *manifest,NSError*error){self.busy=NO;BOOL found=[@[@"latest-release",@"latest-snapshot"] containsObject:value];for(NSDictionary*r in manifest[@"versions"])if([r[@"id"] isEqual:value])found=YES;NSString*local=[self.root stringByAppendingPathComponent:[NSString stringWithFormat:@"versions/%@/%@.json",value,value]];if([[NSFileManager.defaultManager attributesOfItemAtPath:local error:nil][NSFileType] isEqual:NSFileTypeRegular])found=YES;if(found&&[self current])[self save:key value:value reply:reply];else reply(@"Version unavailable or instance changed.");}];return;
    }
    if([key isEqual:@"gameDir"]){NSString *resolved=[self.root stringByAppendingPathComponent:value].stringByStandardizingPath;if(!value.length||value.isAbsolutePath||[[value pathComponents] containsObject:@".."]||(![resolved isEqual:self.root]&&![resolved hasPrefix:[self.root stringByAppendingString:@"/"]])){reply(@"Use a directory relative to the instance root.");return;}}
    if([key isEqual:@"name"]){value=[value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];if(!value.length||value.length>100){reply(@"Enter a valid instance name.");return;}}
    if([key isEqual:@"allocatedMemory"]&&value.length){NSScanner*s=[NSScanner scannerWithString:value];NSInteger n;if(![s scanInteger:&n]||!s.isAtEnd||n<250||n>NSProcessInfo.processInfo.physicalMemory/1048576){reply(@"Enter a supported memory allocation in MB.");return;}}
    [self save:key value:value reply:reply];
}
- (void)save:(NSString *)key value:(NSString *)value reply:(void(^)(NSString *))reply{
    if(![self current]){reply(@"The instance changed. Reopen its settings.");return;}
    NSMutableDictionary *profile=[self.expected mutableCopy];NSString*name=[key isEqual:@"name"]?value:self.identifier;
    if(!value.length||([key isEqual:@"versionIsolation"]&&[value isEqual:@"auto"]))[profile removeObjectForKey:key];else profile[key]=value;
    NSError*error=nil;if(![PLProfiles.current replaceProfileNamed:self.identifier expected:self.expected replacement:profile newName:name error:&error]){reply(error.localizedDescription);return;}
    self.expected=profile.copy;self.identifier=name;[self refresh];if(self.didChange)self.didChange(name);reply(nil);
}
- (void)migrate{
    if(self.busy||![self current]||!amePCLVersionIsolationForProfile(self.expected,nil)){[self message:@"Enable version isolation before reviewing migration."];return;}
    NSString*src=amePCLSharedGameDirForProfile(self.expected,nil),*dst=amePCLVersionGameDirAbsolute(self.expected,nil);if(!src.length||!dst.length||[src.stringByResolvingSymlinksInPath isEqual:dst.stringByResolvingSymlinksInPath]){[self message:@"The source and destination are already the same directory."];return;}
    self.busy=YES;dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{NSArray*plan=ameVDMPlan(src,dst,ameVDMDefaultItemNames());dispatch_async(dispatch_get_main_queue(),^{self.busy=NO;if(![self current])return;NSMutableArray*names=[NSMutableArray array];for(NSDictionary*r in plan)if(r[@"name"])[names addObject:r[@"name"]];if(!names.count){[self message:@"No shared data to copy."];return;}UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Review data migration" message:[NSString stringWithFormat:@"Copy %@ from %@ to %@. Existing files and the source stay intact.",[names componentsJoinedByString:@", "],src,dst] preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Copy" style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction*x){if(![self current])return;self.busy=YES;dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^{NSDictionary*r=ameVDMExecute(src,dst,names,@{@"conflictPolicy":@(ameVDMConflictSkip),@"removeSource":@NO});dispatch_async(dispatch_get_main_queue(),^{self.busy=NO;[self message:[NSString stringWithFormat:@"Copied %@; conflicts %@; source retained.",r[@"copied"]?:@0,r[@"conflicts"]?:@0]];});});}]];[self.controller presentViewController:a animated:YES completion:nil];});});
}
- (void)message:(NSString*)text{UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Instance" message:text preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];[self.controller presentViewController:a animated:YES completion:nil];}
@end
