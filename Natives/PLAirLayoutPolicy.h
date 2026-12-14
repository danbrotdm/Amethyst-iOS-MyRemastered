#ifndef PL_AIR_LAYOUT_POLICY_H
#define PL_AIR_LAYOUT_POLICY_H

/* Point-based geometry; use actual container sizes, never physical screen pixels. */
static inline double PLAirClamp(double value, double lo, double hi) {
    return value < lo ? lo : (value > hi ? hi : value);
}

static inline double PLAirPreferenceAccessoryWidth(double rowWidth) {
    if (rowWidth <= 0) return 104;
    return PLAirClamp(rowWidth * 0.37, 0, 240);
}

static inline double PLAirHomeLaunchWidth(double safeWidth) {
    return PLAirClamp(safeWidth - 32, 1, 320);
}

static inline int PLAirHomeUsesTwoRows(double safeWidth, double requiredWidth) {
    return safeWidth < requiredWidth;
}
static inline double PLAirCatalogSidebarWidth(double safeWidth, double safeHeight, int isVersionTab) {
    if (isVersionTab || safeWidth < 560 || safeHeight < 420) return 0;
    return PLAirClamp(safeWidth * 0.3, 160, 280);
}
/* A full-screen iPhone in landscape can have conservative symmetric iOS side
 * insets. Only reclaim the non-camera side when the physical top of the phone
 * has been mapped confidently. Already-asymmetric or unknown insets are kept. */
typedef enum { PLAirNotchUnknown = 0, PLAirNotchLeft, PLAirNotchRight } PLAirNotchSide;
typedef struct { double left, right; } PLAirHorizontalInsets;
typedef struct {
    int active, showPanel;
    double left, top, height, railWidth, centerX, centerWidth, panelX, panelWidth;
} PLAirRefinedGeometry;

static inline PLAirNotchSide PLAirNotchSideFromFixedSpace(double topX, double bottomX, double width) {
    if (width <= 0) return PLAirNotchUnknown;
    if (bottomX - topX > width * 0.75) return PLAirNotchLeft;
    if (topX - bottomX > width * 0.75) return PLAirNotchRight;
    return PLAirNotchUnknown;
}
static inline PLAirHorizontalInsets PLAirRefinedInsets(double left, double right, PLAirNotchSide side) {
    PLAirHorizontalInsets insets = { left > 0 ? left : 0, right > 0 ? right : 0 };
    /* Symmetric substantial insets describe the conservative iPhone safe area.
       Do not discard a genuinely asymmetric inset or an uncertain obstruction. */
    double difference = insets.left - insets.right;
    if (insets.left >= 20 && insets.right >= 20 && difference >= -1 && difference <= 1) {
        if (side == PLAirNotchLeft) insets.right = 0;
        if (side == PLAirNotchRight) insets.left = 0;
    }
    return insets;
}
static inline PLAirRefinedGeometry PLAirRefinedLayoutForTab(double width, double height,
        double top, double bottom, double left, double right, PLAirNotchSide side, int wantsPanel) {
    PLAirRefinedGeometry g = {0};
    PLAirHorizontalInsets sa = PLAirRefinedInsets(left, right, side);
    const double edge = 6, gap = 8;
    const double usableW = width - sa.left - sa.right - 2 * edge;
    const double usableH = height - top - bottom - 2 * edge;
    /* A short or narrow landscape window still gets the navigation rail.
       Only Home needs the separate launch panel, and only when all controls fit. */
    if (width <= height || usableW < 440 || usableH < 240) return g;
    g.active = 1;
    g.left = sa.left + edge;
    g.top = top + edge;
    g.height = usableH;
    g.railWidth = 50;
    g.showPanel = wantsPanel && usableW >= 650 && usableH >= 355;
    g.panelWidth = g.showPanel ? PLAirClamp(usableW * 0.23, 164, 190) : 0;
    g.centerX = g.left + g.railWidth + gap;
    g.centerWidth = usableW - g.railWidth - gap - (g.showPanel ? g.panelWidth + gap : 0);
    g.panelX = g.centerX + g.centerWidth + (g.showPanel ? gap : 0);
    return g;
}

static inline PLAirRefinedGeometry PLAirRefinedLayout(double width, double height,
        double top, double bottom, double left, double right, PLAirNotchSide side) {
    return PLAirRefinedLayoutForTab(width, height, top, bottom, left, right, side, 1);
}

/* Home cards must never be forced into a second column below their minimum.
   The stored tile sizes are not modified when the presentation adapts. */
static inline int PLAirHomeColumns(double width, double edge, double gap, double minimum, int maximum) {
    if (width <= 2 * edge || minimum <= 0 || maximum < 1) return 1;
    int columns = (int)((width - 2 * edge + gap) / (minimum + gap));
    return columns < 1 ? 1 : (columns > maximum ? maximum : columns);
}

#endif
