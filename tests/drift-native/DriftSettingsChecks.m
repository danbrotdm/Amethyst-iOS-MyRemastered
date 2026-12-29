#import <UIKit/UIKit.h>
#import "../../Natives/Drift/DriftSettingsViewController.h"
static void Require(BOOL ok,NSString *reason){if(!ok)@throw [NSException exceptionWithName:@"DriftSettingsCheck" reason:reason userInfo:nil];}
static UIView *Find(UIView *v,NSString *identifier){
    if([v.accessibilityIdentifier isEqual:identifier])return v;
    for(UIView *child in v.subviews){UIView *found=Find(child,identifier);if(found)return found;}return nil;
}
static void Tap(UIView *v,NSString *identifier){UIControl *b=(UIControl *)Find(v,identifier);Require([b isKindOfClass:UIControl.class], [@"Missing setting " stringByAppendingString:identifier]);[b sendActionsForControlEvents:UIControlEventTouchUpInside];}
DriftSettingsViewController *DriftSettingsFixture(void){
    DriftSettingsViewController *vc=[[DriftSettingsViewController alloc]initWithDark:YES];
    NSMutableDictionary *values=[NSMutableDictionary dictionary];
    for(NSDictionary *field in DriftSettingsFields()){
        NSString *kind=field[@"kind"],*key=field[@"id"];
        if([kind isEqual:@"switch"])values[key]=@NO;
        else if([kind isEqual:@"slider"])values[key]=field[@"min"]?:@0;
        else if([kind isEqual:@"picker"])values[key]=[field[@"options"] firstObject]?:@"auto";
        else if([kind isEqual:@"text"])values[key]=@"";
    }
    values[@"video.resolution"]=@100;values[@"video.performance_hud"]=@YES;
    vc.readValue=^id(NSDictionary *field){return values[field[@"id"]];};
    vc.writeValue=^NSError *(NSDictionary *field,id value){values[field[@"id"]]=value;return nil;};
    vc.optionsForField=^NSArray *(NSDictionary *field){if([field[@"id"] isEqual:@"video.renderer"])return @[@{@"value":@"auto",@"label":@"Auto"},@{@"value":@"angle",@"label":@"ANGLE"}];return nil;};
    return vc;
}
void DriftCheckSettings(DriftSettingsViewController *vc){
    Require(DriftSettingsFields().count==96&&DriftSettingsDirectory().count==9,@"Settings schema must cover exact V12 inventory");
    UIView *v=vc.view;Tap(v,@"drift.settings.route.settings-video");
    UISwitch *toggle=(UISwitch *)Find(v,@"drift.settings.field.video.disable_game_vsync");Require([toggle isKindOfClass:UISwitch.class],@"Real toggle expected");
    toggle.on=YES;[toggle sendActionsForControlEvents:UIControlEventValueChanged];
    toggle=(UISwitch *)Find(v,@"drift.settings.field.video.disable_game_vsync");Require(toggle.on&&[vc.readValue(@{@"id":@"video.disable_game_vsync"}) boolValue],@"Switch must update exact preference and refresh");
    UISlider *slider=(UISlider *)Find(v,@"drift.settings.field.video.resolution");Require([slider isKindOfClass:UISlider.class],@"Real slider expected");slider.value=88;[slider sendActionsForControlEvents:UIControlEventValueChanged];
    Require([vc.readValue(@{@"id":@"video.resolution"}) integerValue]==88,@"Slider must dispatch exact typed preference");
    Tap(v,@"drift.settings.back");
    UISearchTextField *search=(UISearchTextField *)Find(v,@"drift.settings.search");search.text=@"resolution";[search sendActionsForControlEvents:UIControlEventEditingChanged];
    Require(Find(v,@"drift.settings.field.video.resolution")&&!Find(v,@"drift.settings.field.video.disable_game_vsync"),@"Search must expose matching actual setting");
    search.text=@"";[search sendActionsForControlEvents:UIControlEventEditingChanged];
    Require(Find(v,@"drift.settings.route.settings-java")!=nil,@"Clearing search restores settings directory");
    Tap(v,@"drift.settings.route.settings-general");
    Require(Find(v,@"drift.settings.field.general.appicon")&&!Find(v,@"drift.settings.field.general.custom_appicon")&&!Find(v,@"drift.settings.field.general.hidden_sidebar"),@"The native shell must not display duplicate icon actions or obsolete sidebar toggle");
    Tap(v,@"drift.settings.back");
}
