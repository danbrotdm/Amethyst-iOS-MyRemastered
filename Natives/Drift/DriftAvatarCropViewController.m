#import "DriftAvatarCropViewController.h"
#import "DriftAppearance.h"
#import <math.h>
@interface DriftAvatarCropViewController ()<UIScrollViewDelegate>
@property(nonatomic,strong) UIImage *image;
@property(nonatomic,strong) UIImageView *imageView;
@property(nonatomic,strong) UIScrollView *crop;
@property(nonatomic,strong) UILabel *titleLabel,*subtitle;
@property(nonatomic,strong) UIButton *use,*cancel;
@property(nonatomic) BOOL dark;
@property(nonatomic) CGFloat lastSide;
@end
@implementation DriftAvatarCropViewController
- (instancetype)initWithImage:(UIImage*)image dark:(BOOL)dark{if((self=[super initWithNibName:nil bundle:nil])){_image=image;_dark=dark;}return self;}
- (void)viewDidLoad{
    [super viewDidLoad];self.view.backgroundColor=DriftColor(DriftBackground,self.dark,NO);
    self.titleLabel=[UILabel new];self.titleLabel.text=@"Adjust avatar";self.titleLabel.font=[UIFont systemFontOfSize:25 weight:UIFontWeightBold];self.titleLabel.textColor=DriftColor(DriftText,self.dark,NO);
    self.subtitle=[UILabel new];self.subtitle.text=@"Pinch to zoom and drag to position your photo.";self.subtitle.font=[UIFont systemFontOfSize:13];self.subtitle.numberOfLines=2;self.subtitle.textColor=DriftColor(DriftMuted,self.dark,NO);
    self.crop=[UIScrollView new];self.crop.delegate=self;self.crop.clipsToBounds=YES;self.crop.layer.cornerRadius=20;self.crop.backgroundColor=UIColor.blackColor;self.crop.showsVerticalScrollIndicator=NO;self.crop.showsHorizontalScrollIndicator=NO;self.crop.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    self.imageView=[[UIImageView alloc]initWithImage:self.image];self.imageView.frame=(CGRect){CGPointZero,self.image.size};[self.crop addSubview:self.imageView];self.crop.contentSize=self.image.size;
    self.use=[UIButton buttonWithType:UIButtonTypeSystem];self.use.accessibilityIdentifier=@"drift.avatar.use";[self.use setTitle:@"Use crop" forState:UIControlStateNormal];[self.use setTitleColor:DriftColor(DriftPrimaryInk,self.dark,NO) forState:UIControlStateNormal];self.use.backgroundColor=DriftColor(DriftAccent,self.dark,NO);self.use.layer.cornerRadius=16;[self.use addTarget:self action:@selector(saveCrop) forControlEvents:UIControlEventTouchUpInside];
    self.cancel=[UIButton buttonWithType:UIButtonTypeSystem];self.cancel.accessibilityIdentifier=@"drift.avatar.cancel";[self.cancel setTitle:@"Cancel" forState:UIControlStateNormal];[self.cancel setTitleColor:DriftColor(DriftAccent,self.dark,NO) forState:UIControlStateNormal];[self.cancel addTarget:self action:@selector(cancelCrop) forControlEvents:UIControlEventTouchUpInside];
    for(UIView*v in @[self.titleLabel,self.subtitle,self.crop,self.use,self.cancel])[self.view addSubview:v];
}
- (void)viewDidLayoutSubviews{
    [super viewDidLayoutSubviews];CGRect b=UIEdgeInsetsInsetRect(self.view.bounds,self.view.safeAreaInsets);CGFloat x=b.origin.x+20,y=b.origin.y+14,w=MAX(0,b.size.width-40),h=b.size.height,side=MAX(1,MIN(w,h-190));self.titleLabel.frame=CGRectMake(x,y,w,30);self.subtitle.frame=CGRectMake(x,y+34,w,32);self.crop.frame=CGRectMake(x+(w-side)/2,y+72,side,side);self.use.frame=CGRectMake(x,CGRectGetMaxY(self.crop.frame)+10,w,44);self.cancel.frame=CGRectMake(x,CGRectGetMaxY(self.use.frame)+4,w,44);
    if(fabs(self.lastSide-side)>.5&&self.image.size.width>0&&self.image.size.height>0){self.lastSide=side;CGFloat min=MAX(side/self.image.size.width,side/self.image.size.height);self.crop.minimumZoomScale=min;self.crop.maximumZoomScale=min*5;self.crop.zoomScale=min;self.crop.contentOffset=CGPointMake(MAX(0,(self.crop.contentSize.width-side)/2),MAX(0,(self.crop.contentSize.height-side)/2));}
}
- (UIView*)viewForZoomingInScrollView:(UIScrollView*)scrollView{return self.imageView;}
- (void)saveCrop{CGFloat zoom=self.crop.zoomScale,side=self.crop.bounds.size.width;if(side<=0||zoom<=0)return;CGFloat factor=256.0/side;CGPoint offset=self.crop.contentOffset;UIGraphicsImageRendererFormat*f=[UIGraphicsImageRendererFormat defaultFormat];f.scale=1;f.opaque=YES;UIGraphicsImageRenderer*r=[[UIGraphicsImageRenderer alloc]initWithSize:CGSizeMake(256,256) format:f];UIImage*result=[r imageWithActions:^(UIGraphicsImageRendererContext*c){[[UIColor blackColor]setFill];[c fillRect:CGRectMake(0,0,256,256)];[self.image drawInRect:CGRectMake(-offset.x*factor,-offset.y*factor,self.image.size.width*zoom*factor,self.image.size.height*zoom*factor)];}];if(self.didChoose)self.didChoose(result);}
- (void)cancelCrop{if(self.didCancel)self.didCancel();}
@end
