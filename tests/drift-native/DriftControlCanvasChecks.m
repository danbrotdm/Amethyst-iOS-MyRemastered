#import "../../Natives/Drift/DriftTouchCanvasViewController.h"
// Exercise the actual drag handler without relying on external tap automation.
@interface DriftTouchCanvasViewController (DragFixture)
- (void)drag:(UIPanGestureRecognizer*)pan;
@end
@interface DriftFixturePan : UIPanGestureRecognizer
@property(nonatomic) UIGestureRecognizerState fixtureState;
@property(nonatomic) CGPoint fixtureTranslation;
@end
@implementation DriftFixturePan
- (UIGestureRecognizerState)state{return self.fixtureState;}
- (CGPoint)translationInView:(UIView*)view{return self.fixtureTranslation;}
@end
static UIButton*ControlButton(UIView*v,NSString*identifier){
    if([v isKindOfClass:UIButton.class]&&[v.accessibilityIdentifier isEqual:identifier])return (UIButton*)v;
    for(UIView*c in v.subviews){UIButton*b=ControlButton(c,identifier);if(b)return b;}return nil;
}
DriftTouchCanvasViewController*DriftControlFixture(void){
    NSArray*buttons=@[
        @{@"name":@"W",@"width":@48,@"height":@48,@"dynamicX":@"0.12 * ${screen_width}",@"dynamicY":@"0.55 * ${screen_height}",@"keycodes":@[@87,@0,@0,@0]},
        @{@"name":@"Jump",@"width":@60,@"height":@44,@"dynamicX":@"0.88 * ${screen_width} - ${width}",@"dynamicY":@"0.85 * ${screen_height} - ${height}",@"keycodes":@[@32,@0,@0,@0]},
        @{@"name":@"Inventory",@"width":@48,@"height":@36,@"dynamicX":@"0.85 * ${screen_width}",@"dynamicY":@"0.2 * ${screen_height}",@"keycodes":@[@69,@0,@0,@0]}
    ];
    NSDictionary*fixture=@{@"version":@6,@"scaledAt":@100,@"mControlDataList":buttons,@"mDrawerDataList":@[],@"mJoystickDataList":@[],@"unknown":@"preserve"};
    return [[DriftTouchCanvasViewController alloc]initWithMap:[NSJSONSerialization dataWithJSONObject:fixture options:0 error:nil] preferredScale:100 dark:YES];
}
void DriftCheckControlCanvas(DriftTouchCanvasViewController*vc){
    [vc.view layoutIfNeeded];UIButton*add=ControlButton(vc.view,@"drift.controls.action.+ Jump"),*save=ControlButton(vc.view,@"drift.controls.action.Save"),*undo=ControlButton(vc.view,@"drift.controls.action.Undo"),*movement=ControlButton(vc.view,@"drift.controls.mControlDataList.0");
    if(!add||!save||!undo||!movement||!ControlButton(vc.view,@"drift.controls.list.0")||save.enabled||!CGRectContainsRect(vc.view.bounds,save.frame)||CGRectGetWidth(movement.bounds)<=0)@throw [NSException exceptionWithName:@"ControlCanvas" reason:@"Initial controls or actions unavailable" userInfo:nil];
    __block NSData*saved=nil;vc.saveMap=^NSString*(NSData*d){saved=d;return nil;};
    [add sendActionsForControlEvents:UIControlEventTouchUpInside];if(!save.enabled||!undo.enabled||saved)@throw [NSException exceptionWithName:@"ControlCanvas" reason:@"Add did not stay staged" userInfo:nil];
    [undo sendActionsForControlEvents:UIControlEventTouchUpInside];if(save.enabled||saved)@throw [NSException exceptionWithName:@"ControlCanvas" reason:@"Undo did not restore clean state" userInfo:nil];
    // Move a real fixture button using the production pan handler. A move
    // must stay staged and modify only its normalized position expressions.
    movement=ControlButton(vc.view,@"drift.controls.mControlDataList.0");[vc.view layoutIfNeeded];
    DriftFixturePan*pan=[DriftFixturePan new];[movement addGestureRecognizer:pan];pan.fixtureState=UIGestureRecognizerStateBegan;[vc drag:pan];
    pan.fixtureTranslation=CGPointMake(24,12);pan.fixtureState=UIGestureRecognizerStateEnded;[vc drag:pan];[movement removeGestureRecognizer:pan];
    if(!save.enabled||saved)@throw [NSException exceptionWithName:@"ControlCanvas" reason:@"Dragging wrote data prematurely or did not stage a change" userInfo:nil];
    [add sendActionsForControlEvents:UIControlEventTouchUpInside];[save sendActionsForControlEvents:UIControlEventTouchUpInside];
    NSDictionary*map=saved?[NSJSONSerialization JSONObjectWithData:saved options:0 error:nil]:nil;
    if(![map[@"unknown"] isEqual:@"preserve"]||[map[@"mControlDataList"] count]!=4||![map[@"mControlDataList"][0][@"keycodes"][0] isEqual:@87]||[map[@"mControlDataList"][0][@"dynamicX"] isEqual:@"0.12 * ${screen_width}"]||save.enabled)@throw [NSException exceptionWithName:@"ControlCanvas" reason:@"Saved map lost data or added control" userInfo:nil];
    vc.saveMap=nil;[vc.view layoutIfNeeded];
}
