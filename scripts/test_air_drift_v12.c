#include <assert.h>
#include <math.h>
#include <stdio.h>
#include "../Natives/PLAirLayoutPolicy.h"
int main(void) {
    PLAirHorizontalInsets left = PLAirRefinedInsets(62,62,PLAirNotchLeft);
    PLAirHorizontalInsets right = PLAirRefinedInsets(62,62,PLAirNotchRight);
    PLAirHorizontalInsets unknown = PLAirRefinedInsets(62,62,PLAirNotchUnknown);
    assert(left.left==62 && left.right==12 && right.left==12 && right.right==62);
    assert(unknown.left==62 && unknown.right==62);
    assert(PLAirRefinedInsets(59,21,PLAirNotchLeft).right==21);
    assert(PLAirCatalogSidebarWidth(874,402,0)==0);
    assert(PLAirCatalogSidebarWidth(1024,600,0)==0);
    for(int w=568;w<=1000;w+=4)for(int h=320;h<=450;h+=2){
        PLAirRefinedGeometry g=PLAirRefinedLayoutForTab(w,h,0,21,62,62,PLAirNotchLeft,0);
        if(g.active){
            assert(g.railWidth>=64);
            assert(g.centerWidth>=320);
            assert(g.height/5>=44);
            assert(!g.showPanel && g.panelWidth==0);
            assert(g.centerX+g.centerWidth<=w-12);
        }
    }
    puts("Drift V12 geometry checked");
}
