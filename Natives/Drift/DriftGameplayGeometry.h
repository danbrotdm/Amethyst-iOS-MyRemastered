#ifndef DriftGameplayGeometry_h
#define DriftGameplayGeometry_h
#include "DriftLayout.h"

typedef struct { double x,y; } DriftGamePoint;
typedef struct { DriftRect viewport; DriftCutout railSide; } DriftGameGeometry;

/* Use actual window insets. Only remove a positively identified mirrored
 * notch inset; otherwise retain UIKit's distinct margins. Square screens,
 * external displays and immersive mode have no artificial border. */
static inline DriftGameGeometry DriftMakeGameGeometry(double width,double height,DriftInsets safe,DriftCutout camera,int adaptive,int external){
    DriftGameGeometry result={{0,0,fmax(0,width),fmax(0,height)},DriftCutoutUnknown};
    if(!adaptive||external||width<=height||width<240||height<160)return result;
    if(!isfinite(width)||!isfinite(height)||!isfinite(safe.left)||!isfinite(safe.right)||!isfinite(safe.top)||!isfinite(safe.bottom))return result;
    if(fmax(safe.left,safe.right)<30)return result;
    double left=fmax(safe.left,8),right=fmax(safe.right,8);
    if(safe.left>=30&&fabs(safe.left-safe.right)<0.5){
        if(camera==DriftCutoutLeft)right=8;
        else if(camera==DriftCutoutRight)left=8;
    }
    double top=fmax(safe.top,5),bottom=fmax(safe.bottom,8);
    if(width-left-right<200||height-top-bottom<120)return result;
    result.viewport=(DriftRect){left,top,width-left-right,height-top-bottom};
    if(camera==DriftCutoutLeft&&left>=44)result.railSide=camera;
    if(camera==DriftCutoutRight&&right>=44)result.railSide=camera;
    return result;
}
static inline DriftGamePoint DriftGameLocalPoint(DriftRect viewport,double x,double y){
    return (DriftGamePoint){fmax(0,fmin(viewport.w,x-viewport.x)),fmax(0,fmin(viewport.h,y-viewport.y))};
}
#endif
