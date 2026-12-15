#ifndef AIR_PLAY_LAYOUT_H
#define AIR_PLAY_LAYOUT_H
#include <math.h>
typedef struct { double x, y, width, height; } AirPlayRect;
static inline double AirLimit(double n, double lo, double hi) {
    return fmax(lo, fmin(n, hi));
}
static inline AirPlayRect AirPlayBounds(double width, double height, double left, double top,
                                       double right, double bottom, double padding, int enabled) {
    AirPlayRect full = {0,0,width,height};
    if (!enabled || width <= 0 || height <= 0) return full;
    double p = AirLimit(padding, 0, 24);
    double x = ceil(fmax(left,0)+p), y = ceil(fmax(top,0)+p);
    double w = floor(width-fmax(right,0)-p)-x, h = floor(height-fmax(bottom,0)-p)-y;
    if (w < 160 || h < 120) return full;
    return (AirPlayRect){x,y,w,h};
}
static inline AirPlayRect AirFitButton(AirPlayRect r, double width, double height) {
    if (width <= 0 || height <= 0 || r.width <= 0 || r.height <= 0) return r;
    double factor = fmin(1, fmin(width/r.width, height/r.height));
    r.width *= factor;
    r.height *= factor;
    r.x = AirLimit(r.x, 0, width-r.width);
    r.y = AirLimit(r.y, 0, height-r.height);
    return r;
}
static inline int AirHotbarSlot(double x, double y, double width, double height, double scale) {
    if (!(scale > 0 && width > 0 && height > 0 && x >= 0 && x < width && y >= 0 && y < height)) return -1;
    double slot = (x-width/2)/(20*scale)+4.5;
    if (y < height-20*scale || !(slot >= 0 && slot < 9)) return -1;
    return (int)slot;
}
static inline int AirGuiScale(int width, int height, int requested) {
    int max = width/320 < height/240 ? width/320 : height/240;
    if (max < 1) max = 1;
    return requested > 0 && requested < max ? requested : max;
}
#endif
