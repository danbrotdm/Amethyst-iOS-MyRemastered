#include <assert.h>
#include <math.h>
#include <stdio.h>
#include "../Natives/Drift/DriftLayout.h"
#include "../Natives/Drift/DriftVisualPolicy.h"
int main(void){
    DriftLayout left=DriftMakeLayout(874,402,(DriftInsets){0,62,21,62},DriftCutoutLeft,1);
    DriftLayout right=DriftMakeLayout(874,402,(DriftInsets){0,62,21,62},DriftCutoutRight,1);
    assert(left.navigation.x==62 && right.navigation.x==24);
    assert(left.content.x+left.content.w==850 && right.content.x+right.content.w==800);
    assert(DriftScrollEdges(0,200,200)==0);
    assert(DriftScrollEdges(0,200,500)==DriftScrollAfter);
    assert(DriftScrollEdges(100,200,500)==(DriftScrollBefore|DriftScrollAfter));
    assert(DriftScrollEdges(300,200,500)==DriftScrollBefore);
    assert(DriftScrollEdges(-12,200,500)==DriftScrollAfter);
    assert(DriftScrollEdges(330,200,500)==DriftScrollBefore);
    double white=DriftScrimAlpha(255,255,255,.23),black=DriftScrimAlpha(0,0,0,.23);
    assert(white>.55 && white<.75 && black==.23);
    assert(DriftPixelLuminance(255,255,255,white)<=.161);
    assert(DriftPixelLuminance(240,10,20,DriftScrimAlpha(240,10,20,.23))<=.161);
    puts("Drift polish: camera safe area, directional scroll edges and contrast pass");
}
