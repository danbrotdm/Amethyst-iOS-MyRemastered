#import "DriftLiveSettings.h"
#import "LauncherPreferences.h"
#import "AMEGlassStyle.h"
#import "AI/AiSettings.h"
#import <QuartzCore/QuartzCore.h>
#include <math.h>
extern BOOL debugLogEnabled;
extern BOOL DeviceNeedsDebugJITMapping(void);

static NSError *DriftPreferenceError(NSString *message){return [NSError errorWithDomain:@"DriftSettings" code:1 userInfo:@{NSLocalizedDescriptionKey:message}];}
static NSArray *DriftPreferenceOptions(NSArray *values,NSArray *labels){
    NSMutableArray *options=[NSMutableArray array];for(NSUInteger i=0;i<values.count;i++)[options addObject:@{@"value":values[i],@"label":i<labels.count?labels[i]:[values[i] description]}];return options;
}
@interface DriftLiveSettings ()<UIColorPickerViewControllerDelegate>
@property(nonatomic,weak) DriftSettingsViewController *controller;
@property(nonatomic,copy,nullable) NSString *colorKey;
@end
@implementation DriftLiveSettings
- (DriftSettingsViewController *)makeSettingsWithDark:(BOOL)dark{
    DriftSettingsViewController *vc=[[DriftSettingsViewController alloc]initWithDark:dark];self.controller=vc;
    vc.readValue=^id(NSDictionary *field){
        NSString *key=field[@"id"];
        if([key isEqual:@"general.glass_style"])return AMEGlassStyleStringFromEnum(AMEGlassStyleConfigured());
        if([key isEqual:@"general.glass_handdrawn"])return @(AMEGlassStyleHandDrawnOverlayEnabled());
        if([key isEqual:@"ai.safety_mode"])return [NSString stringWithFormat:@"%ld",(long)AiSettings.sharedSettings.safetyMode];
        if([key isEqual:@"ai.markdown_enabled"])return @(AiSettings.sharedSettings.markdownEnabled);
        if([key isEqual:@"ai.system_prompt"])return AiSettings.sharedSettings.systemPrompt;
        return getPrefObject(key);
    };
    vc.optionsForField=^NSArray *(NSDictionary *field){
        NSString *key=field[@"id"];
        if([key isEqual:@"video.renderer"])return DriftPreferenceOptions(getRendererKeys(NO),getRendererNames(NO));
        if([key isEqual:@"general.glass_style"]&&!AMEGlassStyleSystemSupportsLiquid())return DriftPreferenceOptions(@[@"auto",@"native"],@[NSLocalizedString(@"Auto",nil),NSLocalizedString(@"Native",nil)]);
        return DriftPreferenceOptions(field[@"options"]?:@[],field[@"labels"]?:@[]);
    };
    vc.rangeForField=^NSArray *(NSDictionary *field){
        if([field[@"id"] isEqual:@"java.allocated_memory"])return @[@250,@(MAX(250,(NSProcessInfo.processInfo.physicalMemory/1048576)*.85))];
        return @[field[@"min"]?:@0,field[@"max"]?:@1];
    };
    vc.isFieldEnabled=^BOOL(NSDictionary *field){
        NSString *key=field[@"id"];
        if([key isEqual:@"java.allocated_memory"])return !getPrefBool(@"java.auto_ram");
        if([key isEqual:@"control.slideable_hotbar"])return !getPrefBool(@"control.mod_touch_enable");
        if([key isEqual:@"video.performance_hud"])return [CAMetalLayer instancesRespondToSelector:NSSelectorFromString(@"developerHUDProperties")];
        if([key isEqual:@"general.glass_handdrawn"])return AMEGlassStyleUsesLiquidGlass();
        if([key isEqual:@"debug.debug_universal_script_jit"])return DeviceNeedsDebugJITMapping();
        if([key isEqual:@"debug.debug_always_attached_jit"])return getPrefBool(@"debug.debug_universal_script_jit");
        if([key isEqual:@"general.custom_appicon"])return UIApplication.sharedApplication.supportsAlternateIcons;
        return YES;
    };
    vc.writeValue=^NSError *(NSDictionary *field,id value){
        NSString *key=field[@"id"],*kind=field[@"kind"];
        if(!key.length||!value)return DriftPreferenceError(NSLocalizedString(@"Invalid setting value.",nil));
        if([kind isEqual:@"switch"]&&![value isKindOfClass:NSNumber.class])return DriftPreferenceError(NSLocalizedString(@"Invalid switch value.",nil));
        if([kind isEqual:@"slider"]){
            if(![value isKindOfClass:NSNumber.class])return DriftPreferenceError(NSLocalizedString(@"Invalid number.",nil));
            NSArray *range=[key isEqual:@"java.allocated_memory"]?@[@250,@(MAX(250,(NSProcessInfo.processInfo.physicalMemory/1048576)*.85))]:@[field[@"min"],field[@"max"]];
            if([value doubleValue]<[range.firstObject doubleValue]||[value doubleValue]>[range.lastObject doubleValue])return DriftPreferenceError(NSLocalizedString(@"Value is outside its supported range.",nil));
        }
        if([kind isEqual:@"picker"]){
            NSArray *choices=[key isEqual:@"video.renderer"]?getRendererKeys(NO):field[@"options"];
            if(![choices containsObject:value])return DriftPreferenceError(NSLocalizedString(@"Unsupported option.",nil));
        }
        if([key isEqual:@"general.glass_style"]){
            if([value isEqual:@"liquid"]&&!AMEGlassStyleSystemSupportsLiquid())return DriftPreferenceError(NSLocalizedString(@"Liquid Glass requires iOS 26 or newer.",nil));
            AMEGlassStyleSetConfigured(AMEGlassStyleEnumFromString(value));return nil;
        }
        if([key isEqual:@"general.glass_handdrawn"]){AMEGlassStyleSetHandDrawnOverlayEnabled([value boolValue]&&AMEGlassStyleUsesLiquidGlass());return nil;}
        if([key isEqual:@"ai.safety_mode"]){AiSettings.sharedSettings.safetyMode=(AiSafetyMode)[value integerValue];return nil;}
        if([key isEqual:@"ai.markdown_enabled"]){AiSettings.sharedSettings.markdownEnabled=[value boolValue];return nil;}
        if([key isEqual:@"ai.system_prompt"]){AiSettings.sharedSettings.systemPrompt=value;return nil;}
        if([key isEqual:@"general.appicon"]){if(self.didOpenRoute)self.didOpenRoute(@"app-icon",field);return nil;}
        setPrefObject(key,value);
        id stored=getPrefObject(key);if(![[stored description] isEqual:[value description]])return DriftPreferenceError(NSLocalizedString(@"The preference did not save.",nil));
        if([key isEqual:@"general.ui_theme"])[NSNotificationCenter.defaultCenter postNotificationName:@"UIThemeChanged" object:value];
        if([key isEqual:@"general.debug_logging"])debugLogEnabled=[value boolValue];
        if([key isEqual:@"control.menu_button_visible"])[NSNotificationCenter.defaultCenter postNotificationName:@"AmeGameMenuButtonVisibilityChanged" object:value];
        return nil;
    };
    vc.didOpenRoute=^(NSString *route,NSDictionary *field){[self openRoute:route field:field];};
    return vc;
}
- (void)openRoute:(NSString *)route field:(NSDictionary *)field{
    if([route isEqual:@"reset_warnings"]){resetWarnings();[self.controller refreshSettings];return;}
    if([route isEqual:@"reset_settings"]||[route isEqual:@"reset_appearance_colors"]){
        BOOL colors=[route isEqual:@"reset_appearance_colors"];
        UIAlertController *alert=[UIAlertController alertControllerWithTitle:colors?NSLocalizedString(@"Reset theme colors?",nil):NSLocalizedString(@"Reset all settings?",nil) message:NSLocalizedString(@"This resets preferences, not game saves.",nil) preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Cancel",nil) style:UIAlertActionStyleCancel handler:nil]];__weak typeof(self) weakSelf=self;
        [alert addAction:[UIAlertAction actionWithTitle:NSLocalizedString(@"Reset",nil) style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *action){
            if(colors){for(NSString *key in @[@"general.accent_color",@"general.text_color",@"general.card_color"])setPrefObject(key,@"");[NSNotificationCenter.defaultCenter postNotificationName:@"LauncherAppearanceChanged" object:nil];}else{loadPreferences(YES);[NSNotificationCenter.defaultCenter postNotificationName:@"LauncherAppearanceChanged" object:nil];}[weakSelf.controller refreshSettings];
        }]];[self.controller presentViewController:alert animated:YES completion:nil];return;
    }
    if([route isEqual:@"colors"]){
        NSDictionary *keys=@{@"custom_accent_color":@"general.accent_color",@"custom_text_color":@"general.text_color",@"custom_card_color":@"general.card_color"};
        NSString *key=keys[field[@"key"]];if(!key)return;
        self.colorKey=key;UIColorPickerViewController *picker=[UIColorPickerViewController new];picker.delegate=self;picker.supportsAlpha=NO;
        NSString *hex=getPrefObject(key);if([hex isKindOfClass:NSString.class]){
            NSScanner *scanner=[NSScanner scannerWithString:[hex stringByReplacingOccurrencesOfString:@"#" withString:@""]];unsigned value=0;if([scanner scanHexInt:&value]&&scanner.isAtEnd&&value<=0xFFFFFF)picker.selectedColor=[UIColor colorWithRed:((value>>16)&255)/255.0 green:((value>>8)&255)/255.0 blue:(value&255)/255.0 alpha:1];
        }[self.controller presentViewController:picker animated:YES completion:nil];return;
    }
    if(self.didOpenRoute)self.didOpenRoute(route,field);
}
- (void)colorPickerViewControllerDidFinish:(UIColorPickerViewController *)picker{
    NSString *key=self.colorKey;self.colorKey=nil;if(!key.length)return;CGFloat r,g,b,a;
    if([picker.selectedColor getRed:&r green:&g blue:&b alpha:&a]){NSString *hex=[NSString stringWithFormat:@"%02X%02X%02X",(unsigned)lround(r*255),(unsigned)lround(g*255),(unsigned)lround(b*255)];setPrefObject(key,hex);[NSNotificationCenter.defaultCenter postNotificationName:@"LauncherAppearanceChanged" object:nil];[self.controller refreshSettings];}
}
@end
