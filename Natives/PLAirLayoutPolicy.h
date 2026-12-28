#ifndef PL_AIR_LAYOUT_POLICY_H
#define PL_AIR_LAYOUT_POLICY_H

/* Point-based geometry; use actual container sizes, never physical screen pixels. */
static inline double PLAirClamp(double value, double lo, double hi) {
    return value < lo ? lo : (value > hi ? hi : value);
}

// Each profile column must fit its inset groups and segmented accessories.
static inline int PLAirProfileSplit(double width, double height) {
    return width > height && width >= 2 * 360 + 12;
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
static inline int PLAirStackDialogActions(double safeWidth, double safeHeight, double widest) {
    double dialog = PLAirClamp(safeWidth - 24, 0, 520);
    return safeHeight >= 420 && dialog - 36 - 16 < 3 * widest;
}

static inline int PLAirInlineVersionSearch(double width, double height, int versionTab) {
    return versionTab && width >= 560 && width > height && height < 500;
}

static inline double PLAirCatalogSidebarWidth(double safeWidth, double safeHeight, int isVersionTab) {
    /* Drift keeps categories and compact filters above the vertical results. */
    (void)safeWidth; (void)safeHeight; (void)isVersionTab;
    return 0;
}
/* Air measurements are logical points. Keep controls inside the visible playfield. */
enum { PLAirControlEdge = 6, PLAirMenuGutter = 12, PLAirMenuGap = 8 };
static inline double PLAirControlPadding(double span) {
    return PLAirClamp((span - 44) / 2, 0, PLAirControlEdge);
}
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
    /* UIKit can mirror the island inset. Relax only a known symmetric
       mirror; retain distinct or uncertain safe areas unchanged. */
    if (insets.left >= 40 && insets.right >= 40 &&
        insets.left - insets.right <= 1 && insets.right - insets.left <= 1) {
        if (side == PLAirNotchLeft) insets.right = 12;
        if (side == PLAirNotchRight) insets.left = 12;
    }
    return insets;
}
static inline PLAirRefinedGeometry PLAirRefinedLayoutForTab(double width, double height,
        double top, double bottom, double left, double right, PLAirNotchSide side, int wantsPanel) {
    PLAirRefinedGeometry g = {0};
    PLAirHorizontalInsets sa = PLAirRefinedInsets(left, right, side);
    /* The rail already sits inside the safe area. Keep compact landscape
       gutters separate from the in-game control padding. */
    const double edge = 8, gap = 14, verticalEdge = 10;
    const double usableW = width - sa.left - sa.right - 2 * edge;
    const double usableH = height - top - bottom - 2 * verticalEdge;
    /* A short or narrow landscape window still gets the navigation rail.
       Only Home needs the separate launch panel, and only when all controls fit. */
    if (width <= height || usableW < 446 || usableH < 246) return g;
    g.active = 1;
    g.left = sa.left + edge;
    g.top = top + verticalEdge;
    g.height = usableH;
    g.railWidth = 64;
    g.showPanel = wantsPanel && usableW >= 704 && usableH >= 361;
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
