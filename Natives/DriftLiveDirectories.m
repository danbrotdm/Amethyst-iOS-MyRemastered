#import "DriftLiveDirectories.h"
#import "LauncherPreferences.h"
#import "PLProfiles.h"
#import "DownloadTaskManager.h"
#import "ios_uikit_bridge.h"
#include <stdio.h>
#include <errno.h>
#include <string.h>
static NSString*DirHome(void){const char*p=getenv("POJAV_HOME");return p?[@(p) stringByResolvingSymlinksInPath]:nil;}
static NSString*DirLink(void){const char*p=getenv("POJAV_GAME_DIR");return p?[@(p) stringByStandardizingPath]:nil;}
static BOOL DirName(NSString*n){return [n isKindOfClass:NSString.class]&&n.length&&n.length<=80&&[n isEqual:n.lastPathComponent]&&![n hasPrefix:@"."]&&![n containsString:@"\\"]&&[n rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location==NSNotFound;}
static NSDictionary*DirField(NSString*k,NSString*t,NSString*kind,NSString*v){return @{@"key":k,@"title":t,@"kind":kind,@"value":v?:@""};}
@interface DriftLiveDirectories ()
@property(nonatomic,weak) DriftProfileConfigViewController*page;
@property(nonatomic,copy) NSString*directoryName;
@property(nonatomic,copy) NSDictionary<NSString*,NSString*>*choices;
@end
@implementation DriftLiveDirectories
- (BOOL)allowed{
    DownloadTaskManager*m=DownloadTaskManager.sharedManager;
    return (!self.canChange||self.canChange())&&!getenv("DEMO_LOCK")&&!AmeGameLandscapeLockActive()&&![m hasActiveTasks]&&![m hasTasksInStates:@[@(DownloadTaskStatePaused)]];
}
- (DriftProfileConfigViewController*)pageWithDark:(BOOL)dark{
    DriftProfileConfigViewController*vc=[[DriftProfileConfigViewController alloc]initWithTitle:@"Game directories" dark:dark];self.page=vc;self.directoryName=@"";__weak typeof(self)w=self;
    vc.didReturn=^{if(w.didReturn)w.didReturn();};vc.writeValue=^(NSString*k,NSString*v,void(^reply)(NSString*)){if(![k isEqual:@"new-name"]){reply(@"Invalid field.");return;}w.directoryName=v;[w refresh];reply(nil);};
    vc.didOpenRoute=^(NSString*r){if([r isEqual:@"create"])[w create];else if([r isEqual:@"refresh"])[w refresh];else if(w.choices[r])[w confirmSwitch:w.choices[r]];};[self refresh];return vc;
}
- (void)refresh{
    NSString*home=DirHome(),*parent=[home stringByAppendingPathComponent:@"instances"],*active=DirLink().stringByResolvingSymlinksInPath;NSMutableArray*f=[NSMutableArray arrayWithArray:@[DirField(@"current",@"Active game directory",@"read",active.lastPathComponent?:@"Unavailable"),DirField(@"refresh",@"Refresh directories",@"route",@"Refresh")]];NSMutableDictionary*choices=[NSMutableDictionary dictionary];
    if(parent.length&&[parent.stringByResolvingSymlinksInPath isEqual:parent]){
        NSArray*names=[NSFileManager.defaultManager contentsOfDirectoryAtPath:parent error:nil];for(NSString*n in [names sortedArrayUsingSelector:@selector(localizedStandardCompare:)]){NSString*p=[parent stringByAppendingPathComponent:n];if(!DirName(n)||![p.stringByResolvingSymlinksInPath isEqual:p]||![[NSFileManager.defaultManager attributesOfItemAtPath:p error:nil][NSFileType] isEqual:NSFileTypeDirectory])continue;NSString*k=[@"directory:" stringByAppendingString:n];choices[k]=n;[f addObject:DirField(k,n,[p isEqual:active]?@"read":@"route",[p isEqual:active]?@"Current":@"Switch")];}
        [f addObject:DirField(@"new-name",@"New directory name",@"text",self.directoryName)];[f addObject:DirField(@"create",@"Create separate game directory",@"route",@"Create")];
    }
    self.choices=choices.copy;[self.page applyName:@"Separate game libraries. Switching never deletes an existing directory." fields:f];
}
- (void)message:(NSString*)info{UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Game directories" message:info preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[self.page presentViewController:a animated:YES completion:nil];}
- (void)create{
    NSString*name=[self.directoryName stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet],*home=DirHome(),*parent=[home stringByAppendingPathComponent:@"instances"];if(![self allowed]||!DirName(name)||!home.length||![parent.stringByResolvingSymlinksInPath isEqual:parent]){[self message:@"Use a unique folder name and finish active transfers first."];return;}
    NSFileManager*fm=NSFileManager.defaultManager;NSString*path=[parent stringByAppendingPathComponent:name];NSError*e=nil;if([fm fileExistsAtPath:path]||![path.stringByResolvingSymlinksInPath isEqual:path]||![fm createDirectoryAtPath:parent withIntermediateDirectories:YES attributes:nil error:&e]||![fm createDirectoryAtPath:path withIntermediateDirectories:NO attributes:nil error:&e]){[self message:e.localizedDescription?:@"Directory already exists or is unavailable."];return;}
    self.directoryName=@"";[self refresh];
}
- (void)confirmSwitch:(NSString*)name{
    if(![self allowed]){[self message:@"Finish or cancel active or paused downloads and games first."];return;}
    UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Switch game directory?" message:[NSString stringWithFormat:@"Use %@ as the current game library. Your original directory and its profiles, worlds and downloads are preserved.",name] preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self)w=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Switch" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[w switchTo:name];}]];[self.page presentViewController:a animated:YES completion:nil];
}
- (void)switchTo:(NSString*)name{
    if(![self allowed]||!DirName(name))return;NSString*home=DirHome(),*link=DirLink(),*parent=[home stringByAppendingPathComponent:@"instances"],*target=[parent stringByAppendingPathComponent:name];NSFileManager*fm=NSFileManager.defaultManager;
    NSDictionary*oldAttr=[fm attributesOfItemAtPath:link error:nil];NSString*oldTarget=link.stringByResolvingSymlinksInPath,*oldCwd=fm.currentDirectoryPath,*oldPref=getPrefObject(@"general.game_directory");
    if(!home.length||!link.length||![oldAttr[NSFileType] isEqual:NSFileTypeSymbolicLink]||![oldTarget hasPrefix:[parent stringByAppendingString:@"/"]]||![target.stringByResolvingSymlinksInPath isEqual:target]||![[fm attributesOfItemAtPath:target error:nil][NSFileType] isEqual:NSFileTypeDirectory]){[self message:@"The selected folder or active symbolic link is unsafe. Existing files were not changed."];return;}
    if([oldTarget isEqual:target])return;
    NSString*profile=[target stringByAppendingPathComponent:@"launcher_profiles.json"],*prefs=[target stringByAppendingPathComponent:@"launcher_preferences.plist"];NSError*error=nil;
    if(![profile.stringByResolvingSymlinksInPath isEqual:profile]||![prefs.stringByResolvingSymlinksInPath isEqual:prefs]){[self message:@"Target configuration path is unsafe."];return;}
    if([fm fileExistsAtPath:profile]){NSData*d=[NSData dataWithContentsOfFile:profile];id j=d?[NSJSONSerialization JSONObjectWithData:d options:0 error:&error]:nil;id profiles=[j isKindOfClass:NSDictionary.class]?j[@"profiles"]:nil;id selected=[j isKindOfClass:NSDictionary.class]?j[@"selectedProfile"]:nil;if(![profiles isKindOfClass:NSDictionary.class]||![selected isKindOfClass:NSString.class]||![profiles[selected] isKindOfClass:NSDictionary.class]){[self message:@"Target profile file is invalid; it will not be replaced."];return;}}
    if([fm fileExistsAtPath:prefs]&&![NSDictionary dictionaryWithContentsOfFile:prefs]){[self message:@"Target preference file is invalid. Nothing changed."];return;}
    NSString*linkParent=link.stringByDeletingLastPathComponent,*temp=[linkParent stringByAppendingPathComponent:[@".drift-instance-" stringByAppendingString:NSUUID.UUID.UUIDString]],*rollback=[linkParent stringByAppendingPathComponent:[@".drift-instance-rollback-" stringByAppendingString:NSUUID.UUID.UUIDString]];
    if(![fm createSymbolicLinkAtPath:temp withDestinationPath:target error:&error]||![fm createSymbolicLinkAtPath:rollback withDestinationPath:oldTarget error:&error]){[fm removeItemAtPath:temp error:nil];[fm removeItemAtPath:rollback error:nil];[self message:error.localizedDescription?:@"Could not prepare directory change."];return;}
    if(![fm changeCurrentDirectoryPath:target]||rename(temp.fileSystemRepresentation,link.fileSystemRepresentation)!=0){[fm changeCurrentDirectoryPath:oldCwd];[fm removeItemAtPath:temp error:nil];[fm removeItemAtPath:rollback error:nil];[self message:@"Directory switch failed; the original link was preserved."];return;}
    setPrefObject(@"general.game_directory",name);toggleIsolatedPref(NO);[PLProfiles updateCurrent];
    BOOL success=[link.stringByResolvingSymlinksInPath isEqual:target]&&[getPrefObject(@"general.game_directory") isEqual:name]&&[PLProfiles.current.profilePath.stringByResolvingSymlinksInPath isEqual:profile]&&PLProfiles.current.profiles[PLProfiles.current.selectedProfileName?:@""]!=nil;
    if(!success){
        BOOL restored=rename(rollback.fileSystemRepresentation,link.fileSystemRepresentation)==0;
        if(restored){[fm changeCurrentDirectoryPath:oldCwd];setPrefObject(@"general.game_directory",oldPref?:oldTarget.lastPathComponent);toggleIsolatedPref(NO);[PLProfiles updateCurrent];}
        [self message:restored?@"Switch could not be verified; original directory restored.":@"Switch could not be verified. Both data directories remain intact; restart before continuing."];
    }else{[fm removeItemAtPath:rollback error:nil];[NSNotificationCenter.defaultCenter postNotificationName:@"ReloadProfileList" object:nil];[NSNotificationCenter.defaultCenter postNotificationName:@"SelectedProfileChanged" object:nil];if(self.didChange)self.didChange();}
    [self refresh];
}
@end
