#import <UIKit/UIKit.h>
#import "../../Natives/Drift/DriftHomeView.h"

static void Require(BOOL value,NSString *reason){
    if(!value) @throw [NSException exceptionWithName:@"DriftHomeCheck" reason:reason userInfo:nil];
}
static UIView *Find(UIView *root,NSString *identifier) {
    if([root.accessibilityIdentifier isEqual:identifier]) return root;
    for(UIView *v in root.subviews){UIView *found=Find(v,identifier);if(found)return found;}
    return nil;
}
void DriftCheckHome(DriftHomeView *home, DriftLayout layout){
    [home setDriftLayout:layout];
    [home layoutIfNeeded];
    UIView *selector=Find(home,@"drift.home.selector");
    UIView *play=Find(home,@"drift.home.play");
    Require(selector && play,@"Missing selector or Play");
    CGRect a=[selector convertRect:selector.bounds toView:home];
    CGRect b=[play convertRect:play.bounds toView:home];
    Require(fabs(a.size.width-b.size.width)<1 && fabs(a.origin.x-b.origin.x)<1,@"Play and selector must align");
    Require(a.size.height>=44 && b.size.height>=44,@"Home actions too small");
    Require(CGRectGetMaxY(a)<=CGRectGetMinY(b),@"Home controls overlap");
    UIView *brand=Find(home,@"drift.home.brand"),*runtime=Find(home,@"drift.home.runtime"),*divider=Find(home,@"drift.home.status-divider"),*recents=Find(home,@"drift.home.recents"),*jit=Find(home,@"drift.home.jit");
    Require(brand&&brand.hidden==layout.landscape,@"Brand appears only on portrait Home");
    Require(runtime&&divider&&jit&&CGRectGetMaxX(jit.frame)<=CGRectGetMinX(divider.frame)&&CGRectGetMaxX(divider.frame)<=CGRectGetMinX(runtime.frame),@"Unified runtime status must have clear, non-overlapping left alignment");
    if(layout.landscape&&layout.twoColumns){CGRect r=[recents convertRect:recents.bounds toView:home];Require(fabs(r.origin.y-a.origin.y)<1&&fabs(r.size.width-a.size.width)<1,@"Recent card and selector share the same landscape top and width");}
    for(NSString *key in @[@"drift.home.tools",@"drift.home.account",@"drift.home.jit",@"drift.home.manage"]){
        UIView *v=Find(home,key);
        Require(v!=nil && v.alpha==1 && v.bounds.size.height>=44,@"Missing or faded Home action");
    }
}
