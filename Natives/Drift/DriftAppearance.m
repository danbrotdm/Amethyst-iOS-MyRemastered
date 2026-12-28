#import "DriftAppearance.h"

static UIColor *RGB(unsigned rgb) {
    return [UIColor colorWithRed:((rgb>>16)&255)/255.0 green:((rgb>>8)&255)/255.0 blue:(rgb&255)/255.0 alpha:1];
}

UIColor *DriftColor(DriftColorRole role, BOOL dark, BOOL home) {
    // Final approved V12 palette; scenic Home stays dark over the artwork.
    static const unsigned darkColors[]={0x0d1821,0x182c39,0x213846,0xf3f9fc,0xafc3d0,0xdceff9,0x34515f,0x8de0a0,0xffb2a8,0x132a35};
    static const unsigned lightColors[]={0xf2f6f7,0xffffff,0xe4edf1,0x162d37,0x536c77,0x254d61,0xccdae0,0x267449,0xb12c2e,0xffffff};
    if (role<DriftBackground || role>DriftPrimaryInk) role=DriftText;
    return RGB((dark||home?darkColors:lightColors)[role]);
}

UIImage *DriftIcon(NSString *name, BOOL templateImage) {
    NSString *path=[NSBundle.mainBundle pathForResource:name ofType:@"png" inDirectory:@"DriftIcons"];
    UIImage *loaded=path?[UIImage imageWithContentsOfFile:path]:nil;
    if (!loaded.CGImage) return nil;
    UIImage *scaled=[UIImage imageWithCGImage:loaded.CGImage scale:3 orientation:UIImageOrientationUp];
    return [scaled imageWithRenderingMode:templateImage?UIImageRenderingModeAlwaysTemplate:UIImageRenderingModeAlwaysOriginal];
}

UIVisualEffect *DriftMaterial(BOOL liquid, BOOL dark, BOOL interactive) {
#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 260000
    if (liquid) {
        if (@available(iOS 26.0,*)) {
            UIGlassEffect *glass=[UIGlassEffect effectWithStyle:UIGlassEffectStyleRegular];
            glass.interactive=interactive;
            if (dark && interactive) glass.tintColor=[DriftColor(DriftSurface,YES,NO) colorWithAlphaComponent:.45];
            return glass;
        }
    }
#endif
    return [UIBlurEffect effectWithStyle:dark?UIBlurEffectStyleSystemMaterialDark:UIBlurEffectStyleSystemMaterialLight];
}

UIVisualEffectView *DriftGlass(BOOL liquid, BOOL dark, BOOL interactive, CGFloat radius) {
    UIVisualEffectView *v=[[UIVisualEffectView alloc] initWithEffect:DriftMaterial(liquid,dark,interactive)];
    v.alpha=1;
    v.layer.cornerRadius=radius;
    v.layer.cornerCurve=kCACornerCurveContinuous;
    v.clipsToBounds=YES;
    return v;
}
