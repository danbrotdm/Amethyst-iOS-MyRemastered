// Auto policy for the affected 1.21 release family; leave the 26.x routing
// unchanged until separately verified on-device.
#pragma once
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>

static inline bool airRendererVersionAffected(const char *versionId) {
    if (!versionId) return false;
    if (strncmp(versionId, "1.21.", 5) == 0) {
        const char *patchStart = versionId + 5;
        if (*patchStart < '0' || *patchStart > '9') return false;
        char *end = NULL;
        long patch = strtol(patchStart, &end, 10);
        if (patch < 6 || patch > 99) return false;
        if (*end == '\0') return true;
        // Vanilla prereleases and release candidates, not arbitrary profile IDs.
        const char *suffix = end;
        if (strncmp(suffix, "-pre", 4) == 0) suffix += 4;
        else if (strncmp(suffix, "-rc", 3) == 0) suffix += 3;
        else return false;
        if (*suffix < '0' || *suffix > '9') return false;
        while (*suffix >= '0' && *suffix <= '9') ++suffix;
        return *suffix == '\0';
    }
    // 25w16a introduced the upstream ANGLE compatibility issue.
    if (strlen(versionId) == 6 && strncmp(versionId, "25w", 3) == 0 &&
        versionId[3] >= '0' && versionId[3] <= '9' &&
        versionId[4] >= '0' && versionId[4] <= '9' &&
        versionId[5] >= 'a' && versionId[5] <= 'z') {
        int week = (versionId[3] - '0') * 10 + (versionId[4] - '0');
        return week >= 16 && week <= 53;
    }
    return false;
}

static inline bool airAutoUsesMobileGlues(const char *renderer, const char *versionId, const char *inheritsFrom) {
    return renderer && strcmp(renderer, "auto") == 0 &&
        airRendererVersionAffected(inheritsFrom && *inheritsFrom ? inheritsFrom : versionId);
}
