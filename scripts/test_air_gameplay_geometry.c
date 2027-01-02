#include <assert.h>
#include <math.h>
#include <stdio.h>
#include "../Natives/Drift/DriftGameplayGeometry.h"
int main(void) {
    DriftInsets mirrored={0,59,21,59};
    DriftGameGeometry a=DriftMakeGameGeometry(874,402,mirrored,DriftCutoutLeft,1,0);
    assert(a.viewport.x==59 && a.viewport.w==807 && a.railSide==DriftCutoutLeft);
    assert(a.viewport.y==5 && a.viewport.h==376);
    DriftGameGeometry b=DriftMakeGameGeometry(874,402,mirrored,DriftCutoutRight,1,0);
    assert(b.viewport.x==8 && b.viewport.w==807 && b.railSide==DriftCutoutRight);
    assert(a.viewport.h==b.viewport.h);
    DriftGameGeometry c=DriftMakeGameGeometry(874,402,mirrored,DriftCutoutUnknown,1,0);
    assert(c.viewport.x==59 && c.viewport.w==756 && c.railSide==DriftCutoutUnknown);
    DriftGameGeometry d=DriftMakeGameGeometry(874,402,(DriftInsets){0,59,21,37},DriftCutoutLeft,1,0);
    assert(d.viewport.x==59 && d.viewport.w==778);
    DriftGameGeometry sq=DriftMakeGameGeometry(667,375,(DriftInsets){0,0,0,0},DriftCutoutUnknown,1,0);
    assert(sq.viewport.w==667 && sq.viewport.h==375 && sq.railSide==DriftCutoutUnknown);
    DriftGameGeometry e=DriftMakeGameGeometry(874,402,mirrored,DriftCutoutLeft,0,0);
    assert(e.viewport.x==0 && e.viewport.w==874 && e.viewport.h==402);
    DriftGameGeometry f=DriftMakeGameGeometry(874,402,mirrored,DriftCutoutRight,1,1);
    assert(f.viewport.x==0 && f.viewport.w==874 && f.railSide==DriftCutoutUnknown);
    DriftGamePoint p=DriftGameLocalPoint(a.viewport,59,5);
    assert(p.x==0 && p.y==0);
    p=DriftGameLocalPoint(a.viewport,874,402);
    assert(p.x==a.viewport.w && p.y==a.viewport.h);
    puts("Gameplay geometry: camera left/right, unknown and unequal insets, square, immersive/external, mapped touch coordinates.");
    return 0;
}
