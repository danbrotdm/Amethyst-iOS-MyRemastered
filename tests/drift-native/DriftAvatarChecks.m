#import "../../Natives/Drift/DriftAvatarCropViewController.h"
static UIButton *DriftFindAvatarButton(UIView *v,NSString *identifier){
    if([v isKindOfClass:UIButton.class]&&[v.accessibilityIdentifier isEqual:identifier])return (UIButton*)v;
    for(UIView*child in v.subviews){UIButton*button=DriftFindAvatarButton(child,identifier);if(button)return button;}return nil;
}
DriftAvatarCropViewController *DriftAvatarFixture(void){
    UIGraphicsImageRendererFormat *f=[UIGraphicsImageRendererFormat defaultFormat];f.scale=1;
    UIImage *image=[[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(640,480) format:f] imageWithActions:^(UIGraphicsImageRendererContext*c){[UIColor.systemBlueColor setFill];[c fillRect:CGRectMake(0,0,640,480)];[UIColor.systemYellowColor setFill];[c fillRect:CGRectMake(160,80,320,320)];}];
    return [[DriftAvatarCropViewController alloc]initWithImage:image dark:YES];
}
void DriftCheckAvatar(DriftAvatarCropViewController *vc){
    __block UIImage *result=nil;vc.didChoose=^(UIImage *image){result=image;};
    [vc.view layoutIfNeeded];UIButton *use=DriftFindAvatarButton(vc.view,@"drift.avatar.use");UIButton *cancel=DriftFindAvatarButton(vc.view,@"drift.avatar.cancel");
    if(!use||!cancel||!CGRectContainsRect(vc.view.bounds,use.frame)||!CGRectContainsRect(vc.view.bounds,cancel.frame))@throw [NSException exceptionWithName:@"AvatarCrop" reason:@"Crop actions do not fit" userInfo:nil];
    [use sendActionsForControlEvents:UIControlEventTouchUpInside];
    if(!result.CGImage||CGImageGetWidth(result.CGImage)!=256||CGImageGetHeight(result.CGImage)!=256)@throw [NSException exceptionWithName:@"AvatarCrop" reason:@"Crop output is not 256x256" userInfo:nil];
    vc.didChoose=nil;
}
