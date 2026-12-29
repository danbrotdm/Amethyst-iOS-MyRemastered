#import "DriftTouchCanvasViewController.h"
#import "DriftAppearance.h"
#import "DriftControlExpression.h"
@interface DriftTouchCanvasViewController ()
@property(nonatomic) BOOL dark,dirty;
@property(nonatomic) CGFloat preferredScale,logicalWidth,logicalHeight,renderScale;
@property(nonatomic,strong) NSMutableDictionary*map;
@property(nonatomic,strong) NSData*original;
@property(nonatomic,strong) NSMutableArray<NSData*>*history;
@property(nonatomic,strong) UIView*canvas;
@property(nonatomic,strong) UILabel*heading,*status,*listTitle;
@property(nonatomic,strong) UIView*inspector;
@property(nonatomic,strong) UIScrollView*listScroll;
@property(nonatomic,strong) UIStackView*listStack;
@property(nonatomic,strong) NSMutableArray<UIButton*>*listRows;
@property(nonatomic,strong) UIButton*back,*add,*remove,*undo,*save;
@property(nonatomic,strong) NSMutableArray<UIButton*>*controls;
@property(nonatomic,strong) NSMutableArray<NSMutableDictionary*>*nodes;
@property(nonatomic,strong) NSMutableArray<NSString*>*groups;
@property(nonatomic,strong) NSMutableArray<NSNumber*>*indices;
@property(nonatomic) NSInteger selected;
@property(nonatomic) CGPoint dragOrigin;
@end
@implementation DriftTouchCanvasViewController
- (instancetype)initWithMap:(NSData*)data preferredScale:(CGFloat)scale dark:(BOOL)dark{
    if((self=[super initWithNibName:nil bundle:nil])){
        _map=[NSJSONSerialization JSONObjectWithData:data options:NSJSONReadingMutableContainers error:nil];_original=data;_history=[NSMutableArray array];_preferredScale=isfinite(scale)&&scale>0?scale:100;_dark=dark;_selected=-1;
    }return self;
}
- (UIButton*)button:(NSString*)title action:(SEL)action{
    UIButton*b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];[b setTitleColor:DriftColor(DriftAccent,self.dark,NO) forState:UIControlStateNormal];b.accessibilityIdentifier=[@"drift.controls.action." stringByAppendingString:title];b.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.7;b.layer.cornerRadius=16;b.backgroundColor=DriftColor(DriftSurface,self.dark,NO);[b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];[self.view addSubview:b];return b;
}
- (void)viewDidLoad{
    [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;
    self.heading=[UILabel new];self.heading.text=@"Control editor";self.heading.font=[UIFont systemFontOfSize:24 weight:UIFontWeightBold];self.heading.textColor=DriftColor(DriftText,self.dark,NO);[self.view addSubview:self.heading];
    self.status=[UILabel new];self.status.font=[UIFont systemFontOfSize:12 weight:UIFontWeightMedium];self.status.textColor=DriftColor(DriftMuted,self.dark,NO);self.status.numberOfLines=2;[self.view addSubview:self.status];
    self.canvas=[UIView new];self.canvas.clipsToBounds=YES;self.canvas.backgroundColor=DriftColor(DriftBackground,self.dark,NO);self.canvas.layer.cornerRadius=18;self.canvas.layer.borderWidth=1;self.canvas.layer.borderColor=DriftColor(DriftBorder,self.dark,NO).CGColor;[self.view addSubview:self.canvas];
    self.inspector=[UIView new];self.inspector.layer.cornerRadius=18;self.inspector.backgroundColor=DriftColor(DriftSurface,self.dark,NO);[self.view addSubview:self.inspector];
    self.listTitle=[UILabel new];self.listTitle.font=[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];self.listTitle.textColor=DriftColor(DriftText,self.dark,NO);[self.inspector addSubview:self.listTitle];
    self.listScroll=[UIScrollView new];self.listScroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;[self.inspector addSubview:self.listScroll];
    self.listStack=[UIStackView new];self.listStack.axis=UILayoutConstraintAxisVertical;self.listStack.spacing=6;self.listStack.translatesAutoresizingMaskIntoConstraints=NO;[self.listScroll addSubview:self.listStack];
    [NSLayoutConstraint activateConstraints:@[[self.listStack.topAnchor constraintEqualToAnchor:self.listScroll.contentLayoutGuide.topAnchor],[self.listStack.bottomAnchor constraintEqualToAnchor:self.listScroll.contentLayoutGuide.bottomAnchor],[self.listStack.leadingAnchor constraintEqualToAnchor:self.listScroll.contentLayoutGuide.leadingAnchor],[self.listStack.trailingAnchor constraintEqualToAnchor:self.listScroll.contentLayoutGuide.trailingAnchor],[self.listStack.widthAnchor constraintEqualToAnchor:self.listScroll.frameLayoutGuide.widthAnchor]]];
    self.back=[self button:@"‹ Back" action:@selector(goBack)];self.add=[self button:@"+ Jump" action:@selector(addButton)];self.remove=[self button:@"Delete" action:@selector(deleteSelected)];self.undo=[self button:@"Undo" action:@selector(undoChange)];self.save=[self button:@"Save" action:@selector(saveChanges)];[self rebuild];
}
- (void)viewDidLayoutSubviews{
    [super viewDidLayoutSubviews];CGFloat w=self.view.bounds.size.width,h=self.view.bounds.size.height;if(w<=0||h<=0)return;
    self.back.frame=CGRectMake(0,0,66,44);self.heading.frame=CGRectMake(76,0,MAX(0,w-76),44);self.status.frame=CGRectMake(0,48,w,34);
    NSArray*buttons=@[self.add,self.remove,self.undo,self.save];CGFloat bw=MAX(0,(w-24)/4);for(NSUInteger i=0;i<buttons.count;i++){UIButton*b=buttons[i];b.frame=CGRectMake(i*(bw+8),MAX(84,h-48),bw,44);}
    CGSize screen=self.view.window.windowScene.screen.bounds.size;if(screen.width<=0||screen.height<=0)screen=UIScreen.mainScreen.bounds.size;
    CGSize area=self.gameAreaSize;self.logicalWidth=area.width>0?area.width:MAX(screen.width,screen.height);self.logicalHeight=area.height>0?area.height:MIN(screen.width,screen.height);
    if(self.logicalWidth<=0||self.logicalHeight<=0)return;
    CGFloat available=MAX(0,h-144),ratio=self.logicalWidth/self.logicalHeight;BOOL wide=w>=500;CGRect panel=CGRectZero;
    CGFloat cw=0,ch=0;
    if(wide&&available>=100){
        CGFloat side=MAX(148,MIN(200,w*.28)),slot=MAX(0,w-side-10);cw=MIN(slot,available*ratio);ch=cw/ratio;
        self.canvas.frame=CGRectMake((slot-cw)/2,85+MAX(0,available-ch)/2,cw,ch);panel=CGRectMake(slot+10,85,side,available);
    }else if(available>=180){
        cw=MIN(w,MAX(0,available-118)*ratio);ch=cw/ratio;self.canvas.frame=CGRectMake((w-cw)/2,85,cw,ch);panel=CGRectMake(0,85+ch+10,w,MAX(0,available-ch-10));
    }else{cw=MIN(w,available*ratio);ch=cw/ratio;self.canvas.frame=CGRectMake((w-cw)/2,85+MAX(0,available-ch)/2,cw,ch);}
    self.renderScale=cw/self.logicalWidth;self.inspector.hidden=CGRectGetHeight(panel)<70;self.inspector.frame=panel;self.listTitle.frame=CGRectMake(12,7,MAX(0,panel.size.width-24),28);self.listScroll.frame=CGRectMake(8,39,MAX(0,panel.size.width-16),MAX(0,panel.size.height-47));
    [self layoutControls];
}
- (BOOL)hasUnsavedChanges{return self.dirty;}
- (NSData*)snapshot{return [NSJSONSerialization dataWithJSONObject:self.map options:NSJSONWritingPrettyPrinted error:nil];}
- (void)remember{NSData*d=[self snapshot];if(d){if(self.history.count>=30)[self.history removeObjectAtIndex:0];[self.history addObject:d];}}
- (void)rebuild{
    for(UIButton*b in self.controls)[b removeFromSuperview];
    for(UIView*v in self.listStack.arrangedSubviews.copy){[self.listStack removeArrangedSubview:v];[v removeFromSuperview];}self.listRows=[NSMutableArray array];
    self.controls=[NSMutableArray array];self.nodes=[NSMutableArray array];self.groups=[NSMutableArray array];self.indices=[NSMutableArray array];
    for(NSString*key in @[@"mControlDataList",@"mDrawerDataList",@"mJoystickDataList"]){
        NSArray*rows=self.map[key];if(![rows isKindOfClass:NSArray.class])continue;
        for(NSUInteger i=0;i<MIN(rows.count,512);i++){
            id row=rows[i];if(![row isKindOfClass:NSMutableDictionary.class])continue;NSMutableDictionary*n=row;
            if(![key isEqual:@"mControlDataList"]&&[row[@"properties"] isKindOfClass:NSMutableDictionary.class])n=row[@"properties"];
            if(![n[@"width"] isKindOfClass:NSNumber.class]||![n[@"height"] isKindOfClass:NSNumber.class])continue;
            UIButton*b=[UIButton buttonWithType:UIButtonTypeCustom];NSString*name=[n[@"name"] isKindOfClass:NSString.class]?n[@"name"]:@"";
            if(!name.length)name=[key isEqual:@"mDrawerDataList"]?@"Drawer":[key isEqual:@"mJoystickDataList"]?@"Stick":@"Control";
            [b setTitle:name forState:UIControlStateNormal];[b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];b.titleLabel.numberOfLines=2;b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.6;
            b.tag=self.controls.count;b.accessibilityLabel=name;b.accessibilityIdentifier=[NSString stringWithFormat:@"drift.controls.%@.%lu",key,(unsigned long)i];b.layer.cornerRadius=8;b.layer.borderWidth=1;b.backgroundColor=[UIColor colorWithWhite:.25 alpha:.8];[b addTarget:self action:@selector(selectControl:) forControlEvents:UIControlEventTouchUpInside];
            UIPanGestureRecognizer*pan=[[UIPanGestureRecognizer alloc]initWithTarget:self action:@selector(drag:)];[b addGestureRecognizer:pan];[self.canvas addSubview:b];[self.controls addObject:b];[self.nodes addObject:n];[self.groups addObject:key];[self.indices addObject:@(i)];
            UIButton*buttonRow=[UIButton buttonWithType:UIButtonTypeSystem];buttonRow.tag=b.tag;buttonRow.accessibilityIdentifier=[NSString stringWithFormat:@"drift.controls.list.%ld",(long)buttonRow.tag];[buttonRow setTitle:name forState:UIControlStateNormal];[buttonRow setTitleColor:DriftColor(DriftText,self.dark,NO) forState:UIControlStateNormal];buttonRow.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightMedium];buttonRow.titleLabel.adjustsFontSizeToFitWidth=YES;buttonRow.titleLabel.minimumScaleFactor=.7;buttonRow.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;buttonRow.contentEdgeInsets=UIEdgeInsetsMake(8,10,8,10);buttonRow.layer.cornerRadius=12;[buttonRow.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;[buttonRow addTarget:self action:@selector(selectListRow:) forControlEvents:UIControlEventTouchUpInside];[self.listStack addArrangedSubview:buttonRow];[self.listRows addObject:buttonRow];
        }
    }self.listTitle.text=[NSString stringWithFormat:@"Controls · %lu",(unsigned long)self.controls.count];[self updateStatus];[self.view setNeedsLayout];[self layoutControls];
}
- (void)layoutControls{
    if(self.renderScale<=0)return;CGFloat px=self.view.window.windowScene.screen.scale?:UIScreen.mainScreen.scale,oldScale=[self.map[@"scaledAt"] doubleValue];if(!isfinite(oldScale)||oldScale<=0)oldScale=self.preferredScale;
    NSUInteger invalid=0;
    for(NSUInteger i=0;i<self.controls.count;i++){
        UIButton*b=self.controls[i];NSDictionary*n=self.nodes[i];CGFloat width=[n[@"width"] doubleValue]*self.preferredScale/oldScale,height=[n[@"height"] doubleValue]*self.preferredScale/oldScale;
        width=isfinite(width)?MAX(8,MIN(self.logicalWidth,width)):40;height=isfinite(height)?MAX(8,MIN(self.logicalHeight,height)):40;
        DriftControlMetrics metrics={self.logicalWidth*px,self.logicalHeight*px,width*px,height*px,2*px,self.preferredScale,px};double x=0,y=0;
        NSString*ex=[n[@"dynamicX"] isKindOfClass:NSString.class]?n[@"dynamicX"]:nil,*ey=[n[@"dynamicY"] isKindOfClass:NSString.class]?n[@"dynamicY"]:nil;
        BOOL pos=DriftControlEvaluate(ex.UTF8String,metrics,&x)&&DriftControlEvaluate(ey.UTF8String,metrics,&y);if(!pos){invalid++;x=0;y=0;}
        x=MAX(0,MIN(self.logicalWidth-width,x/px));y=MAX(0,MIN(self.logicalHeight-height,y/px));b.frame=CGRectMake(x*self.renderScale,y*self.renderScale,width*self.renderScale,height*self.renderScale);
        b.titleLabel.font=[UIFont systemFontOfSize:MAX(7,MIN(13,12*self.renderScale)) weight:UIFontWeightSemibold];b.layer.borderColor=(i==self.selected?DriftColor(DriftAccent,self.dark,NO):pos?UIColor.whiteColor:DriftColor(DriftDanger,self.dark,NO)).CGColor;b.layer.borderWidth=i==self.selected?2:1;
    }
    if(invalid)self.status.text=[NSString stringWithFormat:@"%lu positions could not be previewed. Drag to repair. Files stay unchanged until Save.",(unsigned long)invalid];
}
- (void)updateStatus{
    self.dirty=![[self snapshot] isEqual:self.original]&&self.history.count>0;self.status.text=self.selected>=0?@"Drag selected control. Changes apply only when saved.":@"Select or drag a control. Each button keeps its configured keys.";self.remove.enabled=self.selected>=0;self.undo.enabled=self.history.count>0;self.save.enabled=self.dirty;
    for(UIButton*b in @[self.remove,self.undo,self.save])b.alpha=b.enabled?1:.45;
    for(UIButton*row in self.listRows){BOOL selected=row.tag==self.selected;row.backgroundColor=DriftColor(selected?DriftAccent:DriftRaisedSurface,self.dark,NO);[row setTitleColor:DriftColor(selected?DriftPrimaryInk:DriftText,self.dark,NO) forState:UIControlStateNormal];row.accessibilityTraits=UIAccessibilityTraitButton|(selected?UIAccessibilityTraitSelected:0);}
}
- (void)selectListRow:(UIButton*)row{if(row.tag>=0&&(NSUInteger)row.tag<self.controls.count)[self selectControl:self.controls[row.tag]];}
- (void)selectControl:(UIButton*)button{self.selected=button.tag;[self.canvas bringSubviewToFront:button];[self updateStatus];[self layoutControls];}
- (void)drag:(UIPanGestureRecognizer*)pan{
    UIButton*b=(UIButton*)pan.view;if(b.tag<0||b.tag>=self.nodes.count||self.renderScale<=0)return;
    if(pan.state==UIGestureRecognizerStateBegan){[self selectControl:b];self.dragOrigin=b.frame.origin;}
    CGPoint t=[pan translationInView:self.canvas];CGRect f=b.frame;f.origin=CGPointMake(MAX(0,MIN(self.canvas.bounds.size.width-f.size.width,self.dragOrigin.x+t.x)),MAX(0,MIN(self.canvas.bounds.size.height-f.size.height,self.dragOrigin.y+t.y)));b.frame=f;
    if(pan.state==UIGestureRecognizerStateEnded){
        [self remember];NSMutableDictionary*n=self.nodes[b.tag];CGFloat x=f.origin.x/self.renderScale,y=f.origin.y/self.renderScale,w=f.size.width/self.renderScale,h=f.size.height/self.renderScale;
        n[@"dynamicX"]=x+w/2>self.logicalWidth/2?[NSString stringWithFormat:@"%.8f * ${screen_width} - ${width}",(x+w)/self.logicalWidth]:[NSString stringWithFormat:@"%.8f * ${screen_width}",x/self.logicalWidth];
        n[@"dynamicY"]=y+h/2>self.logicalHeight/2?[NSString stringWithFormat:@"%.8f * ${screen_height} - ${height}",(y+h)/self.logicalHeight]:[NSString stringWithFormat:@"%.8f * ${screen_height}",y/self.logicalHeight];
        [self updateStatus];[self layoutControls];
    }else if(pan.state==UIGestureRecognizerStateCancelled||pan.state==UIGestureRecognizerStateFailed)[self layoutControls];
}
- (void)addButton{
    NSMutableArray*rows=self.map[@"mControlDataList"];if(![rows isKindOfClass:NSMutableArray.class]||rows.count>=512)return;[self remember];
    [rows addObject:[@{@"name":@"Jump",@"keycodes":@[@32,@0,@0,@0],@"width":@54,@"height":@46,@"dynamicX":@"0.7 * ${screen_width}",@"dynamicY":@"0.65 * ${screen_height}",@"opacity":@1,@"cornerRadius":@25,@"bgColor":@1291845632,@"displayInGame":@YES,@"displayInMenu":@YES} mutableCopy]];self.selected=-1;[self rebuild];
}
- (void)deleteSelected{
    if(self.selected<0||self.selected>=self.groups.count)return;NSString*group=self.groups[self.selected];NSUInteger index=[self.indices[self.selected] unsignedIntegerValue];NSString*title=[group isEqual:@"mDrawerDataList"]?@"Delete this drawer and all its buttons?":@"Delete selected control?";
    UIAlertController*a=[UIAlertController alertControllerWithTitle:title message:@"Nothing is written until you choose Save." preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self)w=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Delete" style:UIAlertActionStyleDestructive handler:^(UIAlertAction*x){NSMutableArray*rows=w.map[group];if(index<rows.count){[w remember];[rows removeObjectAtIndex:index];w.selected=-1;[w rebuild];}}]];[self presentViewController:a animated:YES completion:nil];
}
- (void)undoChange{NSData*d=self.history.lastObject;if(!d)return;[self.history removeLastObject];self.map=[NSJSONSerialization JSONObjectWithData:d options:NSJSONReadingMutableContainers error:nil];self.selected=-1;[self rebuild];}
- (void)saveChanges{
    if(!self.dirty)return;NSData*d=[self snapshot];NSString*error=d&&self.saveMap?self.saveMap(d):@"Unable to write layout.";
    if(error){UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Save failed" message:error preferredStyle:UIAlertControllerStyleAlert];[a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];return;}
    self.original=d;[self.history removeAllObjects];[self updateStatus];self.status.text=@"Layout saved. Changes load the next time the game starts.";
}
- (void)goBack{
    if(!self.dirty){if(self.didReturn)self.didReturn();return;}
    UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Discard unsaved changes?" message:@"Your saved control layout will remain unchanged." preferredStyle:UIAlertControllerStyleAlert];__weak typeof(self)w=self;[a addAction:[UIAlertAction actionWithTitle:@"Keep editing" style:UIAlertActionStyleCancel handler:nil]];[a addAction:[UIAlertAction actionWithTitle:@"Discard" style:UIAlertActionStyleDestructive handler:^(UIAlertAction*x){if(w.didReturn)w.didReturn();}]];[self presentViewController:a animated:YES completion:nil];
}
@end
