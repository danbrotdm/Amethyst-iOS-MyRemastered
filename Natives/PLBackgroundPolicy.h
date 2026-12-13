#ifndef PL_BACKGROUND_POLICY_H
#define PL_BACKGROUND_POLICY_H
#include <stdbool.h>
#include <stdint.h>

static inline bool PLBackgroundCanReuse(bool sameHost, bool sameType, bool samePath, bool attached) {
    return sameHost && sameType && samePath && attached;
}

static inline bool PLBackgroundCanPlay(bool hasPlayer, bool isVideo, bool attached, bool active, bool manuallyPaused) {
    return hasPlayer && isVideo && attached && active && !manuallyPaused;
}

static inline bool PLBackgroundImportIsCurrent(uint64_t operation, uint64_t current) {
    return operation == current;
}
#endif
