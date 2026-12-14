// Auto selection and startup evidence for the iOS launcher.
#pragma once
#include "PLAirLegacy.h"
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

// Only classic Java GL releases and known GL snapshots participate in retries.
// Unknown metadata, installers and Vulkan-era releases keep their existing route.
static inline bool airClassicGL(const char *v) {
    if (!v || !*v) return false;
    if (airEarlyId(v) || airRendererVersionAffected(v)) return true;
    if (strncmp(v, "1.", 2) || v[2] < '0' || v[2] > '9') return false;
    char *end;
    long minor = strtol(v + 2, &end, 10);
    if (minor > 21) return false;
    if (*end == '.') {
        ++end;
        if (*end < '0' || *end > '9') return false;
        if (strtol(end, &end, 10) > 99) return false;
    }
    if (!*end) return true;
    if (!strncmp(end, "-rc", 3)) end += 3;
    else if (!strncmp(end, "-pre", 4)) end += 4;
    else return false;
    if (*end < '0' || *end > '9') return false;
    while (*end >= '0' && *end <= '9') ++end;
    return !*end;
}

enum { AirAngle = 1, AirMG = 2 };
static inline int airPickGL(int preferred, int good, int failed, int available) {
    int usable = available & ~failed;
    if ((good == AirAngle || good == AirMG) && (good & usable)) return good;
    if (preferred & usable) return preferred;
    return usable & (AirMG | AirAngle);
}

typedef struct {
    bool presented, atlas, guiFailure, stopped;
    unsigned framebufferErrors;
    size_t used;
    char line[4096];
} AirGLProbe;

typedef enum { AirPending, AirReady, AirBadGUI, AirBadContext, AirBadNative } AirGLResult;
static inline AirGLResult airGLLine(AirGLProbe *p, const char *line) {
    if (strstr(line, "[CHAT]") || strstr(line, "[STDOUT]") ||
        strstr(line, "[Server thread/")) return AirPending;
    if (strstr(line, "java.lang.UnsatisfiedLinkError:") &&
        (strstr(line, "libjcocoa") || strstr(line, "/jna/"))) return AirBadNative;
    if (strstr(line, "[egl_bridge] First frame rendered,") ||
        strstr(line, "[RenderDiag] first eglSwapBuffers OK")) p->presented = true;
    if (strstr(line, "[Render thread/") || strstr(line, "[Client thread/")) {
        if (strstr(line, "Couldn't compile pipeline minecraft:pipeline/gui:") ||
            strstr(line, "Couldn't compile pipeline minecraft:pipeline/mojang_logo:") ||
            strstr(line, "Couldn't compile vertex shader (minecraft:core/gui)") ||
            strstr(line, "Couldn't compile fragment shader (minecraft:core/gui)"))
            p->guiFailure = true;
        if (strstr(line, "Framebuffer is incomplete: Attachment has zero size"))
            ++p->framebufferErrors;
        if (strstr(line, "Created:") && (strstr(line, "atlas") || strstr(line, "textures/blocks")))
            p->atlas = true;
    }
    if (strstr(line, "GLFW error 65543") &&
        (strstr(line, "Failed to create window") || strstr(line, "OpenGL")))
        return AirBadContext;
    if (strstr(line, "java.lang.IllegalStateException: Failed to initialize GLFW"))
        return AirBadContext;
    if (p->guiFailure && p->framebufferErrors >= 3) return AirBadGUI;
    if (p->atlas && p->presented && !p->guiFailure && !p->framebufferErrors) return AirReady;
    return AirPending;
}

// STDIO chunks can contain partial lines. Discard oversized lines, never parse
// a suffix as a new event. No log contents are persisted by this probe.
static inline AirGLResult airGLFeed(AirGLProbe *p, const char *bytes, size_t count) {
    if (p->stopped) return AirPending;
    for (size_t i = 0; i < count; ++i) {
        if (bytes[i] != '\n') {
            if (p->used < sizeof p->line) p->line[p->used++] = bytes[i];
            continue;
        }
        AirGLResult result = AirPending;
        if (p->used < sizeof p->line) {
            p->line[p->used] = 0;
            result = airGLLine(p, p->line);
        }
        p->used = 0;
        if (result != AirPending) {
            p->stopped = true;
            return result;
        }
    }
    return AirPending;
}

static inline int airFailureMask(int saved) {
    return saved >= -3 && saved < 0 ? -saved : 0;
}
