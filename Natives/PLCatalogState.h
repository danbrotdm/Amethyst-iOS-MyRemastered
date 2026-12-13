#ifndef PL_CATALOG_STATE_H
#define PL_CATALOG_STATE_H
#include <stdbool.h>
#include <stddef.h>
#include <string.h>

// A zero-result first page is a completed query, not an unloaded query.
// Failed requests are retried by a user action rather than by cell display.
static inline bool PLCatalogShouldAutoLoad(size_t count, size_t offset, bool loading, bool failed) {
    return count == 0 && offset == 0 && !loading && !failed;
}
static inline bool PLCatalogShouldPrefetch(size_t row, size_t count, bool hasMore, bool loading, bool failed, bool visible) {
    return visible && hasMore && !loading && !failed && count > 0 && row < count && count - row <= 5;
}
static inline const char *PLCatalogResolveAlias(const char *version, const char *release, const char *snapshot) {
    if (!version || !*version) return NULL;
    const char *resolved = version;
    if (!strcmp(version, "latest-release")) resolved = release;
    else if (!strcmp(version, "latest-snapshot")) resolved = snapshot;
    if (!resolved || !*resolved || !strcmp(resolved, "latest-release") || !strcmp(resolved, "latest-snapshot")) return NULL;
    return resolved;
}
#endif
