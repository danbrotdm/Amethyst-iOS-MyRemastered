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
    if (isVersionTab || safeWidth < 560 || safeHeight < 342) return 0;
    return PLAirClamp(safeWidth * 0.3, 160, 280);
}
#endif
