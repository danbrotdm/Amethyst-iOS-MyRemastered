#include "../Natives/PLAirLayoutPolicy.h"
#include <assert.h>

int main(void) {
    assert(!PLAirProfileSplit(731, 390));
    assert(PLAirProfileSplit(732, 390));
    assert(!PLAirProfileSplit(834, 1194));
    assert(PLAirInlineVersionSearch(688, 369, 1));
    assert(!PLAirInlineVersionSearch(559, 320, 1));
    assert(!PLAirInlineVersionSearch(688, 369, 0));
    for (int w = 320; w <= 1366; ++w) {
        for (int h = 240; h <= 1366; h += 2) {
            if (PLAirProfileSplit(w, h)) assert((w - 12) / 2 >= 360 && w > h);
            if (PLAirInlineVersionSearch(w, h, 1)) {
                // Strip, leading gutter, gap and trailing hidden-button spacing.
                assert(w - (w * 0.54 + 12 + 8 + 28) >= 200);
                assert(h - (8 + 44 + 6 + 56 + 4) >= 100);
            }
            PLAirRefinedGeometry g = PLAirRefinedLayout(w,h,0,21,59,59,PLAirNotchLeft);
            if (g.active) {
                assert(g.centerWidth > 0 && g.height >= 5 * 44 + 16);
                assert(g.centerX + g.centerWidth <= w - 59);
                if (g.showPanel) assert(g.panelX + g.panelWidth <= w - 59);
            }
        }
    }
    return 0;
}
