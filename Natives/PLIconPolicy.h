#ifndef PL_ICON_POLICY_H
#define PL_ICON_POLICY_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

// Bound the entire image pipeline, including queued disk and decode work,
// not just the number of sockets. Speculative prefetch must not crowd out UI.
enum { PLIconMaxActive = 6, PLIconMaxPendingPrefetch = 24 };
static inline bool PLIconCanStart(size_t active) {
    return active < PLIconMaxActive;
}
static inline bool PLIconPendingPrefetchAllowed(size_t pending) {
    return pending < PLIconMaxPendingPrefetch;
}
static inline bool PLIconAcceptHTTPStatus(long status) {
    return status >= 200 && status < 300;
}
static inline bool PLIconShouldFallback(bool current, bool alreadyTriedOriginal, bool hasDistinctOriginal) {
    return current && !alreadyTriedOriginal && hasDistinctOriginal;
}
static inline bool PLIconAcceptDataSize(uint64_t length) {
    // Guard decode/cache work, not the URLSession receive buffer itself.
    return length > 0 && length <= 32ULL * 1024 * 1024;
}
#endif
