// Compiled and executed in an iOS UIKit test host, not Linux portable preflight.
#import <UIKit/UIKit.h>
#import "../../Natives/Drift/DriftNavigationView.h"
#import "../../Natives/Drift/DriftAppearance.h"

static void Require(BOOL value, NSString *reason) {
    if (!value) @throw [NSException exceptionWithName:@"DriftVisualCheck" reason:reason userInfo:nil];
}
void DriftCheckNavigation(DriftNavigationView *nav, DriftLayout layout) {
    [nav setDriftLayout:layout];
    [nav layoutIfNeeded];
    NSUInteger count=0;
    for(UIView *v in nav.contentView.subviews){
        if(![v isKindOfClass:UIControl.class]) continue;
        count++;
        UIControl *control=(UIControl *)v;
        Require(control.bounds.size.width>=44 && control.bounds.size.height>=44,@"Navigation hit target is too small");
        UIImageView *icon=nil; UILabel *label=nil;
        for (UIView *child in control.subviews) {
            if([child isKindOfClass:UIImageView.class]) icon=(UIImageView *)child;
            if([child isKindOfClass:UILabel.class]) label=(UILabel *)child;
        }
        Require(icon.image!=nil && label.text.length>0,@"Missing native icon or label");
        Require(fabs(icon.bounds.size.width-19)<.5,@"Refined native navigation glyph should be 19pt");
        Require(CGRectGetMaxY(icon.frame)<=CGRectGetMinY(label.frame),@"Native icon is not above its label");
        Require(CGRectContainsRect(control.bounds,icon.frame) && CGRectContainsRect(control.bounds,label.frame),@"Icon/label clipped");
        CGFloat scaledWidth=[label.text sizeWithAttributes:@{NSFontAttributeName:[label.font fontWithSize:label.font.pointSize*label.minimumScaleFactor]}].width;
        Require(ceil(scaledWidth)<=label.bounds.size.width+0.5,[NSString stringWithFormat:@"Caption %@ cannot fit at minimum scale",label.text]);
        Require(icon.alpha==1 && label.alpha==1 && nav.alpha==1,@"Navigation content is faded");
        Require(control.accessibilityLabel.length>0,@"Navigation action lacks accessibility text");
    }
    Require(count==5,@"Expected exactly five navigation actions");
}
