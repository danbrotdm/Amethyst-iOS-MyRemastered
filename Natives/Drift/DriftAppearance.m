#import "DriftAppearance.h"

static UIColor *RGB(unsigned rgb) {
    return [UIColor colorWithRed:((rgb>>16)&255)/255.0 green:((rgb>>8)&255)/255.0 blue:(rgb&255)/255.0 alpha:1];
}

static UIColor *customAccent,*customText,*customSurface;
static BOOL customGlassRim;
static UIColor *DriftHex(NSString *hex){if(![hex isKindOfClass:NSString.class])return nil;NSString *clean=[hex stringByReplacingOccurrencesOfString:@"#" withString:@""];if(clean.length!=6)return nil;unsigned c=0;NSScanner*s=[NSScanner scannerWithString:clean];return [s scanHexInt:&c]&&s.isAtEnd?RGB(c):nil;}
void DriftConfigurePalette(NSString *accent,NSString *text,NSString *surface,BOOL rim){customAccent=DriftHex(accent);customText=DriftHex(text);customSurface=DriftHex(surface);customGlassRim=rim;}
UIColor *DriftColor(DriftColorRole role, BOOL dark, BOOL home) {
    // Final approved V12 palette; scenic Home stays dark over the artwork.
    static const unsigned darkColors[]={0x0d1821,0x182c39,0x213846,0xf3f9fc,0xafc3d0,0xdceff9,0x34515f,0x8de0a0,0xffb2a8,0x132a35};
    static const unsigned lightColors[]={0xf2f6f7,0xffffff,0xe4edf1,0x162d37,0x536c77,0x254d61,0xccdae0,0x267449,0xb12c2e,0xffffff};
    if (role<DriftBackground || role>DriftPrimaryInk) role=DriftText;
    if(role==DriftAccent&&customAccent)return customAccent;
    if(role==DriftText&&customText)return customText;
    if(role==DriftSurface&&customSurface)return customSurface;
    if(role==DriftPrimaryInk&&customAccent){CGFloat r=0,g=0,b=0,a=0;[customAccent getRed:&r green:&g blue:&b alpha:&a];return (.2126*r+.7152*g+.0722*b)>.5?RGB(0x132a35):UIColor.whiteColor;}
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
    if(liquid&&customGlassRim){v.layer.borderColor=[DriftColor(DriftAccent,dark,NO) colorWithAlphaComponent:.5].CGColor;v.layer.borderWidth=1;}
    return v;
}
