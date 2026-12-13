#include <assert.h>
#include "../Natives/PLAirLayoutPolicy.h"

int main(void) {
    assert(PLAirPreferenceAccessoryWidth(0) == 104);
    for (int width = 160; width <= 1400; ++width) {
        double accessory = PLAirPreferenceAccessoryWidth(width);
        assert(accessory > 0 && accessory <= width * 0.37 && accessory <= 240);
        double launch = PLAirHomeLaunchWidth(width);
        assert(launch >= 1 && launch <= 320 && launch <= width - 32);
    }
    assert(PLAirHomeUsesTwoRows(320, 620));
    assert(PLAirHomeUsesTwoRows(500, 620));
    assert(!PLAirHomeUsesTwoRows(620, 620));
    assert(!PLAirHomeUsesTwoRows(852 - 118, 620));
    assert(PLAirHomeUsesTwoRows(734, 850)); /* long localization */
    assert(PLAirCatalogSidebarWidth(852, 300, 0) == 0); /* short landscape */
    assert(PLAirCatalogSidebarWidth(393, 700, 0) == 0); /* portrait */
    assert(PLAirCatalogSidebarWidth(600, 342, 0) == 180);
    assert(PLAirCatalogSidebarWidth(1024, 600, 0) == 280);
    assert(PLAirCatalogSidebarWidth(1024, 600, 1) == 0); /* official versions */
    return 0;
}
