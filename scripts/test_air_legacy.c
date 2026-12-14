#include "../Natives/PLAirRendererPolicy.h"
#include <assert.h>
int main(void) {
    const char *ids[] = {"rd-132211","rd-20090515","c0.30_01c","in-20100130",
        "inf-20100618","a1.2.6","b1.7.3","1.0","1.5.2","1.8.9","1.12.2","1.16.5"};
    for (size_t i=0; i<sizeof ids/sizeof ids[0]; ++i) {
        assert(airClassicGL(ids[i]));
        assert(airLegacyAuto(ids[i],8,0,false,true));
        assert(!airLegacyAuto(ids[i],8,8,false,true));
        assert(!airLegacyAuto(ids[i],8,0,true,true));
        assert(!airLegacyAuto(ids[i],8,0,false,false));
        assert(!airLegacyAuto(ids[i],17,0,false,true));
    }
    const char *other[] = {NULL,"","rd-","rd-foo","1.8.9-forge","1.17","1.21.11","26.4"};
    for (size_t i=0; i<sizeof other/sizeof other[0]; ++i)
        assert(!airLegacyAuto(other[i],8,0,false,true));
}
