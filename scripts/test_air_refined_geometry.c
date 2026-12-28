#include <assert.h>
#include <math.h>
#include <stdio.h>
#include "../Natives/PLAirLayoutPolicy.h"

static int near(double a, double b) { return fabs(a - b) < 0.001; }

static void check(double w, double h, double t, double b, double l, double r, PLAirNotchSide side) {
    PLAirHorizontalInsets available = PLAirRefinedInsets(l, r, side);
    if (l >= 40 && r >= 40 && fabs(l-r)<=1 && side != PLAirNotchUnknown) {
        assert(near(available.left, side == PLAirNotchRight ? 12 : l));
        assert(near(available.right, side == PLAirNotchLeft ? 12 : r));
    } else assert(near(available.left, l) && near(available.right, r));
    for (int home=0; home<=1; ++home) {
        PLAirRefinedGeometry g = PLAirRefinedLayoutForTab(w, h, t, b, l, r, side, home);
        double usableW = w - available.left - available.right - 16;
        double usableH = h - t - b - 20;
        if (!g.active) {
            assert(w <= h || usableW < 446 || usableH < 246);
            continue;
        }
        assert(near(g.left, available.left + 8));
        assert(near(g.top, t + 10));
        assert(near(g.top + g.height, h - b - 10));
        assert(near(g.centerX, g.left + g.railWidth + 14));
        assert(near(g.panelX, g.centerX + g.centerWidth + (g.showPanel ? 14 : 0)));
        assert(near(g.panelX + g.panelWidth, w - available.right - 8));
        assert(g.railWidth >= 64 && g.centerWidth >= 320);
        assert((g.height - 16) / 5 >= 44);
        assert(g.showPanel == (home && usableW >= 704 && usableH >= 361));
        if (g.showPanel) {
            assert(g.centerWidth >= 420 && g.panelWidth >= 164);
            /* Four full-width 44pt buttons with 12pt horizontal padding. */
            assert(g.panelWidth - 24 >= 140);
            /* Profile, progress, four buttons, status, spacing. */
            double topBlock = 8 + 44 + 4 + 20 + 2 + 17 + 3 + 15 + 2 + 4;
            double bottomBlock = 8 + 44 + 4 + 44 + 4 + 44 + 4 + 28 + 4 + 44 + 8;
            assert(g.height >= topBlock + bottomBlock);
        } else {
            assert(g.panelWidth == 0 && near(g.centerWidth, usableW - g.railWidth - 14));
        }
    }
}

int main(void) {
    assert(near(PLAirControlPadding(402), 6));
    assert(near(PLAirControlPadding(48), 2));
    assert(near(PLAirControlPadding(40), 0));
    /* iPhone 16 Pro at logical points, never physical resolution. */
    assert(PLAirNotchSideFromFixedSpace(0, 852, 852) == PLAirNotchLeft);
    assert(PLAirNotchSideFromFixedSpace(852, 0, 852) == PLAirNotchRight);
    assert(PLAirNotchSideFromFixedSpace(400, 401, 852) == PLAirNotchUnknown);
    assert(PLAirNotchSideFromFixedSpace(0, 852, 0) == PLAirNotchUnknown);
    PLAirRefinedGeometry left = PLAirRefinedLayout(852, 393, 0, 21, 62, 62, PLAirNotchLeft);
    PLAirRefinedGeometry right = PLAirRefinedLayout(852, 393, 0, 21, 62, 62, PLAirNotchRight);
    PLAirRefinedGeometry uncertain = PLAirRefinedLayout(852, 393, 0, 21, 62, 62, PLAirNotchUnknown);
    assert(left.active && right.active && uncertain.active);
    assert(near(left.left, 70) && near(left.panelX + left.panelWidth, 832));
    assert(near(right.left, 20) && near(right.panelX + right.panelWidth, 782));
    assert(near(left.centerWidth, right.centerWidth));
    assert(left.centerWidth >= uncertain.centerWidth || left.showPanel != uncertain.showPanel);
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
    assert(PLAirRefinedLayout(568, 320, 0, 0, 0, 0, PLAirNotchUnknown).active);
    assert(!PLAirRefinedLayout(568, 320, 0, 0, 0, 0, PLAirNotchUnknown).showPanel);
    assert(PLAirRefinedLayout(852, 300, 0, 21, 62, 62, PLAirNotchLeft).active);
    assert(!PLAirRefinedLayout(852, 300, 0, 21, 62, 62, PLAirNotchLeft).showPanel);
    assert(PLAirRefinedLayout(667, 375, 0, 0, 0, 0, PLAirNotchUnknown).active);
    /* Observed device bounds and the intermediate rotation window. */
    PLAirRefinedGeometry normal = PLAirRefinedLayout(874, 402, 0, 21, 62, 62, PLAirNotchLeft);
    PLAirRefinedGeometry shortH = PLAirRefinedLayout(874, 402, 0, 64, 62, 62, PLAirNotchLeft);
    PLAirRefinedGeometry transient = PLAirRefinedLayout(562, 370, 0, 64, 0, 0, PLAirNotchUnknown);
    assert(normal.active && shortH.active && !shortH.showPanel && transient.active && !transient.showPanel);
    assert(shortH.centerWidth >= normal.centerWidth);
    assert(!PLAirRefinedLayoutForTab(874, 402, 0, 21, 62, 62, PLAirNotchLeft, 0).showPanel);
    assert(!PLAirRefinedLayout(402, 874, 62, 65, 0, 0, PLAirNotchUnknown).active);
    int cases=0;
    for (int w=568;w<=1000;w+=4)
        for (int h=300;h<=460;h+=4)
            for (int inset=0;inset<=72;inset+=12)
                for (int orientation=0;orientation<=2;orientation++) {
                    check(w,h,0,21,inset,inset,(PLAirNotchSide)orientation);
                    check(w,h,0,21,inset,0,(PLAirNotchSide)orientation);
                    check(w,h,0,21,0,inset,(PLAirNotchSide)orientation);
                    check(w,h,0,64,inset,inset,(PLAirNotchSide)orientation);
                    cases+=4;
                }
    printf("Geometry cases passed: %d\n", cases);
    return 0;
}
