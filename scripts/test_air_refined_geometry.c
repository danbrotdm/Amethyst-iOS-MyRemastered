#include <assert.h>
#include <math.h>
#include <stdio.h>
#include "../Natives/PLAirLayoutPolicy.h"

static int near(double a, double b) { return fabs(a - b) < 0.001; }

static void check(double w, double h, double t, double b, double l, double r, PLAirNotchSide side) {
    PLAirRefinedGeometry g = PLAirRefinedLayout(w, h, t, b, l, r, side);
    PLAirHorizontalInsets available = PLAirRefinedInsets(l, r, side);
    if (!g.active) {
        assert(w <= h || w - available.left - available.right - 12 < 650 ||
               h - t - b - 12 < 340);
        return;
    }
    assert(near(g.left, available.left + 6));
    assert(near(g.top, t + 6));
    assert(near(g.top + g.height, h - b - 6));
    assert(near(g.centerX, g.left + g.railWidth + 8));
    assert(near(g.panelX, g.centerX + g.centerWidth + 8));
    assert(near(g.panelX + g.panelWidth, w - available.right - 6));
    assert(g.railWidth >= 44 && g.centerWidth >= 420 && g.panelWidth >= 152);
    /* Two full-width 44pt targets, 24pt padding and 8pt gap. */
    assert((g.panelWidth - 32) / 2 >= 44);
    /* Five rail buttons, with 8pt top/bottom padding and empty space. */
    assert((g.height - 16) / 5 >= 44);
    /* Panel vertical budget at the fixed refined font sizes. */
    double topBlock = 10 + 56 + 6 + 20 + 3 + 17 + 5 + 14 + 4 + 3;
    double bottomBlock = 12 + 44 + 6 + 48 + 6 + 28 + 6 + 44 + 8;
    assert(g.height >= topBlock + bottomBlock);
}

int main(void) {
    /* iPhone 16 Pro at logical points, never physical resolution. */
    assert(PLAirNotchSideFromFixedSpace(0, 852, 852) == PLAirNotchLeft);
    assert(PLAirNotchSideFromFixedSpace(852, 0, 852) == PLAirNotchRight);
    assert(PLAirNotchSideFromFixedSpace(400, 401, 852) == PLAirNotchUnknown);
    assert(PLAirNotchSideFromFixedSpace(0, 852, 0) == PLAirNotchUnknown);
    PLAirRefinedGeometry left = PLAirRefinedLayout(852, 393, 0, 21, 62, 62, PLAirNotchLeft);
    PLAirRefinedGeometry right = PLAirRefinedLayout(852, 393, 0, 21, 62, 62, PLAirNotchRight);
    PLAirRefinedGeometry uncertain = PLAirRefinedLayout(852, 393, 0, 21, 62, 62, PLAirNotchUnknown);
    assert(left.active && right.active && uncertain.active);
    assert(near(left.left, 68) && near(left.panelX + left.panelWidth, 846));
    assert(near(right.left, 6) && near(right.panelX + right.panelWidth, 784));
    assert(near(left.centerWidth, right.centerWidth));
    assert(left.centerWidth > uncertain.centerWidth);
    printf("iPhone 16 Pro: left notch: rail %.0f, center %.1f, panel %.1f pt; right edge %.0f/852\n",
            left.railWidth, left.centerWidth, left.panelWidth, left.panelX + left.panelWidth);
    printf("iPhone 16 Pro: right notch: left edge %.0f, panel edge %.0f/852\n",
            right.left, right.panelX + right.panelWidth);
    PLAirHorizontalInsets sa = PLAirRefinedInsets(62, 0, PLAirNotchRight);
    assert(sa.left == 62 && sa.right == 0); /* inconsistent reading: preserve actual safe edge */
    sa = PLAirRefinedInsets(59, 21, PLAirNotchLeft);
    assert(sa.left == 59 && sa.right == 21); /* distinct physical or transient obstructions */
    sa = PLAirRefinedInsets(0, 0, PLAirNotchLeft);
    assert(sa.left == 0 && sa.right == 0);
    assert(!PLAirRefinedLayout(393, 852, 62, 34, 0, 0, PLAirNotchUnknown).active);
    assert(!PLAirRefinedLayout(568, 320, 0, 0, 0, 0, PLAirNotchUnknown).active);
    assert(!PLAirRefinedLayout(852, 300, 0, 21, 62, 62, PLAirNotchLeft).active);
    assert(PLAirRefinedLayout(667, 375, 0, 0, 0, 0, PLAirNotchUnknown).active);
    int cases=0;
    for (int w=568;w<=1000;w+=4)
        for (int h=300;h<=460;h+=4)
            for (int inset=0;inset<=72;inset+=12)
                for (int orientation=0;orientation<=2;orientation++) {
                    check(w,h,0,21,inset,inset,(PLAirNotchSide)orientation);
                    check(w,h,0,21,inset,0,(PLAirNotchSide)orientation);
                    check(w,h,0,21,0,inset,(PLAirNotchSide)orientation);
                    cases+=3;
                }
    printf("Geometry cases passed: %d\n", cases);
    return 0;
}
