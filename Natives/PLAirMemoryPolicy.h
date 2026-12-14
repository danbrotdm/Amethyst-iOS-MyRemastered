#ifndef PL_AIR_MEMORY_POLICY_H
#define PL_AIR_MEMORY_POLICY_H

#include <stdbool.h>
#include <stdint.h>
#include <limits.h>

// A launch uses a fresh OS reading. Credit only a bounded amount of the
// existing launcher footprint against the total native budget; reserve at
// least 1024 MiB of *remaining* memory for JVM and graphics allocations.
enum {
    AirMinimumHeapMB = 256,
    AirNativeReserveMB = 1200,
    AirMinimumRemainingNativeMB = 1024,
    AirHeapFallbackStepMB = 512,
    AirHeapFallbackFloorMB = 1024
};

static inline uint64_t airMemoryEstimatedLimitMB(uint64_t availableMB, uint64_t footprintMB) {
    return footprintMB > UINT64_MAX - availableMB ? UINT64_MAX : availableMB + footprintMB;
}

static inline int airMemoryHeapCeilingMB(uint64_t availableMB, uint64_t footprintMB,
                                        bool footprintKnown, int deviceMB) {
    uint64_t reserve = AirNativeReserveMB;
    // Preserve the full historic reserve on lower-memory devices; earlier
    // iPhone X testing showed that increasing even a small heap can cause jetsam.
    if (footprintKnown && deviceMB >= 4096) {
        uint64_t maxCredit = AirNativeReserveMB - AirMinimumRemainingNativeMB;
        reserve -= footprintMB < maxCredit ? footprintMB : maxCredit;
    }
    uint64_t safe = availableMB > reserve ? availableMB - reserve : 0;
    if (deviceMB <= 0) return 0;
    if (safe > (uint64_t)deviceMB) safe = (uint64_t)deviceMB;
    // Leave room for the existing allocmem + 1024 jetsam-limit arithmetic.
    if (safe > (uint64_t)(INT_MAX - AirMinimumRemainingNativeMB)) {
        safe = INT_MAX - AirMinimumRemainingNativeMB;
    }
    return safe >= AirMinimumHeapMB ? (int)safe : 0;
}

static inline int airMemoryRequestedMB(int64_t requestedMB, int deviceMB) {
    if (deviceMB < AirMinimumHeapMB) return 0;
    int maxMB = deviceMB < INT_MAX - AirMinimumRemainingNativeMB
        ? deviceMB : INT_MAX - AirMinimumRemainingNativeMB;
    if (requestedMB < AirMinimumHeapMB) return AirMinimumHeapMB;
    return requestedMB > maxMB ? maxMB : (int)requestedMB;
}

typedef enum {
    AirHeapProbeFits,
    AirHeapProbeTrySmaller,
    AirHeapProbeFatal
} AirHeapProbeResult;
typedef AirHeapProbeResult (*AirHeapProbe)(int megabytes, void *context);

// Try the requested value first and always test the exact lower bound, even
// when the starting value is not a multiple of 512. Never increase the heap.
static inline int airMemoryFindReservableHeapMB(int requestedMB, AirHeapProbe probe, void *context) {
    if (!probe || requestedMB < AirMinimumHeapMB) return 0;
    const int floorMB = requestedMB >= AirHeapFallbackFloorMB ? AirHeapFallbackFloorMB : AirMinimumHeapMB;
    for (int candidate = requestedMB;;) {
        AirHeapProbeResult result = probe(candidate, context);
        if (result == AirHeapProbeFits) return candidate;
        if (result != AirHeapProbeTrySmaller || candidate == floorMB) return 0;
        int next = candidate - AirHeapFallbackStepMB;
        candidate = next > floorMB ? next : floorMB;
    }
}
#endif
