#include <assert.h>
#include <math.h>
#include <stdio.h>
#include "../Natives/Drift/DriftLayout.h"

static int eq(double a,double b){return fabs(a-b)<0.01;}
static void inside(DriftRect r,double w,double h){
    assert(r.x>=0 && r.y>=0 && r.w>=0 && r.h>=0);
    assert(r.x+r.w<=w+0.01 && r.y+r.h<=h+0.01);
}
static void checkNav(DriftLayout a,double w,double h){
    inside(a.navigation,w,h);
    inside(a.content,w,h);
    for(int i=0;i<5;i++){
        DriftRect r=DriftNavigationItem(a,i);
        inside(r,a.navigation.w,a.navigation.h);
        assert(r.w>=44 && r.h>=44);
        if(i){
            DriftRect prev=DriftNavigationItem(a,i-1);
            if(a.landscape) assert(r.y>=prev.y+prev.h);
            else assert(r.x>=prev.x+prev.w);
        }
    }
}
int main(void){
    DriftLayout portrait=DriftMakeLayout(402,874,(DriftInsets){62,0,34,0},DriftCutoutUnknown,1);
    checkNav(portrait,402,874);
    assert(!portrait.landscape && eq(portrait.navigation.x,14) && eq(portrait.navigation.y,772) && eq(portrait.navigation.w,374) && eq(portrait.navigation.h,64));
    assert(eq(portrait.content.x,20) && eq(portrait.content.y,74) && eq(portrait.content.w,362) && eq(portrait.content.y+portrait.content.h,762));
    DriftLayout l=DriftMakeLayout(874,402,(DriftInsets){0,62,21,62},DriftCutoutLeft,1);
    checkNav(l,874,402);
    assert(l.landscape && l.twoColumns && eq(l.safe.left,62) && eq(l.safe.right,12));
    assert(eq(l.navigation.x,74) && eq(l.navigation.w,64) && eq(l.content.x,150));
    assert(eq(l.content.x+l.content.w,850));
    DriftLayout r=DriftMakeLayout(874,402,(DriftInsets){0,62,21,62},DriftCutoutRight,1);
    checkNav(r,874,402);
    assert(eq(r.safe.left,12) && eq(r.safe.right,62) && eq(r.content.x+r.content.w,800));
    DriftLayout unknown=DriftMakeLayout(874,402,(DriftInsets){0,62,21,62},DriftCutoutUnknown,0);
    assert(eq(unknown.safe.left,62) && eq(unknown.safe.right,62));
    checkNav(unknown,874,402);
    DriftLayout smallerAsymmetric=DriftMakeLayout(874,402,(DriftInsets){0,62,21,30},DriftCutoutLeft,0);
    assert(eq(smallerAsymmetric.safe.right,30)); // never erase independently reported safe inset
    DriftLayout narrow=DriftMakeLayout(320,568,(DriftInsets){20,0,0,0},DriftCutoutUnknown,0);
    checkNav(narrow,320,568);
    assert(eq(narrow.navigation.x,8) && narrow.shortDevice && !narrow.twoColumns);
    DriftLayout shortLand=DriftMakeLayout(568,320,(DriftInsets){0,0,0,0},DriftCutoutUnknown,0);
    checkNav(shortLand,568,320);
    assert(shortLand.shortDevice && !shortLand.twoColumns);
    assert(eq(shortLand.safe.left,12) && eq(shortLand.safe.right,12));
    assert(eq(shortLand.content.y+shortLand.content.h,310));
    DriftLayout max=DriftMakeLayout(956,440,(DriftInsets){0,62,21,62},DriftCutoutRight,0);
    checkNav(max,956,440);
    DriftLayout pad=DriftMakeLayout(1024,768,(DriftInsets){24,0,20,0},DriftCutoutUnknown,0);
    checkNav(pad,1024,768); assert(pad.twoColumns);
    puts("Drift rebuild layout: eight reference geometries pass");
}
