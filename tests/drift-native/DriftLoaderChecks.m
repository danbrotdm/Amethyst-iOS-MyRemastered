#import "../../Natives/Drift/DriftLoaderPickerViewController.h"
static void Require(BOOL ok,NSString *reason){if(!ok)@throw [NSException exceptionWithName:@"DriftLoader" reason:reason userInfo:nil];}
static UIView *Find(UIView *v,NSString *identifier){if([v.accessibilityIdentifier isEqual:identifier])return v;for(UIView *child in v.subviews){UIView *found=Find(child,identifier);if(found)return found;}return nil;}
static void Tap(UIView *v,NSString *identifier){UIControl *c=(UIControl *)Find(v,identifier);Require([c isKindOfClass:UIControl.class],[@"Missing control " stringByAppendingString:identifier]);[c sendActionsForControlEvents:UIControlEventTouchUpInside];}
DriftLoaderPickerViewController *DriftLoaderFixture(void){
    DriftLoaderPickerViewController *vc=[[DriftLoaderPickerViewController alloc]initWithMinecraft:@"1.21.1" dark:YES];vc.fetchChoices=^(NSString *kind,NSString *mc,DriftLoaderChoicesReply reply){DriftLoaderChoice *c=[DriftLoaderChoice new];c.kind=kind;c.minecraft=mc;c.version=@"0.16.0";c.label=c.version;c.raw=@{};reply(@[c],nil);};return vc;
}
void DriftCheckLoader(DriftLoaderPickerViewController *vc,BOOL version){
    UIView *v=vc.view;for(NSString *kind in @[@"vanilla",@"fabric",@"forge",@"quilt",@"neoforge",@"optifine"]){
        UIButton *button=(UIButton *)Find(v,[@"drift.loader.kind." stringByAppendingString:kind]);
        Require([button isKindOfClass:UIButton.class]&&[button imageForState:UIControlStateNormal]!=nil,@"Loader category or identity artwork missing");
        Require([button imageForState:UIControlStateNormal].renderingMode==UIImageRenderingModeAlwaysOriginal,@"Loader identity must retain original color");
    }
    [v layoutIfNeeded];
    if(v.bounds.size.width>=480){
        UIView *a=Find(v,@"drift.loader.kind.vanilla"),*b=Find(v,@"drift.loader.kind.fabric");
        CGRect ar=[a convertRect:a.bounds toView:v],br=[b convertRect:b.bounds toView:v];
        Require(fabs(ar.origin.y-br.origin.y)<1&&CGRectGetMaxX(ar)<=CGRectGetMinX(br),@"Wide loader choices must reflow into aligned pairs");
    }
    __block NSString *idn=nil;vc.didChoose=^(DriftLoaderChoice*c){idn=c.installedVersionIdentifier;};Tap(v,@"drift.loader.kind.fabric");Tap(v,@"drift.loader.version.0.16.0");Require([idn isEqual:@"fabric-loader-0.16.0-1.21.1"],@"Loader choice must preserve exact version ID");
    DriftLoaderChoice *bad=[DriftLoaderChoice new];bad.kind=@"fabric";bad.minecraft=@"../bad";bad.version=@"x";Require(!bad.installedVersionIdentifier,@"Unsafe loader identifier must fail");
    if(!version)Tap(v,@"drift.loader.back");
}
