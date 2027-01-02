#import "DriftControlsLibraryViewController.h"
#import "DriftAppearance.h"
#import "DriftControlExpression.h"
#import <GameController/GameController.h>

@interface DriftControlPreview : UIView
@property(nonatomic,copy) NSDictionary *map;
@property(nonatomic) UIImageView *scenery;
@property(nonatomic) BOOL leftHanded;
@property(nonatomic) NSMutableArray<UIView *> *marks;
@end
@implementation DriftControlPreview
- (instancetype)initWithFrame:(CGRect)frame{
    if((self=[super initWithFrame:frame])){
        self.clipsToBounds=YES;self.layer.cornerRadius=16;
        self.scenery=[[UIImageView alloc]initWithImage:[UIImage imageNamed:@"DriftLandscape.jpg"]];self.scenery.contentMode=UIViewContentModeScaleAspectFill;[self addSubview:self.scenery];self.marks=[NSMutableArray array];
    }return self;
}
- (void)setMap:(NSDictionary *)map{_map=[map copy];[self setNeedsLayout];}
- (void)setLeftHanded:(BOOL)leftHanded{_leftHanded=leftHanded;[self setNeedsLayout];}
- (void)layoutSubviews{
    [super layoutSubviews];self.scenery.frame=self.bounds;
    for(UIView*v in self.marks)[v removeFromSuperview];[self.marks removeAllObjects];
    CGFloat w=self.bounds.size.width,h=self.bounds.size.height;if(w<=0||h<=0)return;
    // Real logical 16 Pro landscape proportions, normalized to this preview.
    CGFloat logicalW=812,logicalH=389,scale=MIN(w/logicalW,h/logicalH),ox=(w-logicalW*scale)/2,oy=(h-logicalH*scale)/2;
    NSMutableArray *nodes=[NSMutableArray array];for(NSString *key in @[@"mControlDataList",@"mDrawerDataList",@"mJoystickDataList"]){
        NSArray *rows=self.map[key];if(![rows isKindOfClass:NSArray.class])continue;
        for(id raw in rows){if(![raw isKindOfClass:NSDictionary.class])continue;NSDictionary*n=[key isEqual:@"mDrawerDataList"]?raw[@"properties"]:raw;if([n isKindOfClass:NSDictionary.class])[nodes addObject:n];}
    }
    CGFloat oldScale=[self.map[@"scaledAt"] doubleValue];if(!isfinite(oldScale)||oldScale<=0)oldScale=100;
    for(NSDictionary*n in nodes){
        CGFloat bw=[n[@"width"] doubleValue]*100/oldScale,bh=[n[@"height"] doubleValue]*100/oldScale;
        if(!isfinite(bw)||!isfinite(bh)||bw<=0||bh<=0)continue;
        DriftControlMetrics metrics={logicalW,logicalH,bw,bh,2,100,1};double x,y;
        if(![n[@"dynamicX"] isKindOfClass:NSString.class]||![n[@"dynamicY"] isKindOfClass:NSString.class]||
           !DriftControlEvaluate([n[@"dynamicX"] UTF8String],metrics,&x)||!DriftControlEvaluate([n[@"dynamicY"] UTF8String],metrics,&y))continue;
        if(self.leftHanded&&[self.map[@"airLayout"] boolValue])x=logicalW-bw-x;
        x=MAX(0,MIN(logicalW-bw,x));y=MAX(0,MIN(logicalH-bh,y));
        UIView *mark=[[UIView alloc]initWithFrame:CGRectMake(ox+x*scale,oy+y*scale,bw*scale,bh*scale)];mark.layer.cornerRadius=MIN(bw,bh)*scale/2;mark.layer.borderWidth=.6;mark.layer.borderColor=[UIColor colorWithWhite:1 alpha:.45].CGColor;
        mark.backgroundColor=[UIColor colorWithWhite:.05 alpha:.25];mark.userInteractionEnabled=NO;[self addSubview:mark];[self.marks addObject:mark];
        NSString *symbol=[n[@"airGlyph"] isKindOfClass:NSString.class]?n[@"airGlyph"]:nil;
        UIImage *image=symbol.length?[UIImage systemImageNamed:symbol]:nil;
        if(image){UIImageView *icon=[[UIImageView alloc]initWithImage:image];CGFloat side=MIN(mark.bounds.size.width,mark.bounds.size.height)*.45;icon.frame=CGRectMake((mark.bounds.size.width-side)/2,(mark.bounds.size.height-side)/2,side,side);icon.contentMode=UIViewContentModeScaleAspectFit;icon.tintColor=UIColor.whiteColor;[mark addSubview:icon];}
        else if([n[@"airStyle"] boolValue]){UIView*thumb=[[UIView alloc]initWithFrame:CGRectInset(mark.bounds,mark.bounds.size.width*.33,mark.bounds.size.height*.33)];thumb.layer.cornerRadius=thumb.bounds.size.width/2;thumb.backgroundColor=[UIColor colorWithWhite:1 alpha:.35];[mark addSubview:thumb];}
        else{UILabel *l=[[UILabel alloc]initWithFrame:mark.bounds];l.font=[UIFont systemFontOfSize:MAX(6,MIN(12,mark.bounds.size.height*.35))];l.textAlignment=NSTextAlignmentCenter;l.textColor=UIColor.whiteColor;l.text=[n[@"name"] isKindOfClass:NSString.class]?n[@"name"]:@"";l.adjustsFontSizeToFitWidth=YES;[mark addSubview:l];}
    }
}
@end
@interface DriftControlsLibraryViewController ()
@property(nonatomic) BOOL dark,leftHanded,autoHide;
@property(nonatomic) CGFloat deadzone,sensitivity;
@property(nonatomic,copy) NSArray<NSDictionary *> *items;
@property(nonatomic,copy) NSString *activeName,*selectedName;
@property(nonatomic) UILabel *heading,*subtitle;
@property(nonatomic) UIButton *back;
@property(nonatomic) UISegmentedControl *tabs;
@property(nonatomic) UIScrollView *scroll;
@property(nonatomic) UIView *content;
@property(nonatomic) DriftControlPreview *preview;
@property(nonatomic) UILabel *previewName,*previewDetail;
@property(nonatomic) NSMutableArray<UIButton *> *rows;
@property(nonatomic) UIButton *apply,*edit,*extra,*fileImport,*fileExport;
@property(nonatomic) UISwitch *leftSwitch,*hideSwitch;
@property(nonatomic) UILabel *leftLabel,*hideLabel;
@property(nonatomic) UIView *preferences;
@property(nonatomic) UILabel *controllerStatus;
@property(nonatomic) UISlider *deadSlider,*sensitivitySlider;
@property(nonatomic) UILabel *deadLabel,*sensitivityLabel;
@property(nonatomic) NSTimer *controllerTimer;
@end
@implementation DriftControlsLibraryViewController
- (instancetype)initWithDark:(BOOL)dark{if((self=[super init])){_dark=dark;_items=@[];_rows=[NSMutableArray array];_sensitivity=100;}return self;}
- (UILabel *)label:(NSString *)text size:(CGFloat)size weight:(UIFontWeight)weight color:(DriftColorRole)color{
    UILabel*l=[UILabel new];l.text=text;l.font=[UIFont systemFontOfSize:size weight:weight];l.textColor=DriftColor(color,self.dark,NO);l.adjustsFontSizeToFitWidth=YES;l.minimumScaleFactor=.75;return l;
}
- (UIButton *)button:(NSString *)title action:(SEL)action primary:(BOOL)primary{
    UIButton*b=[UIButton buttonWithType:UIButtonTypeSystem];[b setTitle:title forState:UIControlStateNormal];b.titleLabel.font=[UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];b.titleLabel.adjustsFontSizeToFitWidth=YES;b.titleLabel.minimumScaleFactor=.75;b.layer.cornerRadius=20;
    if(primary){DriftStylePrimary(b,self.dark,NO);[b setTitleColor:DriftColor(DriftPrimaryInk,self.dark,NO) forState:UIControlStateNormal];[b setTitleColor:DriftColor(DriftPrimaryInk,self.dark,NO) forState:UIControlStateDisabled];}else{b.backgroundColor=DriftColor(DriftRaisedSurface,self.dark,NO);[b setTitleColor:DriftColor(DriftText,self.dark,NO) forState:UIControlStateNormal];b.layer.borderWidth=1;b.layer.borderColor=DriftColor(DriftBorder,self.dark,NO).CGColor;}
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];return b;
}
- (void)viewDidLoad{
    [super viewDidLoad];self.view.backgroundColor=UIColor.clearColor;
    self.back=[self button:@"Back" action:@selector(goBack) primary:NO];DriftApplyActionGlyph(self.back,@"back",18,YES);
    self.heading=[self label:@"Controls" size:24 weight:UIFontWeightBold color:DriftText];self.subtitle=[self label:@"Make Minecraft comfortable to play." size:12 weight:UIFontWeightRegular color:DriftMuted];
    self.tabs=[[UISegmentedControl alloc]initWithItems:@[@"Presets",@"My layouts",@"Controller"]];self.tabs.selectedSegmentIndex=0;[self.tabs addTarget:self action:@selector(tabChanged) forControlEvents:UIControlEventValueChanged];
    for(UIView*v in @[self.back,self.heading,self.subtitle,self.tabs])[self.view addSubview:v];
    self.scroll=[UIScrollView new];self.scroll.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;[self.view addSubview:self.scroll];self.content=[UIView new];[self.scroll addSubview:self.content];
    self.preview=[DriftControlPreview new];self.preview.backgroundColor=DriftColor(DriftBackground,self.dark,NO);self.previewName=[self label:@"" size:19 weight:UIFontWeightBold color:DriftText];self.previewDetail=[self label:@"" size:12 weight:UIFontWeightMedium color:DriftMuted];
    self.apply=[self button:@"Use layout" action:@selector(applySelected) primary:YES];self.edit=[self button:@"Customize a copy" action:@selector(editSelected) primary:NO];
    self.extra=[self button:@"New layout" action:@selector(newLayout) primary:NO];self.fileImport=[self button:@"Import JSON" action:@selector(importLayout) primary:NO];self.fileExport=[self button:@"Manage" action:@selector(manageLayout) primary:NO];
    self.preferences=[UIView new];self.preferences.backgroundColor=DriftColor(DriftSurface,self.dark,NO);self.preferences.layer.cornerRadius=14;
    self.leftLabel=[self label:@"Left-handed layout" size:13 weight:UIFontWeightMedium color:DriftText];self.hideLabel=[self label:@"Auto-hide on controller" size:13 weight:UIFontWeightMedium color:DriftText];
    self.leftSwitch=[UISwitch new];self.hideSwitch=[UISwitch new];[self.leftSwitch addTarget:self action:@selector(switchesChanged) forControlEvents:UIControlEventValueChanged];[self.hideSwitch addTarget:self action:@selector(switchesChanged) forControlEvents:UIControlEventValueChanged];for(UIView*v in @[self.leftLabel,self.hideLabel,self.leftSwitch,self.hideSwitch])[self.preferences addSubview:v];
    self.controllerStatus=[self label:@"No controller connected" size:16 weight:UIFontWeightSemibold color:DriftText];self.controllerStatus.numberOfLines=2;
    self.deadLabel=[self label:@"Stick deadzone" size:13 weight:UIFontWeightMedium color:DriftText];self.sensitivityLabel=[self label:@"Camera sensitivity" size:13 weight:UIFontWeightMedium color:DriftText];self.deadSlider=[UISlider new];self.deadSlider.minimumValue=0;self.deadSlider.maximumValue=35;self.sensitivitySlider=[UISlider new];self.sensitivitySlider.minimumValue=25;self.sensitivitySlider.maximumValue=200;
    for(UISlider*s in @[self.deadSlider,self.sensitivitySlider])[s addTarget:self action:@selector(controllerSlidersChanged) forControlEvents:UIControlEventValueChanged];
    for(UIView*v in @[self.preview,self.previewName,self.previewDetail,self.apply,self.edit,self.extra,self.fileImport,self.fileExport,self.preferences,self.controllerStatus,self.deadLabel,self.sensitivityLabel,self.deadSlider,self.sensitivitySlider])[self.content addSubview:v];[self rebuild];
}
- (void)applyItems:(NSArray<NSDictionary *> *)items active:(NSString *)active leftHanded:(BOOL)left autoHide:(BOOL)hide{
    self.items=items?:@[];self.activeName=active;self.leftHanded=left;self.autoHide=hide;
    if(!self.selectedName.length)self.selectedName=active;
    if(self.isViewLoaded)[self rebuild];
}
- (void)selectPersonalLayout:(NSString *)name{[self loadViewIfNeeded];self.tabs.selectedSegmentIndex=1;self.selectedName=name;[self rebuild];}
- (void)applyControllerDeadzone:(CGFloat)deadzone sensitivity:(CGFloat)sensitivity{self.deadzone=deadzone;self.sensitivity=sensitivity;if(self.isViewLoaded){self.deadSlider.value=deadzone;self.sensitivitySlider.value=sensitivity;}}
- (NSArray<NSDictionary *> *)shownItems{BOOL presets=self.tabs.selectedSegmentIndex==0;return [self.items filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSDictionary *item,NSDictionary *bindings){return [item[@"preset"] boolValue]==presets;}]];}
- (NSDictionary *)selectedItem{for(NSDictionary*i in [self shownItems])if([i[@"name"] isEqual:self.selectedName])return i;return [self shownItems].firstObject;}
- (void)rebuild{
    for(UIButton *b in self.rows)[b removeFromSuperview];[self.rows removeAllObjects];
    BOOL controller=self.tabs.selectedSegmentIndex==2,personal=self.tabs.selectedSegmentIndex==1;
    NSArray *items=[self shownItems];NSDictionary*selected=[self selectedItem];if(!controller)self.selectedName=selected[@"name"];
    self.preview.hidden=controller;self.previewName.hidden=controller;self.previewDetail.hidden=controller;self.preferences.hidden=controller||personal;
    self.extra.hidden=!personal||controller;self.fileImport.hidden=!personal||controller;self.fileExport.hidden=!personal||controller;self.controllerStatus.hidden=!controller;
    for(UIView*v in @[self.deadLabel,self.sensitivityLabel,self.deadSlider,self.sensitivitySlider])v.hidden=!controller;
    if(!controller){
        self.preview.map=selected[@"map"];self.preview.leftHanded=self.leftHanded;self.previewName.text=selected[@"title"]?:@"No saved layouts";self.previewDetail.text=selected?([self.selectedName isEqual:self.activeName]?@"Currently active":selected[@"subtitle"]):@"Import or create a layout.";
        for(NSUInteger i=0;i<items.count;i++){
            NSDictionary *entry=items[i];UIButton*b=[self button:entry[@"title"] action:@selector(selectRow:) primary:NO];b.tag=i;b.contentHorizontalAlignment=UIControlContentHorizontalAlignmentLeft;b.contentEdgeInsets=UIEdgeInsetsMake(0,12,0,12);
            if(@available(iOS 15.0,*)){UIButtonConfiguration*cfg=[UIButtonConfiguration plainButtonConfiguration];cfg.title=entry[@"title"];cfg.subtitle=entry[@"subtitle"];cfg.titleAlignment=UIButtonConfigurationTitleAlignmentLeading;cfg.image=[UIImage systemImageNamed:[entry[@"name"] isEqual:self.activeName]?@"checkmark.circle.fill":@"gamecontroller"];cfg.imagePadding=8;cfg.baseForegroundColor=DriftColor(DriftText,self.dark,NO);cfg.contentInsets=NSDirectionalEdgeInsetsMake(3,10,3,10);b.configuration=cfg;}b.layer.cornerRadius=13;b.accessibilityIdentifier=[@"drift.controls.library." stringByAppendingString:entry[@"name"]];b.accessibilityValue=entry[@"subtitle"];if([entry[@"name"] isEqual:self.selectedName]){b.layer.borderColor=DriftColor(DriftAccent,self.dark,NO).CGColor;b.layer.borderWidth=2;b.accessibilityTraits|=UIAccessibilityTraitSelected;}[self.content addSubview:b];[self.rows addObject:b];
        }
        [self.apply setTitle:selected?[NSString stringWithFormat:@"Use %@",selected[@"title"]]:@"Use layout" forState:UIControlStateNormal];self.apply.enabled=selected!=nil;self.fileExport.enabled=selected!=nil;
        [self.edit setTitle:personal?@"Edit selected":@"Customize a copy" forState:UIControlStateNormal];self.edit.enabled=selected!=nil;
        self.leftSwitch.on=self.leftHanded;self.hideSwitch.on=self.autoHide;
    }else{
        [self.apply setTitle:@"Edit controller mappings" forState:UIControlStateNormal];self.apply.enabled=YES;[self.edit setTitle:@"Test controller input" forState:UIControlStateNormal];self.edit.enabled=YES;
        self.deadSlider.value=self.deadzone;self.sensitivitySlider.value=self.sensitivity;[self updateControllerStatus];
    }
    [self.view setNeedsLayout];
}
- (void)viewDidLayoutSubviews{
    [super viewDidLayoutSubviews];CGFloat w=self.view.bounds.size.width,h=self.view.bounds.size.height;if(w<=0||h<=0)return;
    BOOL wide=w>=450;self.back.frame=CGRectMake(0,0,44,44);self.heading.frame=CGRectMake(52,0,wide?w*.38:w-52,44);
    self.subtitle.frame=CGRectMake(0,44,w,24);
    self.tabs.frame=wide?CGRectMake(w*.5,4,w*.5,34):CGRectMake(0,76,w,36);
    CGFloat y=wide?76:120;BOOL controller=self.tabs.selectedSegmentIndex==2,personal=self.tabs.selectedSegmentIndex==1;
    BOOL fixedFooter=!wide&&!controller;UIView *actionsParent=fixedFooter?self.view:self.content;
    if(self.apply.superview!=actionsParent){[actionsParent addSubview:self.edit];[actionsParent addSubview:self.apply];}
    self.scroll.frame=CGRectMake(0,y,w,MAX(0,h-y-(fixedFooter?56:0)));
    CGFloat end=0;
    if(controller){self.controllerStatus.frame=CGRectMake(8,8,w-16,68);self.deadLabel.frame=CGRectMake(10,85,w-20,25);self.deadSlider.frame=CGRectMake(10,112,w-20,34);self.sensitivityLabel.frame=CGRectMake(10,154,w-20,25);self.sensitivitySlider.frame=CGRectMake(10,181,w-20,34);self.edit.frame=CGRectMake(0,230,w*.45,44);self.apply.frame=CGRectMake(w*.45+8,230,w*.55-8,44);end=286;}
    else if(wide){
        CGFloat pw=w*.57-6,rw=w-pw-12,ph=MIN(pw/2.08,MAX(110,self.scroll.bounds.size.height-101));
        self.preview.frame=CGRectMake(0,0,pw,ph);self.previewName.frame=CGRectMake(2,ph+2,pw,26);self.previewDetail.frame=CGRectMake(2,ph+29,pw,20);
        CGFloat rx=pw+12;for(NSUInteger i=0;i<self.rows.count;i++)self.rows[i].frame=CGRectMake(rx,i*50,rw,44);
        CGFloat rowsEnd=self.rows.count*50;
        self.preferences.frame=CGRectMake(rx,rowsEnd,rw,90);
        self.leftLabel.frame=CGRectMake(10,4,rw-65,36);self.leftSwitch.frame=CGRectMake(rw-58,6,51,31);self.hideLabel.frame=CGRectMake(10,46,rw-65,36);self.hideSwitch.frame=CGRectMake(rw-58,48,51,31);
        CGFloat a=ph+56;self.edit.frame=CGRectMake(0,a,pw*.44,44);self.apply.frame=CGRectMake(pw*.44+8,a,pw*.56-8,44);
        if(personal){self.extra.frame=CGRectMake(rx,rowsEnd,rw,44);self.fileImport.frame=CGRectMake(rx,rowsEnd+50,(rw-8)/2,44);self.fileExport.frame=CGRectMake(rx+(rw+8)/2,rowsEnd+50,(rw-8)/2,44);}
        end=MAX(a+52,rowsEnd+(personal?100:96));
    }else{
        CGFloat ph=w/2.08;self.preview.frame=CGRectMake(0,0,w,ph);self.previewName.frame=CGRectMake(3,ph+3,w,28);self.previewDetail.frame=CGRectMake(3,ph+32,w,21);CGFloat rowY=ph+62;
        NSUInteger cols=personal||w<358?1:2;CGFloat rw=(w-(cols-1)*8)/cols;
        for(NSUInteger i=0;i<self.rows.count;i++){CGFloat width=(cols==2&&i==self.rows.count-1&&self.rows.count%2)?w:rw;self.rows[i].frame=CGRectMake((i%cols)*(rw+8),rowY+(i/cols)*53,width,47);}
        CGFloat after=rowY+ceil((double)self.rows.count/cols)*53;
        self.preferences.frame=CGRectMake(0,after,w,92);self.leftLabel.frame=CGRectMake(12,5,w-75,37);self.leftSwitch.frame=CGRectMake(w-62,7,51,31);self.hideLabel.frame=CGRectMake(12,49,w-75,36);self.hideSwitch.frame=CGRectMake(w-62,51,51,31);
        if(personal){self.extra.frame=CGRectMake(0,after,w,44);self.fileImport.frame=CGRectMake(0,after+50,(w-8)/2,44);self.fileExport.frame=CGRectMake((w+8)/2,after+50,(w-8)/2,44);}
        after+=100;self.edit.frame=CGRectMake(0,MAX(0,h-48),w*.44-4,44);self.apply.frame=CGRectMake(w*.44+4,MAX(0,h-48),w*.56-4,44);end=after+6;
    }
    self.content.frame=CGRectMake(0,0,w,end);self.scroll.contentSize=self.content.bounds.size;
}
- (void)selectRow:(UIButton *)sender{NSArray *items=[self shownItems];if(sender.tag>=0&&sender.tag<items.count){self.selectedName=items[sender.tag][@"name"];[self rebuild];}}
- (void)tabChanged{self.selectedName=nil;[self rebuild];if(self.tabs.selectedSegmentIndex!=2){[self.controllerTimer invalidate];self.controllerTimer=nil;}}
- (void)switchesChanged{self.leftHanded=self.leftSwitch.on;self.autoHide=self.hideSwitch.on;self.preview.leftHanded=self.leftHanded;if(self.didSetLeftHanded)self.didSetLeftHanded(self.leftHanded);if(self.didSetAutoHide)self.didSetAutoHide(self.autoHide);}
- (void)controllerSlidersChanged{self.deadzone=self.deadSlider.value;self.sensitivity=self.sensitivitySlider.value;self.deadLabel.text=[NSString stringWithFormat:@"Stick deadzone · %.0f%%",self.deadzone];self.sensitivityLabel.text=[NSString stringWithFormat:@"Camera sensitivity · %.0f%%",self.sensitivity];if(self.didSetControllerInput)self.didSetControllerInput(self.deadzone,self.sensitivity);}
- (void)updateControllerStatus{GCController*c=GCController.controllers.firstObject;GCExtendedGamepad*g=c.extendedGamepad;if(!g){self.controllerStatus.text=@"No controller connected. Pair a controller to test input.";return;}NSMutableArray*pressed=[NSMutableArray array];if(g.buttonA.pressed)[pressed addObject:@"A"];if(g.buttonB.pressed)[pressed addObject:@"B"];if(g.buttonX.pressed)[pressed addObject:@"X"];if(g.buttonY.pressed)[pressed addObject:@"Y"];if(g.leftTrigger.pressed)[pressed addObject:@"LT"];if(g.rightTrigger.pressed)[pressed addObject:@"RT"];self.controllerStatus.text=[NSString stringWithFormat:@"%@ · %@\nLeft %.2f, %.2f  Right %.2f, %.2f",c.vendorName?:@"Controller",pressed.count?[pressed componentsJoinedByString:@", "]:@"Ready",g.leftThumbstick.xAxis.value,g.leftThumbstick.yAxis.value,g.rightThumbstick.xAxis.value,g.rightThumbstick.yAxis.value];}
- (void)applySelected{if(self.tabs.selectedSegmentIndex==2){if(self.didController)self.didController();return;}NSString *name=self.selectedName;if(!name.length||!self.didApply)return;UIAlertController*a=[UIAlertController alertControllerWithTitle:@"Use layout" message:@"Apply globally or only to the selected instance." preferredStyle:UIAlertControllerStyleActionSheet];__weak typeof(self)w=self;[a addAction:[UIAlertAction actionWithTitle:@"Default layout" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){if(w.didApply)w.didApply(name,NO);}]];[a addAction:[UIAlertAction actionWithTitle:@"Selected instance" style:UIAlertActionStyleDefault handler:^(UIAlertAction*x){if(w.didApply)w.didApply(name,YES);}]];[a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];a.popoverPresentationController.sourceView=self.apply;a.popoverPresentationController.sourceRect=self.apply.bounds;[self presentViewController:a animated:YES completion:nil];}
- (void)editSelected{if(self.tabs.selectedSegmentIndex==2){[self updateControllerStatus];[self.controllerTimer invalidate];__weak typeof(self)weakSelf=self;self.controllerTimer=[NSTimer scheduledTimerWithTimeInterval:.15 repeats:YES block:^(NSTimer*t){[weakSelf updateControllerStatus];}];return;}if(self.selectedName.length&&self.didEdit)self.didEdit(self.selectedName,self.tabs.selectedSegmentIndex==0);}
- (void)newLayout{if(self.didNew)self.didNew();}
- (void)importLayout{if(self.didImport)self.didImport();}
- (void)manageLayout{if(self.selectedName.length&&self.didManage)self.didManage(self.selectedName);}
- (void)exportLayout{if(self.selectedName.length&&self.didExport)self.didExport(self.selectedName);}
- (void)goBack{[self.controllerTimer invalidate];self.controllerTimer=nil;if(self.didReturn)self.didReturn();}
- (void)viewDidDisappear:(BOOL)animated{[super viewDidDisappear:animated];[self.controllerTimer invalidate];self.controllerTimer=nil;}
@end
