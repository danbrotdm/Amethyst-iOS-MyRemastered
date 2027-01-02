#import "DriftLiveSpecialSettings.h"
#import "PLPreferences.h"
#import "LauncherPreferences.h"
#import "AI/AiSettings.h"
#import "UpdateChecker.h"
#import "utils.h"
#import "installer/modpack/CurseForgeAPI.h"
#import "Drift/DriftAppearance.h"
#import "BackgroundManager.h"
#import "DriftLiveRuntime.h"
#import "AMEGlassStyle.h"
#import "Drift/DriftAvatarCropViewController.h"
#import "Drift/DriftTouchCanvasViewController.h"
#import "Drift/DriftControlsLibraryViewController.h"
#import "Drift/DriftControlExpression.h"
#import "PLProfiles.h"
#import <PhotosUI/PhotosUI.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <math.h>
extern void initKeycodeTable(NSMutableArray*,NSMutableArray*);
@interface DriftKeyTest : NSObject<NSURLSessionTaskDelegate>
@end
@implementation DriftKeyTest
- (void)URLSession:(NSURLSession*)session task:(NSURLSessionTask*)task willPerformHTTPRedirection:(NSHTTPURLResponse*)response newRequest:(NSURLRequest*)request completionHandler:(void (^)(NSURLRequest*))completionHandler{completionHandler(nil);}
@end
static NSDictionary *SSField(NSString*key,NSString*title,NSString*kind,NSString*value,NSArray*options){NSMutableDictionary*f=[@{@"key":key,@"title":title,@"kind":kind,@"value":value?:@""}mutableCopy];if(options){f[@"options"]=options;for(NSDictionary*o in options)if([o[@"value"] isEqual:value])f[@"display"]=o[@"label"];}return f;}
static NSString *SSHome(void){const char*p=getenv("POJAV_HOME");return p?[@(p) stringByResolvingSymlinksInPath]:nil;}
@interface DriftLiveSpecialSettings ()<UIDocumentPickerDelegate,PHPickerViewControllerDelegate>
@property(nonatomic,weak) DriftProfileConfigViewController*page;
@property(nonatomic,weak) DriftControlsLibraryViewController *controlLibrary;
@property(nonatomic,copy) NSString*mode;
@property(nonatomic,strong) NSURLSession*testSession;
@property(nonatomic,strong) UITextView*promptView;
@property(nonatomic,copy) NSString *mediaPurpose,*mediaToken;
@property(nonatomic,strong) UIDocumentPickerViewController *filePicker;
@property(nonatomic,strong) PHPickerViewController *photoPicker;
@property(nonatomic,copy) NSString*gamepadPath,*gamepadHome;
@property(nonatomic,copy) NSData*gamepadOriginal;
@property(nonatomic,strong) NSDictionary*gamepadMappings;
@property(nonatomic,strong) NSArray*keyOptions;
@property(nonatomic,strong) NSDictionary*runtimeChoices;
@property(nonatomic,strong) DriftLiveRuntime*runtimeImporter;
@property(nonatomic,copy) NSString*touchMapPath,*touchMapHome,*touchEntry;
@property(nonatomic,copy) NSData*touchOriginal;
@property(nonatomic,strong) NSDictionary*touchMap;
@end
@implementation DriftLiveSpecialSettings
- (BOOL)isBusy{return self.runtimeImporter.busy;}
- (BOOL)allowed{return !self.canChange||self.canChange();}
- (UIViewController*)presenter{UIViewController*v=self.host;while(v.presentedViewController)v=v.presentedViewController;return v;}
- (void)alert:(NSString*)title message:(NSString*)message{UIAlertController*a=[UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];[[self presenter] presentViewController:a animated:YES completion:nil];}
- (void)change{if(self.didChange)self.didChange();}
- (void)openPage:(NSString*)title name:(NSString*)name fields:(NSArray*)fields{
    DriftProfileConfigViewController*page=[[DriftProfileConfigViewController alloc]initWithTitle:title dark:self.dark];self.page=page;[page applyName:name fields:fields];__weak typeof(self)w=self;
    page.didReturn=^{if(w.didReturnPage)w.didReturnPage();w.page=nil;w.mode=nil;};
    if(self.didOpenPage)self.didOpenPage(page);
}
- (BOOL)openRoute:(NSString*)route field:(NSDictionary*)field{
    if(![self allowed])return YES;
    if([route isEqual:@"curseforge"]){[self curseForgePage];return YES;}
    if([route isEqual:@"language"]){[self languagePage];return YES;}
    if([route isEqual:@"ai-system-prompt"]){[self promptPage];return YES;}
    if([route isEqual:@"background"]){[self backgroundPage];return YES;}
    if([route isEqual:@"mouse-pointer"]){[self pickMedia:@"pointer" photos:YES];return YES;}
    if([route isEqual:@"controls-editor"]){[self controlLibraryPage];return YES;}
    if([route isEqual:@"gamepad"]){[self gamepadPage];return YES;}
    if([route isEqual:@"runtimes"]){[self runtimePage];return YES;}
    if([route isEqual:@"touch-controller"]){[self touchControllerPage];return YES;}
    if([route isEqual:@"app-icon"]){[self iconPage];return YES;}
    if([route isEqual:@"keyboard"]){[self toggle:@"control.two_finger_keyboard" title:@"Two-finger keyboard shortcut"];return YES;}
    if([route isEqual:@"memory-help"]){
        unsigned long long m=NSProcessInfo.processInfo.physicalMemory/1048576;
        [self alert:@"Memory limits" message:[NSString stringWithFormat:@"Physical memory: %llu MB. iOS may terminate Minecraft before all device RAM is available to the app. If a large pack crashes, reduce allocation and resource use. Increasing allocation does not remove the system limit.",m]];return YES;
    }
    if([route isEqual:@"updates"]){[self updates];return YES;}
    if([route isEqual:@"reset_mouse_pointer"]){[self resetPointer];return YES;}
    if([route isEqual:@"erase_demo_data"]){[self eraseDemo];return YES;}
    return NO;
}
- (void)toggle:(NSString*)key title:(NSString*)title{
    BOOL current=getPrefBool(key);UIAlertController*a=[UIAlertController alertControllerWithTitle:title message:current?@"Currently enabled.":@"Currently disabled." preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self)w=self;
    [a addAction:[UIAlertAction actionWithTitle:current?@"Disable":@"Enable" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){if([w allowed]){setPrefBool(key,!current);[w change];}}]];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[[self presenter] presentViewController:a animated:YES completion:nil];
}
- (void)languagePage{
    self.mode=@"language";NSMutableArray*options=[NSMutableArray arrayWithObject:@{@"value":@"",@"label":@"Follow system"}];for(NSString*code in AmeLauncherAvailableLanguageCodes())[options addObject:@{@"value":code,@"label":AmeLauncherDisplayNameAnnotatedForLanguageCode(code)?:code}];
    NSString*value=AmeLauncherPreferredLanguageOverride()?:@"";NSArray*fields=@[SSField(@"language",@"Launcher language",@"picker",value,options),SSField(@"actual",@"Effective language",@"read",AmeLauncherEffectiveLanguageCode()?:@"",nil)];
    [self openPage:@"Language" name:@"Use system language or an available translation." fields:fields];__weak typeof(self)w=self;
    self.page.writeValue=^(NSString*k,NSString*v,void(^reply)(NSString*)){if(![w allowed]||(![v isEqual:@""]&&![AmeLauncherAvailableLanguageCodes() containsObject:v])){reply(@"Unavailable language.");return;}AmeLauncherSetPreferredLanguageOverride(v.length?v:nil);NSString*actual=AmeLauncherPreferredLanguageOverride()?:@"";if(![actual isEqual:v]){reply(@"Language preference did not save.");return;}[w.page applyName:@"Language preference saved. Available translations are used; some new UI strings may remain English." fields:@[SSField(@"language",@"Launcher language",@"picker",actual,options),SSField(@"actual",@"Effective language",@"read",AmeLauncherEffectiveLanguageCode()?:@"",nil)]];[w change];reply(nil);};
}
- (void)curseForgePage{
    self.mode=@"curseforge";[self openPage:@"CurseForge API key" name:@"The official API requires a key. The launcher can also use its configured mirror." fields:[self keyFields:@""]];
    __weak typeof(self)w=self;self.page.didOpenRoute=^(NSString*r){if([r isEqual:@"key-edit"])[w editKey];else if([r isEqual:@"key-test"])[w testKey];else if([r isEqual:@"key-clear"])[w clearKey];};
}
- (NSArray*)keyFields:(NSString*)status{
    NSString*key=PLPreferences.curseForgeAPIKey;NSString*label=key.length?@"Custom key saved":CurseForgeAPI.isAPIKeyConfigured?@"Bundled key available":@"No official key configured";
    return @[SSField(@"status",@"Credential",@"read",label,nil),SSField(@"key-edit",@"Enter or replace custom key",@"route",@"Edit",nil),SSField(@"key-test",@"Test saved custom key on official API",@"route",self.testSession?@"Testing…":@"Test",nil),SSField(@"key-clear",@"Clear custom key",@"route",@"Clear",nil),SSField(@"result",@"Test result",@"read",status.length?status:@"Not tested",nil)];
}
- (void)refreshKey:(NSString*)message{if([self.mode isEqual:@"curseforge"])[self.page applyName:@"Credentials are never displayed." fields:[self keyFields:message]];}
- (void)editKey{
    if(![self allowed])return;UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Custom CurseForge key" message:@"Leave blank to keep your existing key. A new value replaces it." preferredStyle:UIAlertControllerStyleAlert];[a addTextFieldWithConfigurationHandler:^(UITextField*f){f.secureTextEntry=YES;f.autocorrectionType=UITextAutocorrectionTypeNo;f.autocapitalizationType=UITextAutocapitalizationTypeNone;f.placeholder=@"API key";}];__weak UIAlertController*weakAlert=a;__weak typeof(self)w=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){if(![w allowed])return;NSString*key=[weakAlert.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];weakAlert.textFields.firstObject.text=@"";if(key.length){[PLPreferences setCurseForgeAPIKey:key];[w refreshKey:[PLPreferences.curseForgeAPIKey isEqual:key]?@"Key saved. Test it to verify official access.":@"Key could not be saved."];[w change];}}]];
    [[self presenter] presentViewController:a animated:YES completion:nil];
}
- (void)clearKey{
    UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Clear custom key?" message:@"The configured bundled key or mirror will remain available if supported." preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self)w=self;[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Clear" style:UIAlertActionStyleDestructive handler:^(UIAlertAction*x){if(![w allowed])return;[PLPreferences setCurseForgeAPIKey:nil];[w refreshKey:PLPreferences.curseForgeAPIKey.length?@"Could not clear custom key.":@"Custom key cleared."];[w change];}]];[[self presenter] presentViewController:a animated:YES completion:nil];
}
- (void)testKey{
    if(self.testSession||![self allowed])return;NSString*key=PLPreferences.curseForgeAPIKey;if(!key.length){[self refreshKey:@"Save a custom key first. A mirror response cannot verify a key."];return;}
    NSURLSessionConfiguration*c=NSURLSessionConfiguration.ephemeralSessionConfiguration;c.URLCache=nil;c.HTTPCookieStorage=nil;c.timeoutIntervalForRequest=15;c.requestCachePolicy=NSURLRequestReloadIgnoringLocalCacheData;
    NSURLSession*s=[NSURLSession sessionWithConfiguration:c delegate:[DriftKeyTest new] delegateQueue:nil];self.testSession=s;
    NSMutableURLRequest*r=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"https://api.curseforge.com/v1/mods/search?gameId=432&pageSize=1"]];[r setValue:key forHTTPHeaderField:@"x-api-key"];[r setValue:@"application/json" forHTTPHeaderField:@"Accept"];[self refreshKey:@"Testing official API…"];
    __weak typeof(self)w=self;[[s dataTaskWithRequest:r completionHandler:^(NSData*d,NSURLResponse*response,NSError*e){NSInteger code=[response isKindOfClass:NSHTTPURLResponse.class]?[(NSHTTPURLResponse*)response statusCode]:0;id body=d.length?[NSJSONSerialization JSONObjectWithData:d options:0 error:nil]:nil;BOOL ok=!e&&code==200&&[body isKindOfClass:NSDictionary.class]&&[body[@"data"] isKindOfClass:NSArray.class];dispatch_async(dispatch_get_main_queue(),^{if(w.testSession!=s)return;[s finishTasksAndInvalidate];w.testSession=nil;[w refreshKey:![PLPreferences.curseForgeAPIKey isEqual:key]?@"Key changed, test discarded.":ok?@"Official API accepted this key.":code==401||code==403?@"Official API rejected this key.":@"Could not verify official API access."];});}]resume];
}
- (void)promptPage{
    UIViewController*page=[UIViewController new];page.view.backgroundColor=UIColor.clearColor;UIColor*text=DriftColor(DriftText,self.dark,NO),*accent=DriftColor(DriftAccent,self.dark,NO);
    UILabel*heading=[UILabel new];heading.text=@"System prompt";heading.font=[UIFont systemFontOfSize:25 weight:UIFontWeightBold];heading.textColor=text;
    UITextView*editor=[UITextView new];editor.font=[UIFont systemFontOfSize:15];editor.textColor=text;editor.backgroundColor=DriftColor(DriftSurface,self.dark,NO);editor.layer.cornerRadius=22;editor.textContainerInset=UIEdgeInsetsMake(12,12,12,12);editor.text=AiSettings.sharedSettings.systemPrompt;editor.translatesAutoresizingMaskIntoConstraints=NO;
    __weak typeof(self)w=self;__weak UITextView*weakEditor=editor;UIButton*back=[UIButton buttonWithType:UIButtonTypeSystem],*reset=[UIButton buttonWithType:UIButtonTypeSystem],*save=[UIButton buttonWithType:UIButtonTypeSystem];
    for(UIButton*b in @[back,reset,save]){[b setTitleColor:accent forState:UIControlStateNormal];[b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;}
    [back setTitle:@"‹ Back" forState:UIControlStateNormal];[reset setTitle:@"Default" forState:UIControlStateNormal];[save setTitle:@"Save" forState:UIControlStateNormal];
    [back addAction:[UIAction actionWithHandler:^(__kindof UIAction*x){[weakEditor resignFirstResponder];if(w.didReturnPage)w.didReturnPage();}] forControlEvents:UIControlEventTouchUpInside];
    [reset addAction:[UIAction actionWithHandler:^(__kindof UIAction*x){weakEditor.text=AiSettings.defaultSystemPrompt;}] forControlEvents:UIControlEventTouchUpInside];
    [save addAction:[UIAction actionWithHandler:^(__kindof UIAction*x){if(![w allowed])return;AiSettings.sharedSettings.systemPrompt=weakEditor.text?:@"";[weakEditor resignFirstResponder];[w change];[w alert:@"System prompt" message:@"Saved for future AI sessions."];} ] forControlEvents:UIControlEventTouchUpInside];
    UIStackView*bar=[[UIStackView alloc]initWithArrangedSubviews:@[back,heading,reset,save]];bar.spacing=10;bar.alignment=UIStackViewAlignmentCenter;bar.translatesAutoresizingMaskIntoConstraints=NO;[heading setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];[page.view addSubview:bar];[page.view addSubview:editor];
    [NSLayoutConstraint activateConstraints:@[[bar.topAnchor constraintEqualToAnchor:page.view.topAnchor],[bar.leadingAnchor constraintEqualToAnchor:page.view.leadingAnchor],[bar.trailingAnchor constraintEqualToAnchor:page.view.trailingAnchor],[editor.topAnchor constraintEqualToAnchor:bar.bottomAnchor constant:8],[editor.leadingAnchor constraintEqualToAnchor:page.view.leadingAnchor],[editor.trailingAnchor constraintEqualToAnchor:page.view.trailingAnchor],[editor.bottomAnchor constraintEqualToAnchor:page.view.bottomAnchor]]];
    if(self.didOpenPage)self.didOpenPage(page);
}
- (void)updates{
    self.mode=@"updates";NSDictionary*info=NSBundle.mainBundle.infoDictionary;
    [self openPage:@"About & updates" name:@"Air Minecraft launcher" fields:@[SSField(@"version",@"Installed version",@"read",info[@"CFBundleShortVersionString"]?:@"Unknown",nil),SSField(@"build",@"Build",@"read",info[@"CFBundleVersion"]?:@"Unknown",nil),SSField(@"status",@"Update check",@"read",@"Checking…",nil)]];
    __weak typeof(self)w=self;__weak DriftProfileConfigViewController*page=self.page;
    [UpdateChecker checkForUpdateIgnoringSkipped:NO completion:^(UpdateInfo*i,NSError*e){if(w.page!=page)return;NSMutableArray*f=[NSMutableArray arrayWithArray:@[SSField(@"version",@"Installed version",@"read",i.currentVersion?:info[@"CFBundleShortVersionString"]?:@"Unknown",nil),SSField(@"build",@"Build",@"read",info[@"CFBundleVersion"]?:@"Unknown",nil),SSField(@"status",@"Update check",@"read",e||!i?@"Check failed":i.hasUpdate?(i.isPrerelease?@"Preview available":@"Update available"):@"Up to date",nil)]];if(i.latestVersion.length)[f addObject:SSField(@"latest",@"Latest version",@"read",i.latestVersion,nil)];if(i.releaseNotes.length)[f addObject:SSField(@"notes",i.releaseNotes,@"read",@"",nil)];if(i)[f addObject:SSField(@"release",@"Open release page",@"route",@"Open",nil)];[page applyName:@"Air Minecraft launcher" fields:f];page.didOpenRoute=^(NSString*r){if([r isEqual:@"release"])[UpdateChecker openReleasePageForInfo:i];};}];
}
- (NSArray*)backgroundFields{
    BackgroundManager*m=BackgroundManager.sharedManager;
    NSMutableArray*percent=[NSMutableArray array];for(NSInteger i=10;i<=100;i+=10)[percent addObject:@{@"value":[@(i) stringValue],@"label":[NSString stringWithFormat:@"%ld%%",(long)i]}];
    NSMutableArray*blur=[NSMutableArray arrayWithObject:@{@"value":@"0",@"label":@"0%"}];[blur addObjectsFromArray:percent];
    return @[SSField(@"status",@"Current background",@"read",m.currentType==BackgroundTypeImage?@"Image":m.currentType==BackgroundTypeVideo?@"Video":@"Drift scenery",nil),SSField(@"photo",@"Choose a photo",@"route",@"Photos",nil),SSField(@"file",@"Choose image file",@"route",@"Files",nil),SSField(@"video",@"Choose video file",@"route",@"Files",nil),SSField(@"effect",@"Background effect",@"picker",m.uiEffect==BackgroundUIEffectBlur?@"1":@"0",@[@{@"value":@"0",@"label":@"Translucent"},@{@"value":@"1",@"label":@"Blur"}]),SSField(@"opacity",@"Backdrop opacity",@"picker",[@(lround(m.uiOpacity*100)) stringValue],percent),SSField(@"blur",@"Blur intensity",@"picker",[@(lround(m.blurIntensity*100)) stringValue],blur),SSField(@"clear",@"Restore Drift scenery",@"route",@"Reset",nil)];
}
- (void)backgroundPage{
    self.mode=@"background";[self openPage:@"Launcher background" name:@"Customize the scenery without changing the launcher layout." fields:[self backgroundFields]];__weak typeof(self)w=self;
    self.page.didOpenRoute=^(NSString*r){if([r isEqual:@"photo"])[w pickMedia:@"background-image" photos:YES];else if([r isEqual:@"file"])[w pickMedia:@"background-image" photos:NO];else if([r isEqual:@"video"])[w pickMedia:@"background-video" photos:NO];else if([r isEqual:@"clear"])[w clearBackground];};
    self.page.writeValue=^(NSString*k,NSString*v,void(^reply)(NSString*)){if(![w allowed]){reply(@"Wait until the current operation finishes.");return;}BackgroundManager*m=BackgroundManager.sharedManager;if([k isEqual:@"effect"])m.uiEffect=[v isEqual:@"1"]?BackgroundUIEffectBlur:BackgroundUIEffectTranslucent;else if([k isEqual:@"opacity"])m.uiOpacity=[v doubleValue]/100;else if([k isEqual:@"blur"])m.blurIntensity=[v doubleValue]/100;else{reply(@"Unsupported setting.");return;}[w refreshBackground];reply(nil);};
}
- (void)refreshBackground{if([self.mode isEqual:@"background"])[self.page applyName:@"Customize the scenery without changing the launcher layout." fields:[self backgroundFields]];[self change];}
- (void)clearBackground{
    UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Restore Drift scenery?" message:@"Remove the imported background. Your original photo or video is not changed." preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self)w=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Restore" style:UIAlertActionStyleDestructive handler:^(UIAlertAction*x){if(![w allowed])return;[BackgroundManager.sharedManager clearBackground];[w refreshBackground];}]];[[self presenter] presentViewController:a animated:YES completion:nil];
}
- (void)pickMedia:(NSString*)purpose photos:(BOOL)photos{
    if(![self allowed]||self.filePicker||self.photoPicker)return;self.mediaPurpose=purpose;self.mediaToken=NSUUID.UUID.UUIDString;
    if(photos){PHPickerConfiguration*c=[PHPickerConfiguration new];c.filter=PHPickerFilter.imagesFilter;c.selectionLimit=1;self.photoPicker=[[PHPickerViewController alloc]initWithConfiguration:c];self.photoPicker.delegate=self;[[self presenter] presentViewController:self.photoPicker animated:YES completion:nil];}
    else{UTType*type=[purpose isEqual:@"control-import"]?UTTypeJSON:[purpose isEqual:@"background-video"]?UTTypeMovie:[purpose isEqual:@"runtime"]?([UTType typeWithFilenameExtension:@"xz"]?:UTTypeData):UTTypeImage;self.filePicker=[[UIDocumentPickerViewController alloc]initForOpeningContentTypes:@[type] asCopy:YES];self.filePicker.delegate=self;[[self presenter] presentViewController:self.filePicker animated:YES completion:nil];}
}
- (void)picker:(PHPickerViewController*)picker didFinishPicking:(NSArray<PHPickerResult*>*)results{
    if(picker!=self.photoPicker)return;self.photoPicker=nil;NSString*purpose=self.mediaPurpose,*token=self.mediaToken;NSItemProvider*provider=results.firstObject.itemProvider;
    [picker dismissViewControllerAnimated:YES completion:^{if(![provider canLoadObjectOfClass:UIImage.class])return;[provider loadObjectOfClass:UIImage.class completionHandler:^(id object,NSError*e){dispatch_async(dispatch_get_main_queue(),^{if([self.mediaToken isEqual:token]&&[self allowed])[self acceptImage:[object isKindOfClass:UIImage.class]?object:nil purpose:purpose];});}];}];
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController*)controller{if(controller==self.filePicker){self.filePicker=nil;self.mediaPurpose=nil;self.mediaToken=nil;}}
- (void)documentPicker:(UIDocumentPickerViewController*)controller didPickDocumentsAtURLs:(NSArray<NSURL*>*)urls{
    if(controller!=self.filePicker)return;self.filePicker=nil;NSString*purpose=self.mediaPurpose,*token=self.mediaToken;NSURL*url=urls.firstObject;if(!url||![self allowed])return;
    dispatch_async(dispatch_get_main_queue(),^{if(![self.mediaToken isEqual:token]||![self allowed])return;
        if([purpose isEqual:@"control-import"]){self.mediaPurpose=nil;self.mediaToken=nil;[self importControlLayout:url];return;}
        if([purpose isEqual:@"runtime"]){self.mediaPurpose=nil;self.mediaToken=nil;[self startRuntimeImport:url];return;}
        if([purpose isEqual:@"background-video"]){BOOL scoped=[url startAccessingSecurityScopedResource];AVURLAsset*asset=[AVURLAsset URLAssetWithURL:url options:nil];[asset loadValuesAsynchronouslyForKeys:@[@"playable"] completionHandler:^{NSError*error=nil;BOOL playable=[asset statusOfValueForKey:@"playable" error:&error]==AVKeyValueStatusLoaded&&asset.playable;dispatch_async(dispatch_get_main_queue(),^{if(![self.mediaToken isEqual:token]||![self allowed]){if(scoped)[url stopAccessingSecurityScopedResource];return;}self.mediaPurpose=nil;self.mediaToken=nil;if(!playable){if(scoped)[url stopAccessingSecurityScopedResource];[self alert:@"Video unavailable" message:@"Choose a playable local video."];return;}[BackgroundManager.sharedManager setVideoBackgroundWithURL:url completion:^(BOOL ok,NSError*e){if(scoped)[url stopAccessingSecurityScopedResource];if(ok)[self refreshBackground];else [self alert:@"Background import failed" message:e.localizedDescription?:@"Unable to import video."];}];});}];}
        else{BOOL scoped=[url startAccessingSecurityScopedResource];UIImage*image=[UIImage imageWithContentsOfFile:url.path];if(scoped)[url stopAccessingSecurityScopedResource];[self acceptImage:image purpose:purpose];}
    });
}
- (void)acceptImage:(UIImage*)image purpose:(NSString*)purpose{
    if(!image){[self alert:@"Image unavailable" message:@"Choose a valid image file."];return;}
    self.mediaPurpose=nil;self.mediaToken=nil;
    if([purpose isEqual:@"background-image"]){[BackgroundManager.sharedManager setImageBackground:image completion:^(BOOL ok,NSError*e){if(ok)[self refreshBackground];else [self alert:@"Background import failed" message:e.localizedDescription?:@"Unable to import image."];}];return;}
    if([purpose isEqual:@"pointer"]){
        NSString*home=SSHome(),*path=[home stringByAppendingPathComponent:@"controlmap/mouse_pointer.png"];if(!home.length||![path.stringByResolvingSymlinksInPath isEqual:path])return;NSData*data=UIImagePNGRepresentation(image);NSError*e=nil;
        if(!data||![NSFileManager.defaultManager createDirectoryAtPath:path.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:&e]||![data writeToFile:path options:NSDataWritingAtomic error:&e]){[self alert:@"Pointer import failed" message:e.localizedDescription?:@"Unable to save image."];return;}
        [NSNotificationCenter.defaultCenter postNotificationName:@"MousePointerUpdated" object:nil];[self change];[self alert:@"Mouse pointer" message:@"Custom pointer saved."];return;
    }
}
- (NSDictionary*)bundledIcons{
    NSDictionary*container=[NSBundle.mainBundle.infoDictionary[@"CFBundleIcons"] isKindOfClass:NSDictionary.class]?NSBundle.mainBundle.infoDictionary[@"CFBundleIcons"]:nil;return [container[@"CFBundleAlternateIcons"] isKindOfClass:NSDictionary.class]?container[@"CFBundleAlternateIcons"]:@{};
}
- (NSArray*)iconFields{
    UIApplication*app=UIApplication.sharedApplication;NSMutableArray*fields=[NSMutableArray arrayWithObject:SSField(@"current",@"Active Home Screen icon",@"read",app.alternateIconName?:@"Default",nil)];
    if(app.supportsAlternateIcons){[fields addObject:SSField(@"icon-default",@"Restore default icon",@"route",@"Use",nil)];for(NSString*name in [self.bundledIcons.allKeys sortedArrayUsingSelector:@selector(compare:)])[fields addObject:SSField([@"icon:" stringByAppendingString:name],name,@"route",@"Use",nil)];}else [fields addObject:SSField(@"unsupported",@"Alternate icons unsupported by this installation",@"read",@"",nil)];return fields;
}
- (void)iconPage{
    __weak UIApplication*app=UIApplication.sharedApplication;
    [self openPage:@"App icon" name:@"iOS supports only icons bundled in this app. Imported photos cannot replace a signed app icon." fields:[self iconFields]];__weak typeof(self)w=self;__weak DriftProfileConfigViewController*page=self.page;
    self.page.didOpenRoute=^(NSString*r){if(![w allowed]||!app.supportsAlternateIcons||(![r isEqual:@"icon-default"]&&![r hasPrefix:@"icon:"]))return;NSString*name=[r hasPrefix:@"icon:"]?[r substringFromIndex:5]:nil;if(name&&!w.bundledIcons[name])return;[app setAlternateIconName:name completionHandler:^(NSError*error){dispatch_async(dispatch_get_main_queue(),^{if(error){[w alert:@"Icon change failed" message:error.localizedDescription];return;}setPrefObject(@"general.appicon",app.alternateIconName?:@"AppIcon-Light");if(w.page==page)[page applyName:@"iOS confirmed the alternate icon selection." fields:[w iconFields]];[w change];});}];};
}
- (NSArray*)touchFiles{
    NSString*home=SSHome();if(!home.length)return @[];NSString*dir=[home stringByAppendingPathComponent:@"controlmap"];if(![dir.stringByResolvingSymlinksInPath isEqual:dir])return @[];NSMutableArray*a=[NSMutableArray array];for(NSString*n in [NSFileManager.defaultManager contentsOfDirectoryAtPath:dir error:nil]){NSString*p=[dir stringByAppendingPathComponent:n];if([n.pathExtension.lowercaseString isEqual:@"json"]&&[p.stringByResolvingSymlinksInPath isEqual:p]&&[[NSFileManager.defaultManager attributesOfItemAtPath:p error:nil][NSFileType] isEqual:NSFileTypeRegular])[a addObject:n];}return [a sortedArrayUsingSelector:@selector(localizedStandardCompare:)];
}

// Layout library: only regular local files, never replace the bundled templates.
- (NSArray *)airPresetNames{return @[@"air-minimal.json",@"air-classic.json",@"air-combat.json",@"air-builder.json",@"air-controller.json"];}
- (NSString *)airControlPath:(NSString *)name{
    if(![name isKindOfClass:NSString.class]||![[self touchFiles] containsObject:name])return nil;
    return [[SSHome() stringByAppendingPathComponent:@"controlmap"] stringByAppendingPathComponent:name];
}
- (NSData *)airControlData:(NSString *)name{
    NSString *path=[self airControlPath:name];if(!path)return nil;
    NSDictionary *attrs=[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];
    return [attrs fileSize]<=8*1024*1024?[NSData dataWithContentsOfFile:path]:nil;
}
- (NSDictionary *)airMapFromData:(NSData *)data{
    if(!data.length||data.length>8*1024*1024)return nil;
    id map=[NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:nil];
    return [map isKindOfClass:NSDictionary.class]&&[map[@"mControlDataList"] isKindOfClass:NSArray.class]?map:nil;
}
static BOOL AirLayoutNumber(id value,double min,double max){
    return [value isKindOfClass:NSNumber.class]&&isfinite([value doubleValue])&&[value doubleValue]>=min&&[value doubleValue]<=max;
}
static BOOL AirLayoutNode(id n,BOOL needsKeys){
    if(![n isKindOfClass:NSDictionary.class]||!AirLayoutNumber(n[@"width"],4,1024)||!AirLayoutNumber(n[@"height"],4,1024)||!AirLayoutNumber(n[@"opacity"],0,1))return NO;
    if(n[@"name"]&&![n[@"name"] isKindOfClass:NSString.class])return NO;
    if(n[@"airGlyph"]&&![n[@"airGlyph"] isKindOfClass:NSString.class])return NO;
    for(NSString *k in @[@"cornerRadius",@"strokeWidth",@"strokeColor",@"bgColor",@"displayInGame",@"displayInMenu",@"isToggle",@"isHideable",@"isSwipeable",@"passThruEnabled",@"airStyle",@"forwardLock"])
        if(n[k]&&![n[k] isKindOfClass:NSNumber.class])return NO;
    DriftControlMetrics m={812,389,[n[@"width"] doubleValue],[n[@"height"] doubleValue],2,100,1};double val;
    for(NSString*k in @[@"dynamicX",@"dynamicY"])if(![n[k] isKindOfClass:NSString.class]||!DriftControlEvaluate([n[k] UTF8String],m,&val))return NO;
    if(needsKeys||n[@"keycodes"]){NSArray *keys=n[@"keycodes"];if(![keys isKindOfClass:NSArray.class]||keys.count!=4)return NO;for(id key in keys)if(!AirLayoutNumber(key,-40,350)||floor([key doubleValue])!=[key doubleValue])return NO;}
    return YES;
}
- (BOOL)airValidImportedMap:(NSDictionary *)map{
    if(!map||!AirLayoutNumber(map[@"version"],7,7)||!AirLayoutNumber(map[@"scaledAt"],1,1000))return NO;
    if(map[@"airLayout"]&&![map[@"airLayout"] isKindOfClass:NSNumber.class])return NO;
    if(map[@"airControllerOnly"]&&![map[@"airControllerOnly"] isKindOfClass:NSNumber.class])return NO;
    NSUInteger total=0;
    for(NSString*k in @[@"mControlDataList",@"mJoystickDataList",@"mDrawerDataList"]){
        id rows=map[k];if(!rows)continue;if(![rows isKindOfClass:NSArray.class])return NO;total+=[rows count];if(total>512)return NO;
        for(id row in rows){if([k isEqual:@"mDrawerDataList"]){
            if(![row isKindOfClass:NSDictionary.class]||!AirLayoutNode(row[@"properties"],YES)||![@[@"LEFT",@"RIGHT",@"UP",@"DOWN",@"FREE"] containsObject:row[@"orientation"]?:@""])return NO;
            NSArray *children=row[@"buttonProperties"];if(![children isKindOfClass:NSArray.class])return NO;total+=children.count;if(total>512)return NO;for(id child in children)if(!AirLayoutNode(child,YES))return NO;
        }else if(!AirLayoutNode(row,YES))return NO;}
    }return YES;
}
- (void)refreshControlLibrary{
    NSArray *presets=[self airPresetNames],*titles=@[@"Minimal",@"Classic D-pad",@"Combat",@"Builder",@"Controller only"],*details=@[@"Clean thumb controls",@"Familiar directional buttons",@"Larger action cluster",@"Quick build tools",@"No touch overlay"];
    NSMutableArray *names=[presets mutableCopy];for(NSString*n in [self touchFiles])if(![presets containsObject:n])[names addObject:n];
    NSMutableArray *entries=[NSMutableArray array];
    for(NSString*name in names){NSDictionary*map=[self airMapFromData:[self airControlData:name]];if(!map)continue;NSUInteger index=[presets indexOfObject:name];BOOL preset=index!=NSNotFound;
        NSString *title=preset?titles[index]:[map[@"airName"] isKindOfClass:NSString.class]?map[@"airName"]:name.stringByDeletingPathExtension;
        [entries addObject:@{@"name":name,@"title":title,@"subtitle":preset?details[index]:@"Saved layout",@"preset":@(preset),@"map":map}];
    }
    [self.controlLibrary applyItems:entries active:[PLProfiles resolveKeyForCurrentProfile:@"defaultTouchCtrl"]?:getPrefObject(@"control.default_ctrl") leftHanded:getPrefBool(@"control.air_left_handed") autoHide:getPrefBool(@"control.hardware_hide")];
    [self.controlLibrary applyControllerDeadzone:getPrefFloat(@"control.air_controller_deadzone") sensitivity:getPrefFloat(@"control.air_controller_sensitivity")];
}
- (NSString *)createControlCopy:(NSDictionary *)map title:(NSString *)title{
    if(![self allowed]||!map)return nil;NSString*home=SSHome(),*dir=[home stringByAppendingPathComponent:@"controlmap"];
    if(!home.length||![dir.stringByResolvingSymlinksInPath isEqual:dir])return nil;
    NSMutableDictionary *copy=[map mutableCopy];copy[@"airName"]=title.length?title:@"My layout";[copy removeObjectForKey:@"airPreset"];
    NSString*name=[NSString stringWithFormat:@"air-custom-%@.json",NSUUID.UUID.UUIDString];
    NSData*d=[NSJSONSerialization dataWithJSONObject:copy options:NSJSONWritingPrettyPrinted error:nil];
    return d&&[d writeToFile:[dir stringByAppendingPathComponent:name] options:NSDataWritingWithoutOverwriting error:nil]?name:nil;
}
- (void)importControlLayout:(NSURL *)url{
    BOOL scoped=[url startAccessingSecurityScopedResource];NSNumber*size=nil;[url getResourceValue:&size forKey:NSURLFileSizeKey error:nil];
    NSData *data=size&&size.unsignedLongLongValue<=8*1024*1024?[NSData dataWithContentsOfURL:url]:nil;if(scoped)[url stopAccessingSecurityScopedResource];
    NSDictionary *map=[self airMapFromData:data];if(![self airValidImportedMap:map]){[self alert:@"Invalid layout" message:@"Choose a supported version 7 control JSON file with valid button properties and positions."];return;}
    NSString *name=[self createControlCopy:map title:url.lastPathComponent.stringByDeletingPathExtension];if(!name){[self alert:@"Import failed" message:@"Your existing layouts were not changed."];return;}
    [self refreshControlLibrary];[self.controlLibrary selectPersonalLayout:name];[self alert:@"Layout imported" message:@"The copy is in My layouts. Existing layouts are unchanged."];
}
- (void)editControlLibraryLayout:(NSString *)name duplicate:(BOOL)duplicate{
    if(![self allowed])return;NSData *data=[self airControlData:name];NSDictionary*map=[self airMapFromData:data];if(!map){[self alert:@"Layout unavailable" message:@"Choose a saved layout."];return;}
    if(duplicate||[[self airPresetNames] containsObject:name]){
        NSString*title=[map[@"airName"] isKindOfClass:NSString.class]?map[@"airName"]:name.stringByDeletingPathExtension;
        name=[self createControlCopy:map title:[title stringByAppendingString:@" copy"]];data=[self airControlData:name];if(!data){[self alert:@"Cannot make a copy" message:@"The original layout is unchanged."];return;}
    }
    NSString *path=[self airControlPath:name],*home=SSHome();__block NSData *expected=data;
    DriftTouchCanvasViewController *vc=[[DriftTouchCanvasViewController alloc]initWithMap:data preferredScale:getPrefFloat(@"control.button_scale") dark:self.dark];
    CGSize screen=self.host.view.window.windowScene.screen.bounds.size;if(screen.width<=0||screen.height<=0)screen=UIScreen.mainScreen.bounds.size;
    vc.gameAreaSize=getSafeArea(CGRectMake(0,0,MAX(screen.width,screen.height),MIN(screen.width,screen.height))).size;
    __weak typeof(self)w=self;
    vc.saveMap=^NSString*(NSData *d){
        if(![w allowed]||![home isEqual:SSHome()]||![path isEqual:[w airControlPath:name]]||![[w airControlData:name] isEqual:expected])return @"Layout changed. Reopen before saving.";
        if(![w airMapFromData:d])return @"Invalid layout.";
        NSError*e=nil;if(![d writeToFile:path options:NSDataWritingAtomic error:&e])return e.localizedDescription?:@"Unable to save.";
        expected=d;[w refreshControlLibrary];[w change];return nil;
    };
    vc.didReturn=^{[w refreshControlLibrary];[w.controlLibrary selectPersonalLayout:name];if(w.didReturnPage)w.didReturnPage();};[self refreshControlLibrary];[self.controlLibrary selectPersonalLayout:name];if(self.didOpenPage)self.didOpenPage(vc);
}

- (BOOL)airLayoutInUse:(NSString*)name{
    if([getPrefObject(@"control.default_ctrl") isEqual:name])return YES;
    for(id p in PLProfiles.current.profiles.allValues)if([p isKindOfClass:NSDictionary.class]&&[p[@"defaultTouchCtrl"] isEqual:name])return YES;
    return NO;
}
- (void)managePersonalLayout:(NSString*)name{
    if(![self allowed]||[[self airPresetNames] containsObject:name]||![self airControlPath:name])return;
    UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Manage layout" message:@"Keep your original layout or save a separate copy." preferredStyle:UIAlertControllerStyleActionSheet];__weak typeof(self)w=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Rename" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){
        NSData*expected=[w airControlData:name];NSDictionary*m=[w airMapFromData:expected];NSString*path=[w airControlPath:name];if(!m||!path)return;
        UIAlertController*rename=[UIAlertController alertControllerWithTitle:@"Rename layout" message:nil preferredStyle:UIAlertControllerStyleAlert];[rename addTextFieldWithConfigurationHandler:^(UITextField*f){f.text=[m[@"airName"] isKindOfClass:NSString.class]?m[@"airName"]:name.stringByDeletingPathExtension;}];__weak UIAlertController*wr=rename;
        [rename addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
        [rename addAction:[UIAlertAction actionWithTitle:@"Save" style:UIAlertActionStyleDefault handler:^(UIAlertAction*y){NSString*t=[wr.textFields.firstObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];if(!t.length||![w allowed]||![path isEqual:[w airControlPath:name]]||![[w airControlData:name] isEqual:expected])return;NSMutableDictionary*copy=[m mutableCopy];copy[@"airName"]=[t substringToIndex:MIN(t.length,80)];NSData*d=[NSJSONSerialization dataWithJSONObject:copy options:NSJSONWritingPrettyPrinted error:nil];if(![d writeToFile:path options:NSDataWritingAtomic error:nil]){[w alert:@"Rename failed" message:@"Original layout unchanged."];return;}[w refreshControlLibrary];}]];[[w presenter] presentViewController:rename animated:YES completion:nil];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Duplicate" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){[w editControlLibraryLayout:name duplicate:YES];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Export JSON" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){if(w.controlLibrary.didExport)w.controlLibrary.didExport(name);}]];
    if(![self airLayoutInUse:name])[a addAction:[UIAlertAction actionWithTitle:@"Delete layout" style:UIAlertActionStyleDestructive handler:^(UIAlertAction*x){
        UIAlertController*c=[UIAlertController alertControllerWithTitle:@"Delete saved layout?" message:@"This cannot be undone. Active and preset layouts cannot be deleted." preferredStyle:UIAlertControllerStyleAlert];[c addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
        [c addAction:[UIAlertAction actionWithTitle:@"Delete" style:UIAlertActionStyleDestructive handler:^(UIAlertAction*y){NSString*path=[w airControlPath:name];if(![w allowed]||!path||[w airLayoutInUse:name])return;if(![NSFileManager.defaultManager removeItemAtPath:path error:nil]){[w alert:@"Delete failed" message:@"Layout was not removed."];return;}[w refreshControlLibrary];}]];[[w presenter] presentViewController:c animated:YES completion:nil];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];UIViewController*p=[self presenter];a.popoverPresentationController.sourceView=p.view;a.popoverPresentationController.sourceRect=CGRectMake(CGRectGetMidX(p.view.bounds),CGRectGetMidY(p.view.bounds),1,1);[p presentViewController:a animated:YES completion:nil];
}

- (void)controlLibraryPage{
    DriftControlsLibraryViewController *vc=[[DriftControlsLibraryViewController alloc]initWithDark:self.dark];self.controlLibrary=vc;__weak typeof(self)w=self;
    vc.didReturn=^{if(w.didReturnPage)w.didReturnPage();};
    vc.didImport=^{[w pickMedia:@"control-import" photos:NO];};
    vc.didNew=^{NSString*name=[w createControlCopy:@{@"version":@7,@"scaledAt":@100,@"airLayout":@YES,@"mControlDataList":@[],@"mDrawerDataList":@[],@"mJoystickDataList":@[]} title:@"New layout"];if(name)[w editControlLibraryLayout:name duplicate:NO];else [w alert:@"Could not create layout" message:@"Check available storage."];};
    vc.didEdit=^(NSString*name,BOOL duplicate){[w editControlLibraryLayout:name duplicate:duplicate];};
    vc.didManage=^(NSString*name){[w managePersonalLayout:name];};
    vc.didExport=^(NSString*name){NSString *path=[w airControlPath:name];if(!path)return;UIActivityViewController*a=[[UIActivityViewController alloc]initWithActivityItems:@[[NSURL fileURLWithPath:path]] applicationActivities:nil];UIViewController*p=[w presenter];a.popoverPresentationController.sourceView=p.view;a.popoverPresentationController.sourceRect=CGRectMake(CGRectGetMidX(p.view.bounds),CGRectGetMidY(p.view.bounds),1,1);[p presentViewController:a animated:YES completion:nil];};
    vc.didApply=^(NSString*name,BOOL instanceOnly){
        if(![w allowed]||![w airControlPath:name])return;
        PLProfiles *profiles=PLProfiles.current;NSString*profileName=[profiles selectedProfileName];NSDictionary*original=[[profiles selectedProfile] copy];
        if(instanceOnly){NSMutableDictionary*replacement=[original mutableCopy];replacement[@"defaultTouchCtrl"]=name;NSError*error=nil;if(!profileName.length||!replacement||![profiles replaceProfileNamed:profileName expected:original replacement:replacement newName:profileName error:&error]){[w alert:@"Cannot apply layout" message:error.localizedDescription?:@"Select an instance first."];return;}}
        else setPrefObject(@"control.default_ctrl",name);
        [w refreshControlLibrary];[w change];
        if(!instanceOnly&&original[@"defaultTouchCtrl"])[w alert:@"Default saved" message:@"The selected instance has its own layout override. Use Selected instance to change it."];
    };
    vc.didSetLeftHanded=^(BOOL on){if([w allowed]){setPrefObject(@"control.air_left_handed",@(on));[w change];}};
    vc.didSetAutoHide=^(BOOL on){if([w allowed]){setPrefObject(@"control.hardware_hide",@(on));[w change];}};
    vc.didSetControllerInput=^(CGFloat deadzone,CGFloat sensitivity){if([w allowed]){setPrefObject(@"control.air_controller_deadzone",@(MAX(0,MIN(35,deadzone))));setPrefObject(@"control.air_controller_sensitivity",@(MAX(25,MIN(200,sensitivity))));}};
    vc.didController=^{[w gamepadPage];};[self refreshControlLibrary];if(self.didOpenPage)self.didOpenPage(vc);
}

- (BOOL)loadTouchMap:(NSString*)name{
    if(![name isKindOfClass:NSString.class]||!name.length||![[self touchFiles] containsObject:name])return NO;NSString*home=SSHome(),*path=[home stringByAppendingPathComponent:[@"controlmap" stringByAppendingPathComponent:name]];NSData*d=[NSData dataWithContentsOfFile:path];id m=d?[NSJSONSerialization JSONObjectWithData:d options:NSJSONReadingMutableContainers error:nil]:nil;if(![m isKindOfClass:NSDictionary.class]||![m[@"mControlDataList"] isKindOfClass:NSArray.class]||d.length>8*1024*1024)return NO;self.touchMapHome=home;self.touchMapPath=path;self.touchOriginal=d;self.touchMap=m;self.touchEntry=nil;return YES;
}
- (NSMutableDictionary*)touchNode:(NSDictionary*)record entry:(NSString*)entry{
    NSArray*p=[entry componentsSeparatedByString:@":"];if(p.count<2||p.count>3||![@[@"mControlDataList",@"mDrawerDataList",@"mJoystickDataList"] containsObject:p[0]])return nil;NSArray*a=record[p[0]];NSUInteger i=[p[1] integerValue];if(![a isKindOfClass:NSArray.class]||i>=a.count)return nil;id node=a[i];if(p.count==3){if(![p[0] isEqual:@"mDrawerDataList"]||![node isKindOfClass:NSDictionary.class])return nil;NSArray*b=node[@"buttonProperties"];NSUInteger j=[p[2] integerValue];if(![b isKindOfClass:NSArray.class]||j>=b.count)return nil;node=b[j];}else if(![p[0] isEqual:@"mControlDataList"]&&[node isKindOfClass:NSDictionary.class]&&[node[@"properties"] isKindOfClass:NSMutableDictionary.class])node=node[@"properties"];return [node isKindOfClass:NSMutableDictionary.class]?node:nil;
}
- (NSArray*)touchMapFields{
    NSMutableArray*f=[NSMutableArray array];if(self.touchEntry.length){NSMutableDictionary*node=[self touchNode:self.touchMap entry:self.touchEntry];if(!node)return @[];[f addObject:SSField(@"label",@"Button name",@"text",[node[@"name"] isKindOfClass:NSString.class]?node[@"name"]:@"",nil)];for(NSString*k in @[@"width",@"height",@"opacity",@"cornerRadius",@"strokeWidth"])if([node[k] isKindOfClass:NSNumber.class])[f addObject:SSField(k,k.capitalizedString,@"number",[node[k] description],nil)];for(NSString*k in @[@"displayInGame",@"displayInMenu",@"isToggle",@"isHideable",@"isSwipeable",@"passThruEnabled"])if([node[k] isKindOfClass:NSNumber.class])[f addObject:SSField(k,k,@"picker",[node[k] boolValue]?@"1":@"0",@[@{@"value":@"0",@"label":@"Off"},@{@"value":@"1",@"label":@"On"}])];
        NSArray*codes=node[@"keycodes"];if([codes isKindOfClass:NSArray.class])for(NSUInteger i=0;i<codes.count;i++)[f addObject:SSField([NSString stringWithFormat:@"key:%lu",(unsigned long)i],[NSString stringWithFormat:@"Key %lu",(unsigned long)(i+1)],@"picker",[codes[i] description],self.keyOptions)];return f;}
    NSMutableArray*choices=[NSMutableArray array];for(NSString*n in [self touchFiles])[choices addObject:@{@"value":n,@"label":n.stringByDeletingPathExtension}];[f addObject:SSField(@"layout",@"Touch layout",@"picker",self.touchMapPath.lastPathComponent?:@"",choices)];if(self.touchOriginal)[f addObject:SSField(@"visual-layout",@"Visual control editor",@"route",@"Open",nil)];for(NSString*k in @[@"mControlDataList",@"mDrawerDataList",@"mJoystickDataList"]){NSArray*rows=self.touchMap[k];if(![rows isKindOfClass:NSArray.class])continue;for(NSUInteger i=0;i<rows.count;i++){NSDictionary*n=rows[i];if(![n isKindOfClass:NSDictionary.class])continue;NSString*entry=[NSString stringWithFormat:@"%@:%lu",k,(unsigned long)i];NSString*label=[n[@"name"] isKindOfClass:NSString.class]&&[n[@"name"] length]?n[@"name"]:[NSString stringWithFormat:@"%@ %lu",[k isEqual:@"mDrawerDataList"]?@"Drawer":[k isEqual:@"mJoystickDataList"]?@"Joystick":@"Button",(unsigned long)(i+1)];[f addObject:SSField(entry,label,@"route",@"Edit",nil)];NSArray*children=n[@"buttonProperties"];if([children isKindOfClass:NSArray.class]&&[k isEqual:@"mDrawerDataList"])for(NSUInteger j=0;j<children.count;j++){NSDictionary*b=children[j];if(![b isKindOfClass:NSDictionary.class])continue;NSString*label=[NSString stringWithFormat:@"Drawer %lu · %@",(unsigned long)(i+1),[b[@"name"] isKindOfClass:NSString.class]&&[b[@"name"] length]?b[@"name"]:[NSString stringWithFormat:@"Button %lu",(unsigned long)(j+1)]];[f addObject:SSField([NSString stringWithFormat:@"%@:%lu",entry,(unsigned long)j],label,@"route",@"Edit",nil)];}}}return f;
}
- (BOOL)touchFileCurrent{
    return [SSHome() isEqual:self.touchMapHome]&&[self.touchMapPath.lastPathComponent isEqual:getPrefObject(@"control.default_ctrl")]&&[self.touchMapPath.stringByResolvingSymlinksInPath isEqual:self.touchMapPath]&&[[NSData dataWithContentsOfFile:self.touchMapPath] isEqual:self.touchOriginal];
}
- (void)visualTouchEditor{
    if(![self allowed]||![self touchFileCurrent]){[self alert:@"Layout changed" message:@"Reopen the selected layout before editing."];return;}
    NSString*path=self.touchMapPath;DriftTouchCanvasViewController*vc=[[DriftTouchCanvasViewController alloc]initWithMap:self.touchOriginal preferredScale:getPrefFloat(@"control.button_scale") dark:self.dark];
    CGSize screen=self.host.view.window.windowScene.screen.bounds.size;if(screen.width<=0||screen.height<=0)screen=UIScreen.mainScreen.bounds.size;
    CGRect game=getSafeArea(CGRectMake(0,0,MAX(screen.width,screen.height),MIN(screen.width,screen.height)));
    if(!isfinite(game.size.width)||!isfinite(game.size.height)||game.size.width<100||game.size.height<100){[self alert:@"Invalid control area" message:@"The saved game control area is too small to preview."];return;}
    vc.gameAreaSize=game.size;
    __weak typeof(self)w=self;__weak DriftProfileConfigViewController*parent=self.page;
    vc.saveMap=^NSString*(NSData*d){
        if(![w allowed]||![path isEqual:w.touchMapPath]||![w touchFileCurrent])return @"The selected layout changed. Reopen the editor before saving.";
        NSError*error=nil;id map=[NSJSONSerialization JSONObjectWithData:d options:NSJSONReadingMutableContainers error:&error];
        if(![map isKindOfClass:NSDictionary.class]||![map[@"mControlDataList"] isKindOfClass:NSArray.class]||d.length>8*1024*1024)return @"Invalid layout.";
        if(![d writeToFile:path options:NSDataWritingAtomic error:&error])return error.localizedDescription?:@"Could not write layout.";
        w.touchMap=map;w.touchOriginal=d;[parent applyName:@"Choose a layout and adjust individual buttons." fields:[w touchMapFields]];[w change];return nil;
    };
    vc.didReturn=^{if(w.didReturnPage)w.didReturnPage();};if(self.didOpenPage)self.didOpenPage(vc);
}
- (void)controlsPage{
    self.mode=@"controls-editor";self.touchMap=nil;self.touchMapPath=nil;self.touchEntry=nil;[self loadTouchMap:getPrefObject(@"control.default_ctrl")];NSMutableArray*names=[NSMutableArray array],*values=[NSMutableArray array],*options=[NSMutableArray array];initKeycodeTable(names,values);for(NSUInteger i=0;i<MIN(names.count,values.count);i++)[options addObject:@{@"value":[values[i] description],@"label":names[i]}];self.keyOptions=options;
    [self openPage:@"Touch controls" name:@"Choose a layout and adjust individual buttons." fields:[self touchMapFields]];__weak typeof(self)w=self;self.page.didReturn=^{if(w.touchEntry){w.touchEntry=nil;[w.page applyName:@"Choose a layout and adjust individual buttons." fields:[w touchMapFields]];}else if(w.didReturnPage)w.didReturnPage();};
    self.page.didOpenRoute=^(NSString*r){if([r isEqual:@"visual-layout"]){[w visualTouchEditor];return;}if([w touchNode:w.touchMap entry:r]){w.touchEntry=r;[w.page applyName:@"Editing selected button. Original position is retained." fields:[w touchMapFields]];}};
    self.page.writeValue=^(NSString*k,NSString*v,void(^reply)(NSString*)){
        if(![w allowed]){reply(@"Wait until the current operation finishes.");return;}
        if([k isEqual:@"layout"]){if(![w loadTouchMap:v]){reply(@"Invalid touch layout.");return;}setPrefObject(@"control.default_ctrl",v);}
        else{
            if(![SSHome() isEqual:w.touchMapHome]||![w.touchMapPath.lastPathComponent isEqual:getPrefObject(@"control.default_ctrl")]||![w.touchMapPath.stringByResolvingSymlinksInPath isEqual:w.touchMapPath]||![[NSData dataWithContentsOfFile:w.touchMapPath] isEqual:w.touchOriginal]){reply(@"The control layout changed. Reopen editor.");return;}
            NSMutableDictionary*m=[NSJSONSerialization JSONObjectWithData:w.touchOriginal options:NSJSONReadingMutableContainers error:nil],*node=[w touchNode:m entry:w.touchEntry];if(!node){reply(@"Button no longer exists.");return;}
            if([k isEqual:@"label"]){if(v.length>80){reply(@"Name too long.");return;}node[@"name"]=v;}
            else if([@[@"width",@"height",@"opacity",@"cornerRadius",@"strokeWidth"] containsObject:k]&&node[k]){NSScanner*scanner=[NSScanner scannerWithString:v];double n;BOOL valid=[scanner scanDouble:&n]&&scanner.isAtEnd&&isfinite(n)&&n>=0&&n<=([k isEqual:@"opacity"]?1:1024)&&(![@[@"width",@"height"] containsObject:k]||n>=4);if(!valid){reply(@"Enter a valid value (opacity 0–1, dimensions 4–1024).");return;}node[k]=@(n);}
            else if([k hasPrefix:@"key:"]){NSMutableArray*codes=node[@"keycodes"];NSUInteger i=[[k substringFromIndex:4] integerValue];BOOL valid=NO;for(NSDictionary*o in w.keyOptions)if([o[@"value"] isEqual:v])valid=YES;if(!valid||![codes isKindOfClass:NSMutableArray.class]||i>=codes.count){reply(@"Invalid key.");return;}codes[i]=@([v integerValue]);}
            else if([@[@"displayInGame",@"displayInMenu",@"isToggle",@"isHideable",@"isSwipeable",@"passThruEnabled"] containsObject:k]&&node[k]&&[@[@"0",@"1"] containsObject:v])node[k]=@([v boolValue]);
            else{reply(@"Unsupported field.");return;}
            NSError*e=nil;NSData*d=[NSJSONSerialization dataWithJSONObject:m options:NSJSONWritingPrettyPrinted error:&e];if(!d||![d writeToFile:w.touchMapPath options:NSDataWritingAtomic error:&e]){reply(e.localizedDescription?:@"Unable to save control layout.");return;}w.touchOriginal=d;w.touchMap=m;
        }
        [w.page applyName:w.touchEntry?@"Editing selected button. Original position is retained.":@"Choose a layout and adjust individual buttons." fields:[w touchMapFields]];[w change];reply(nil);
    };
}
- (NSArray*)gamepadFiles{
    NSString*home=SSHome();if(!home.length)return @[];NSString*dir=[home stringByAppendingPathComponent:@"controlmap/gamepads"];if(![dir.stringByResolvingSymlinksInPath isEqual:dir])return @[];
    NSMutableArray*files=[NSMutableArray array];for(NSString*n in [NSFileManager.defaultManager contentsOfDirectoryAtPath:dir error:nil]){NSString*p=[dir stringByAppendingPathComponent:n];if([n.pathExtension.lowercaseString isEqual:@"json"]&&[p.stringByResolvingSymlinksInPath isEqual:p]&&[[NSFileManager.defaultManager attributesOfItemAtPath:p error:nil][NSFileType] isEqual:NSFileTypeRegular])[files addObject:n];}
    return [files sortedArrayUsingSelector:@selector(localizedStandardCompare:)];
}
- (BOOL)loadGamepad:(NSString*)file{
    if(![file isKindOfClass:NSString.class]||!file.length||![[self gamepadFiles] containsObject:file])return NO;NSString*home=SSHome(),*path=[home stringByAppendingPathComponent:[@"controlmap/gamepads" stringByAppendingPathComponent:file]];NSData*d=[NSData dataWithContentsOfFile:path];id mappings=d?[NSJSONSerialization JSONObjectWithData:d options:NSJSONReadingMutableContainers error:nil]:nil;
    if(![mappings isKindOfClass:NSDictionary.class]||![mappings[@"mGameMappingList"] isKindOfClass:NSArray.class]||![mappings[@"mMenuMappingList"] isKindOfClass:NSArray.class])return NO;
    for(NSString*k in @[@"mGameMappingList",@"mMenuMappingList"])for(id row in mappings[k])if(![row isKindOfClass:NSDictionary.class]||![row[@"name"] isKindOfClass:NSString.class]||![row[@"gamepad_button"] respondsToSelector:@selector(integerValue)]||![row[@"keycode"] respondsToSelector:@selector(integerValue)])return NO;
    self.gamepadHome=home;self.gamepadPath=path;self.gamepadOriginal=d;self.gamepadMappings=mappings;return YES;
}
- (NSArray*)gamepadFields{
    NSMutableArray*choices=[NSMutableArray array];for(NSString*file in [self gamepadFiles])[choices addObject:@{@"value":file,@"label":file.stringByDeletingPathExtension}];
    NSMutableArray*f=[NSMutableArray arrayWithArray:@[SSField(@"file",@"Active mapping profile",@"picker",self.gamepadPath.lastPathComponent?:@"",choices),SSField(@"style",@"Controller labels",@"picker",getPrefObject(@"control.controller_type")?:@"xbox",@[@{@"value":@"xbox",@"label":@"Xbox"},@{@"value":@"playstation",@"label":@"PlayStation"}])]];
    if(!self.gamepadMappings){[f addObject:SSField(@"error",@"No valid mapping profile",@"read",@"",nil)];return f;}
    for(NSString*k in @[@"mGameMappingList",@"mMenuMappingList"]){NSArray*rows=self.gamepadMappings[k];for(NSUInteger i=0;i<rows.count;i++){NSDictionary*r=rows[i];NSString *title=[NSString stringWithFormat:@"%@ · %@",[k isEqual:@"mGameMappingList"]?@"Game":@"Menu",localize([NSString stringWithFormat:@"controller_configurator.%@.title.%@",getPrefObject(@"control.controller_type")?:@"xbox",r[@"name"]],r[@"name"])];[f addObject:SSField([NSString stringWithFormat:@"%@:%lu",k,(unsigned long)i],title,@"picker",[r[@"keycode"] description],self.keyOptions)];}}
    return f;
}
- (void)gamepadPage{
    self.mode=@"gamepad";self.gamepadPath=nil;self.gamepadMappings=nil;self.gamepadOriginal=nil;[self loadGamepad:getPrefObject(@"control.default_gamepad_ctrl")];NSMutableArray*names=[NSMutableArray array],*values=[NSMutableArray array],*options=[NSMutableArray array];initKeycodeTable(names,values);for(NSUInteger i=0;i<MIN(names.count,values.count);i++)[options addObject:@{@"value":[values[i] description],@"label":names[i]}];self.keyOptions=options;
    [self openPage:@"Controller configuration" name:@"Change game and menu mappings. Changes are saved to the selected profile." fields:[self gamepadFields]];__weak typeof(self)w=self;
    self.page.writeValue=^(NSString*k,NSString*v,void(^reply)(NSString*)){
        if(![w allowed]){reply(@"Wait until the current operation finishes.");return;}
        if([k isEqual:@"file"]){if(![w loadGamepad:v]){reply(@"Invalid controller mapping.");return;}setPrefObject(@"control.default_gamepad_ctrl",v);}
        else if([k isEqual:@"style"]){if(![@[@"xbox",@"playstation"] containsObject:v]){reply(@"Invalid controller style.");return;}setPrefObject(@"control.controller_type",v);}
        else{
            if(![SSHome() isEqual:w.gamepadHome]||![w.gamepadPath.lastPathComponent isEqual:getPrefObject(@"control.default_gamepad_ctrl")]||![w.gamepadPath.stringByResolvingSymlinksInPath isEqual:w.gamepadPath]||![[NSData dataWithContentsOfFile:w.gamepadPath] isEqual:w.gamepadOriginal]){reply(@"Mapping file changed. Reopen the editor.");return;}
            NSArray*parts=[k componentsSeparatedByString:@":"];if(parts.count!=2||![@[@"mGameMappingList",@"mMenuMappingList"] containsObject:parts[0]]){reply(@"Invalid mapping.");return;}BOOL code=NO;for(NSDictionary*o in w.keyOptions)if([o[@"value"] isEqual:v])code=YES;if(!code){reply(@"Unsupported key code.");return;}
            NSUInteger index=[parts[1] integerValue];NSMutableDictionary*m=[NSJSONSerialization JSONObjectWithData:w.gamepadOriginal options:NSJSONReadingMutableContainers error:nil];NSMutableArray*rows=m[parts[0]];if(index>=rows.count){reply(@"Mapping changed.");return;}rows[index][@"keycode"]=@([v integerValue]);NSError*e=nil;NSData*d=[NSJSONSerialization dataWithJSONObject:m options:NSJSONWritingPrettyPrinted error:&e];if(!d||![d writeToFile:w.gamepadPath options:NSDataWritingAtomic error:&e]){reply(e.localizedDescription?:@"Unable to save mapping.");return;}w.gamepadOriginal=d;w.gamepadMappings=m;
        }
        [w.page applyName:@"Saved mappings apply when the game loads." fields:[w gamepadFields]];[w change];reply(nil);
    };
}
- (NSDictionary*)runtimeOptions{
    NSMutableDictionary*result=[NSMutableDictionary dictionary];NSString*home=SSHome();NSArray*folders=@[[NSBundle.mainBundle.bundlePath stringByAppendingPathComponent:@"java_runtimes"],home?[home stringByAppendingPathComponent:@"java_runtimes"]:@""];
    for(NSUInteger i=0;i<folders.count;i++){NSString*dir=folders[i];if(!dir.length)continue;for(NSString*name in [NSFileManager.defaultManager contentsOfDirectoryAtPath:dir error:nil]){
        if([name hasPrefix:@"."])continue;NSString*p=[dir stringByAppendingPathComponent:name];if(![[NSFileManager.defaultManager attributesOfItemAtPath:p error:nil][NSFileType] isEqual:NSFileTypeDirectory]||[NSFileManager.defaultManager fileExistsAtPath:[p stringByAppendingPathComponent:@".installing"]])continue;
        NSDictionary*info=[DriftLiveRuntime runtimeInfoAtPath:p external:i!=0];if(!info)continue;NSString*key=info[@"major"];NSMutableArray*choices=result[key]?:[NSMutableArray array];[choices addObject:@{@"value":i?name:@"internal",@"label":[NSString stringWithFormat:@"%@ · %@",info[@"version"],i?name:@"Bundled"]}];result[key]=choices;
    }}return result;
}
- (NSArray*)runtimeFields{
    if(self.runtimeImporter.busy)return @[SSField(@"progress",@"Runtime import",@"read",self.runtimeImporter.status?:@"Preparing…",nil),SSField(@"cancel-import",@"Cancel import",@"route",@"Cancel",nil)];
    self.runtimeChoices=[self runtimeOptions];id rawHomes=getPrefObject(@"java.java_homes");NSDictionary*homes=[rawHomes isKindOfClass:NSDictionary.class]?rawHomes:@{},*defaults=[homes[@"0"] isKindOfClass:NSDictionary.class]?homes[@"0"]:@{};NSMutableArray*f=[NSMutableArray arrayWithObject:SSField(@"import",@"Import Java runtime archive",@"route",@"Choose file",nil)];NSArray*majors=[self.runtimeChoices.allKeys sortedArrayUsingSelector:@selector(localizedStandardCompare:)];
    for(NSArray*entry in @[@[@"1_16_5_older",@"Minecraft 1.16.5 and older"],@[@"1_17_newer",@"Minecraft 1.17 and newer"],@[@"execute_jar",@"Execute JAR"]]){NSMutableArray*c=[NSMutableArray array];for(NSString*major in majors)if(![entry[0] isEqual:@"1_17_newer"]||major.integerValue>=17)[c addObject:@{@"value":major,@"label":[@"Java " stringByAppendingString:major]}];[f addObject:SSField([@"default:" stringByAppendingString:entry[0]],entry[1],@"picker",[defaults[entry[0]] description]?:@"",c)];}
    for(NSString*major in majors){[f addObject:SSField([@"major:" stringByAppendingString:major],[@"Java " stringByAppendingString:major],@"picker",homes[major]?:@"",self.runtimeChoices[major])];for(NSDictionary*choice in self.runtimeChoices[major])if(![choice[@"value"] isEqual:@"internal"]&&![choice[@"value"] isEqual:homes[major]])[f addObject:SSField([@"remove-runtime:" stringByAppendingString:choice[@"value"]],[NSString stringWithFormat:@"Remove %@",choice[@"label"]],@"route",@"Remove",nil)];}
    return f;
}
- (void)refreshRuntime{if([self.mode isEqual:@"runtime"])[self.page applyName:@"Installed Java versions and defaults" fields:[self runtimeFields]];}
- (void)startRuntimeImport:(NSURL*)url{
    if(![self allowed]||self.runtimeImporter.busy)return;if(!self.runtimeImporter)self.runtimeImporter=[DriftLiveRuntime new];__weak typeof(self)w=self;
    self.runtimeImporter.didChange=^{[w refreshRuntime];};
    [self.runtimeImporter importURL:url completion:^(NSString*name,NSString*error){[w refreshRuntime];[w change];[w alert:name?@"Runtime imported":@"Runtime import ended" message:name?[NSString stringWithFormat:@"Imported %@. Select it for the appropriate Java version.",name]:error?:@"No runtime was published."]; }];[self change];
}
- (void)removeRuntime:(NSString*)name{
    if(![self allowed]||!name.length||![name isEqual:name.lastPathComponent]||[name hasPrefix:@"."])return;NSString*home=SSHome(),*parent=[home stringByAppendingPathComponent:@"java_runtimes"],*path=[parent stringByAppendingPathComponent:name];NSDictionary*info=[DriftLiveRuntime runtimeInfoAtPath:path external:YES];if(!home.length||![path.stringByResolvingSymlinksInPath isEqual:path]||!info)return;
    NSDictionary*attrs=[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];id raw=getPrefObject(@"java.java_homes");NSDictionary*homes=[raw isKindOfClass:NSDictionary.class]?raw:@{};for(id v in homes.allValues)if([v isKindOfClass:NSString.class]&&[v isEqual:name]){[self alert:@"Runtime in use" message:@"Select another runtime for that Java version before removing it."];return;}
    UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Remove Java runtime?" message:[NSString stringWithFormat:@"Remove only %@. Game saves and bundled runtimes remain intact.",name] preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self)w=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Remove" style:UIAlertActionStyleDestructive handler:^(UIAlertAction*x){if(![w allowed]||![SSHome() isEqual:home]||![path.stringByResolvingSymlinksInPath isEqual:path])return;NSDictionary*current=[NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];if(![current[NSFileSystemFileNumber] isEqual:attrs[NSFileSystemFileNumber]]||![current[NSFileModificationDate] isEqual:attrs[NSFileModificationDate]]){[w alert:@"Runtime changed" message:@"Reopen the runtime list before removing it."];return;}id latest=getPrefObject(@"java.java_homes");for(id v in [latest isKindOfClass:NSDictionary.class]?[latest allValues]:@[])if([v isKindOfClass:NSString.class]&&[v isEqual:name])return;NSError*e=nil;if(![NSFileManager.defaultManager removeItemAtPath:path error:&e]){[w alert:@"Removal failed" message:e.localizedDescription];return;}[w refreshRuntime];[w change];}]];[[self presenter] presentViewController:a animated:YES completion:nil];
}
- (void)runtimePage{
    self.mode=@"runtime";[self openPage:@"Manage runtimes" name:@"Installed Java versions and defaults" fields:[self runtimeFields]];__weak typeof(self)w=self;
    self.page.didOpenRoute=^(NSString*r){if([r isEqual:@"import"])[w pickMedia:@"runtime" photos:NO];else if([r isEqual:@"cancel-import"])[w.runtimeImporter cancel];else if([r hasPrefix:@"remove-runtime:"])[w removeRuntime:[r substringFromIndex:15]];};
    self.page.didReturn=^{if(w.runtimeImporter.busy)return;if(w.didReturnPage)w.didReturnPage();w.page=nil;w.mode=nil;};
    self.page.writeValue=^(NSString*k,NSString*v,void(^reply)(NSString*)){if(![w allowed]){reply(@"Wait until the current operation finishes.");return;}NSDictionary*choices=[w runtimeOptions];id rawHomes=getPrefObject(@"java.java_homes");NSMutableDictionary*homes=[rawHomes isKindOfClass:NSDictionary.class]?[rawHomes mutableCopy]:[NSMutableDictionary dictionary];BOOL valid=NO;
        if([k hasPrefix:@"default:"]){NSString*key=[k substringFromIndex:8];valid=[@[@"1_16_5_older",@"1_17_newer",@"execute_jar"] containsObject:key]&&choices[v]!=nil&&(![key isEqual:@"1_17_newer"]||v.integerValue>=17);if(valid){NSMutableDictionary*d=[homes[@"0"] mutableCopy]?:[NSMutableDictionary dictionary];d[key]=v;homes[@"0"]=d;}}
        else if([k hasPrefix:@"major:"]){NSString*key=[k substringFromIndex:6];for(NSDictionary*choice in choices[key])if([choice[@"value"] isEqual:v])valid=YES;if(valid)homes[key]=v;}
        if(!valid){reply(@"Runtime is no longer available.");return;}setPrefObject(@"java.java_homes",homes);if(![getPrefObject(@"java.java_homes") isEqual:homes]){reply(@"Runtime selection did not save.");return;}[w refreshRuntime];[w change];reply(nil);
    };
}
- (NSArray*)touchFields{
    NSArray*mode=@[@{@"value":@"0",@"label":@"Disabled"},@{@"value":@"1",@"label":@"UDP"},@{@"value":@"2",@"label":@"Static library"}];NSArray*yesNo=@[@{@"value":@"0",@"label":@"Off"},@{@"value":@"1",@"label":@"On"}];NSArray*intensity=@[@{@"value":@"1",@"label":@"Light"},@{@"value":@"2",@"label":@"Medium"},@{@"value":@"3",@"label":@"Heavy"}];
    return @[SSField(@"mode",@"Communication mode",@"picker",getPrefBool(@"control.mod_touch_enable")?[getPrefObject(@"control.mod_touch_mode") description]:@"0",mode),SSField(@"vibration",@"Vibration",@"picker",getPrefBool(@"control.mod_touch_vibrate_enable")?@"1":@"0",yesNo),SSField(@"intensity",@"Vibration intensity",@"picker",[getPrefObject(@"control.mod_touch_vibrate_intensity") description]?:@"2",intensity),SSField(@"about",@"About TouchController",@"route",@"Open",nil)];
}
- (void)touchControllerPage{
    self.mode=@"touch";[self openPage:@"TouchController" name:@"Mod communication and feedback" fields:[self touchFields]];__weak typeof(self)w=self;
    self.page.didOpenRoute=^(NSString*r){if([r isEqual:@"about"])[UIApplication.sharedApplication openURL:[NSURL URLWithString:@"https://github.com/TouchController/TouchController"] options:@{} completionHandler:nil];};
    self.page.writeValue=^(NSString*k,NSString*v,void(^reply)(NSString*)){if(![w allowed]){reply(@"Wait until the current operation completes.");return;}NSInteger n=v.integerValue;if([k isEqual:@"mode"]&&n>=0&&n<=2){NSString*env=getPrefObject(@"java.env_variables");if(![env isKindOfClass:NSString.class])env=@"";NSRegularExpression*regex=[NSRegularExpression regularExpressionWithPattern:@"(?<!\\S)TOUCH_CONTROLLER_PROXY=[0-9]+(?=\\s|$)" options:0 error:nil];env=[regex stringByReplacingMatchesInString:env options:0 range:NSMakeRange(0,env.length) withTemplate:@""];if(n==1)env=[env stringByAppendingString:env.length?@" TOUCH_CONTROLLER_PROXY=12450":@"TOUCH_CONTROLLER_PROXY=12450"];setPrefObject(@"java.env_variables",env);setPrefBool(@"control.mod_touch_enable",n!=0);setPrefObject(@"control.mod_touch_mode",@(n));}else if([k isEqual:@"vibration"]&&(n==0||n==1))setPrefBool(@"control.mod_touch_vibrate_enable",n!=0);else if([k isEqual:@"intensity"]&&n>=1&&n<=3)setPrefObject(@"control.mod_touch_vibrate_intensity",@(n));else{reply(@"Unsupported option.");return;}[w.page applyName:@"Mod communication and feedback" fields:[w touchFields]];[w change];reply(nil);};
}
- (void)resetPointer{
    NSString*home=SSHome();if(!home.length)return;NSString*path=[home stringByAppendingPathComponent:@"controlmap/mouse_pointer.png"];
    UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Reset mouse pointer?" message:@"Remove the custom pointer and restore the built-in appearance." preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self)w=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Reset" style:UIAlertActionStyleDestructive handler:^(UIAlertAction*x){if(![w allowed]||![SSHome() isEqual:home]||![path.stringByResolvingSymlinksInPath isEqual:path])return;NSError*e=nil;if([NSFileManager.defaultManager fileExistsAtPath:path]&&![NSFileManager.defaultManager removeItemAtPath:path error:&e]){[w alert:@"Reset failed" message:e.localizedDescription];return;}[NSNotificationCenter.defaultCenter postNotificationName:@"MousePointerUpdated" object:nil];[w change];}]];[[self presenter] presentViewController:a animated:YES completion:nil];
}
- (void)eraseDemo{
    NSString*home=SSHome();if(!home.length)return;NSString*path=[home stringByAppendingPathComponent:@".demo"];UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Erase demo game data?" message:@"Permanently remove only the demo directory, including demo saves. Regular instances are not affected." preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self)w=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Erase demo data" style:UIAlertActionStyleDestructive handler:^(UIAlertAction*x){if(![w allowed]||![SSHome() isEqual:home]||![path.stringByResolvingSymlinksInPath isEqual:path])return;NSError*e=nil;NSFileManager*fm=NSFileManager.defaultManager;if([fm fileExistsAtPath:path]&&![fm removeItemAtPath:path error:&e]){[w alert:@"Erase failed" message:e.localizedDescription];return;}if(![fm createDirectoryAtPath:path withIntermediateDirectories:YES attributes:nil error:&e]){[w alert:@"Demo data removed" message:@"Could not recreate its empty directory."];return;}[w change];[w alert:@"Demo data erased" message:@"The demo directory is now empty."];}]];[[self presenter] presentViewController:a animated:YES completion:nil];
}
@end
