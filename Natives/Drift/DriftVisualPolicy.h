#ifndef DriftVisualPolicy_h
#define DriftVisualPolicy_h
#include <math.h>
enum { DriftScrollBefore=1, DriftScrollAfter=2 };
static inline int DriftScrollEdges(double offset,double viewport,double extent){
    if(viewport<=0||extent-viewport<=2)return 0;
    return (offset>2?DriftScrollBefore:0)|(offset<extent-viewport-2?DriftScrollAfter:0);
}
static inline double DriftLinearChannel(double value){
    value=fmax(0,fmin(255,value))/255.0;
    return value<=.04045?value/12.92:pow((value+.055)/1.055,2.4);
}
static inline double DriftPixelLuminance(double r,double g,double b,double alpha){
    return .2126*DriftLinearChannel(r*(1-alpha)+13*alpha)+.7152*DriftLinearChannel(g*(1-alpha)+24*alpha)+.0722*DriftLinearChannel(b*(1-alpha)+33*alpha);
}
static inline double DriftScrimAlpha(double r,double g,double b,double minimum){
    minimum=fmax(0,fmin(.94,minimum));
    if(DriftPixelLuminance(r,g,b,minimum)<=.16)return minimum;
    double lo=minimum,hi=.94;
    for(int i=0;i<9;i++){double m=(lo+hi)*.5;if(DriftPixelLuminance(r,g,b,m)>.16)lo=m;else hi=m;}
    return hi;
}
#endif
