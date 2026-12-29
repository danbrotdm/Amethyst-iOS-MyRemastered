#import "DriftAppearance.h"
#import "DriftVisualPolicy.h"

static UIColor *RGB(unsigned rgb) {
    return [UIColor colorWithRed:((rgb>>16)&255)/255.0 green:((rgb>>8)&255)/255.0 blue:(rgb&255)/255.0 alpha:1];
}

static UIColor *customAccent,*customText,*customSurface;
static BOOL customGlassRim;
static UIColor *DriftHex(NSString *hex){if(![hex isKindOfClass:NSString.class])return nil;NSString *clean=[hex stringByReplacingOccurrencesOfString:@"#" withString:@""];if(clean.length!=6)return nil;unsigned c=0;NSScanner*s=[NSScanner scannerWithString:clean];return [s scanHexInt:&c]&&s.isAtEnd?RGB(c):nil;}
void DriftConfigurePalette(NSString *accent,NSString *text,NSString *surface,BOOL rim){customAccent=DriftHex(accent);customText=DriftHex(text);customSurface=DriftHex(surface);customGlassRim=rim;}
UIColor *DriftColor(DriftColorRole role, BOOL dark, BOOL home) {
    // Final approved V12 palette; scenic Home stays dark over the artwork.
    static const unsigned darkColors[]={0x0d1821,0x182c39,0x213846,0xf3f9fc,0xafc3d0,0xb6e5f8,0x34515f,0x8de0a0,0xffb2a8,0x132a35};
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
            if (dark) glass.tintColor=[DriftColor(DriftSurface,YES,NO) colorWithAlphaComponent:interactive?.30:.23];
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


UIImage *DriftGlyph(NSString *name,CGFloat points){
    UIImage *image=DriftIcon(name,YES);if(!image.CGImage||points<=0)return image;
    return [[UIImage imageWithCGImage:image.CGImage scale:CGImageGetWidth(image.CGImage)/points orientation:UIImageOrientationUp] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}
UIView *DriftIconWell(NSString *name,BOOL dark,UIColor *tone){
    UIView *well=[UIView new];UIColor*color=tone?:DriftColor(DriftAccent,dark,NO);well.backgroundColor=[color colorWithAlphaComponent:dark?.13:.10];well.layer.cornerRadius=11;well.layer.cornerCurve=kCACornerCurveContinuous;well.layer.borderWidth=1;well.layer.borderColor=[color colorWithAlphaComponent:.18].CGColor;
    UIImageView *icon=[[UIImageView alloc]initWithImage:DriftGlyph(name,18)];icon.tintColor=color;icon.contentMode=UIViewContentModeScaleAspectFit;icon.translatesAutoresizingMaskIntoConstraints=NO;[well addSubview:icon];
    [NSLayoutConstraint activateConstraints:@[[well.widthAnchor constraintEqualToConstant:34],[well.heightAnchor constraintEqualToConstant:34],[icon.widthAnchor constraintEqualToConstant:18],[icon.heightAnchor constraintEqualToConstant:18],[icon.centerXAnchor constraintEqualToAnchor:well.centerXAnchor],[icon.centerYAnchor constraintEqualToAnchor:well.centerYAnchor]]];well.userInteractionEnabled=NO;return well;
}
void DriftStylePrimary(UIButton *b,BOOL dark,BOOL home){
    b.backgroundColor=DriftColor(DriftAccent,dark,home);
    b.layer.cornerCurve=kCACornerCurveContinuous;b.layer.cornerRadius=22;
    b.layer.borderWidth=1;b.layer.borderColor=[[UIColor whiteColor] colorWithAlphaComponent:.36].CGColor;
}
void DriftSelectionFeedback(void){if(!UIAccessibilityIsReduceMotionEnabled())[[UISelectionFeedbackGenerator new] selectionChanged];}
static void DriftUpdateScrollMask(UIScrollView *s){
    UIEdgeInsets inset=s.adjustedContentInset;CGFloat w=s.bounds.size.width,h=s.bounds.size.height;
    BOOL horizontal=s.contentSize.width+inset.left+inset.right>w+2&&s.contentSize.height+inset.top+inset.bottom<=h+2;
    if(UIAccessibilityIsReduceTransparencyEnabled()){s.layer.mask=nil;return;}
    int edges=DriftScrollEdges(horizontal?s.contentOffset.x+inset.left:s.contentOffset.y+inset.top,horizontal?w:h,horizontal?s.contentSize.width+inset.left+inset.right:s.contentSize.height+inset.top+inset.bottom);
    if(!edges){s.layer.mask=nil;return;}
    CAGradientLayer *mask=[s.layer.mask isKindOfClass:CAGradientLayer.class]?(CAGradientLayer *)s.layer.mask:[CAGradientLayer layer];
    CGFloat length=MAX(1,horizontal?w:h),start=(edges&DriftScrollBefore)?MIN(.20,10/length):0,end=(edges&DriftScrollAfter)?MIN(.20,14/length):0;
    [CATransaction begin];[CATransaction setDisableActions:YES];mask.frame=s.bounds;mask.startPoint=CGPointZero;mask.endPoint=horizontal?CGPointMake(1,0):CGPointMake(0,1);
    mask.colors=@[(id)((edges&DriftScrollBefore)?UIColor.clearColor:UIColor.blackColor).CGColor,(id)UIColor.blackColor.CGColor,(id)UIColor.blackColor.CGColor,(id)((edges&DriftScrollAfter)?UIColor.clearColor:UIColor.blackColor).CGColor];mask.locations=@[@0,@(start),@(1-end),@1];if(s.layer.mask!=mask)s.layer.mask=mask;[CATransaction commit];
}
@implementation DriftHintScrollView
- (void)layoutSubviews{[super layoutSubviews];DriftUpdateScrollMask(self);}
@end
@implementation DriftHintTableView
- (void)layoutSubviews{[super layoutSubviews];DriftUpdateScrollMask(self);}
@end

void DriftSetGlassContrast(UIVisualEffectView *view,BOOL liquid,BOOL dark,BOOL interactive,CGFloat strength){
    UIVisualEffect *effect=DriftMaterial(liquid,dark,interactive);
#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 260000
    if(strength>=0&&liquid){if(@available(iOS 26.0,*)){if([effect isKindOfClass:UIGlassEffect.class])((UIGlassEffect*)effect).tintColor=[DriftColor(DriftSurface,dark,NO) colorWithAlphaComponent:strength];}}
#endif
    view.effect=effect;
}
