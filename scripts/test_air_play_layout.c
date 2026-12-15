#include "../Natives/AirPlayLayout.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    const int screens[][6] = {
        {568,320,0,0,0,0}, {874,402,62,0,62,21}, {852,393,59,0,0,21},
        {852,393,0,0,59,21}, {402,874,0,62,0,34}, {1194,834,0,24,0,20}
    };
    int count = 0;
    for (unsigned i=0; i<sizeof screens/sizeof screens[0]; ++i) {
        const int *s = screens[i];
        for (int pad=0;pad<=24;pad++) for (int fit=0;fit<2;fit++) {
            AirPlayRect r = AirPlayBounds(s[0],s[1],s[2],s[3],s[4],s[5],pad,fit);
            assert(r.x == fit*(s[2]+pad) && r.y == fit*(s[3]+pad));
            assert(r.x+r.width == s[0]-fit*(s[4]+pad));
            assert(r.y+r.height == s[1]-fit*(s[5]+pad));
            AirPlayRect button = AirFitButton((AirPlayRect){-50,900,50,48},r.width,r.height);
            assert(button.x==0 && button.y+button.height==r.height);
            for(int density=2; density<=3; ++density) for(int pct=50;pct<=150;pct+=25) {
                double w=r.width*density,h=r.height*density,res=pct/100.0;
                for(int gui=0;gui<=8;gui++) {
                    int scale=AirGuiScale((int)round(w*res),(int)round(h*res),gui);
                    if (gui==1) assert(scale==1);
                    double step=20.0*scale/res;
                    for(int j=0;j<9;j++) {
                        double x=r.x+(w/2+(j-4)*step)/density;
                        double y=r.y+(h-step/2)/density;
                        assert(AirHotbarSlot((x-r.x)*density,(y-r.y)*density,w,h,scale/res)==j);
                        count++;
                    }
                    assert(AirHotbarSlot(w/2,h,w,h,scale/res)==-1);
                    assert(AirHotbarSlot(w/2,h-step-1,w,h,scale/res)==-1);
                }
            }
        }
    }
    printf("Air hotbar checks passed: %d\n",count);
    return 0;
}
