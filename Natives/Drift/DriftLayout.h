#ifndef DriftLayout_h
#define DriftLayout_h
#include <math.h>

typedef struct { double x,y,w,h; } DriftRect;
typedef struct { double top,left,bottom,right; } DriftInsets;
typedef enum { DriftCutoutUnknown, DriftCutoutLeft, DriftCutoutRight } DriftCutout;
typedef struct {
    DriftRect navigation,content;
    DriftInsets safe;
    int landscape,shortDevice,twoColumns,narrow;
} DriftLayout;

/* V12 final: inspect actual UIWindow orientation before supplying a physical
   camera side. Pass Unknown on a windowed/external/non-phone surface. */
static inline DriftLayout DriftMakeLayout(double width,double height,DriftInsets safe,DriftCutout camera,int home){
    DriftLayout l={0};
    l.landscape=width>height;
    l.shortDevice=l.landscape ? height<375 : height<740;
    l.narrow=!l.landscape && width<360;
    if(l.landscape){
        /* Only discard a positively identified mirrored cutout inset,
           not a distinct inset supplied by UIKit. */
        if(safe.left>=30 && fabs(safe.left-safe.right)<0.5){
            if(camera==DriftCutoutLeft) safe.right=12;
            else if(camera==DriftCutoutRight) safe.left=12;
        }
        safe.top=fmax(safe.top,8);
        safe.left=fmax(safe.left,12);
        safe.right=fmax(safe.right,12);
    }
    l.safe=safe;
    l.twoColumns=(width-safe.left-safe.right)>=680;
    double top=l.shortDevice?7:(l.landscape?10:12);
    if(l.landscape){
        double pad=home?12:8,gap=home?12:14;
        double y=safe.top+top,bottom=height-safe.bottom-(safe.bottom==0?10:0);
        double leftPad=camera==DriftCutoutLeft&&safe.left>=30?0:pad;
        l.navigation=(DriftRect){safe.left+leftPad,y,64,fmax(0,bottom-y)};
        double x=l.navigation.x+l.navigation.w+gap;
        l.content=(DriftRect){x,y,fmax(0,width-safe.right-pad-x),l.navigation.h};
    }else{
        double pad=20,navPad=l.narrow?8:14;
        double y=height-safe.bottom-4-64;
        l.navigation=(DriftRect){safe.left+navPad,y,fmax(0,width-safe.left-safe.right-2*navPad),64};
        l.content=(DriftRect){safe.left+pad,safe.top+top,fmax(0,width-safe.left-safe.right-2*pad),fmax(0,y-10-safe.top-top)};
    }
    return l;
}

/* Local navigation coordinates, matching the V12 rail and dock. */
static inline DriftRect DriftNavigationItem(DriftLayout l,int index){
    if(index<0 || index>=5) return (DriftRect){0};
    if(l.landscape){
        double brand=l.shortDevice?0:34, gap=2;
        double y=7+brand, h=fmax(0,(l.navigation.h-y-7-4*gap)/5);
        return (DriftRect){5,y+index*(h+gap),54,h};
    }
    double pad=l.narrow?4:5,gap=l.narrow?1:2;
    double w=fmax(0,(l.navigation.w-2*pad-4*gap)/5);
    return (DriftRect){pad+index*(w+gap),4,w,l.navigation.h-8};
}
#endif
