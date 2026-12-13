#ifndef PL_DOWNLOAD_API_CONTRACT_H
#define PL_DOWNLOAD_API_CONTRACT_H

#include <strings.h>
#include <stddef.h>

// https://docs.curseforge.com/rest-api/ (ModLoaderType, ModsSearchSortField, pagination)
static inline int PLCFLoaderType(const char *loader) {
    if (!loader) return 0;
    if (!strcasecmp(loader, "forge")) return 1;
    if (!strcasecmp(loader, "fabric")) return 4;
    if (!strcasecmp(loader, "quilt")) return 5;
    if (!strcasecmp(loader, "neoforge") || !strcasecmp(loader, "neo-forge")) return 6;
    return 0;
}
static inline int PLCFSortField(const char *sort) {
    if (!sort) return 0;
    if (!strcasecmp(sort, "follows")) return 2; // Popularity
    if (!strcasecmp(sort, "updated")) return 3; // LastUpdated
    if (!strcasecmp(sort, "downloads")) return 6; // TotalDownloads
    if (!strcasecmp(sort, "newest")) return 11; // ReleasedDate
    return 0; // Relevance is not a separate CurseForge sort field.
}
static inline const char *PLMRSortField(const char *sort, int hasQuery) {
    const char *fields[] = { "relevance", "downloads", "follows", "newest", "updated" };
    for (size_t i = 0; sort && i < sizeof(fields)/sizeof(fields[0]); i++)
        if (!strcasecmp(sort, fields[i])) return fields[i];
    return hasQuery ? "relevance" : "follows";
}
enum { PLCF_PAGE_SIZE = 50, PLCF_MAX_RESULTS = 10000 };
// Negative: malformed or stalled response; zero: finished; positive: next offset.
static inline int PLCFNextFileOffset(int offset, int count, int total, int hasTotal) {
    if (offset < 0 || offset >= PLCF_MAX_RESULTS || count < 0 ||
        count > PLCF_PAGE_SIZE || count > PLCF_MAX_RESULTS - offset ||
        (hasTotal && (total < 0 || total < offset + count))) return -1;
    int end = offset + count;
    if (end == PLCF_MAX_RESULTS || (hasTotal && end >= total)) return 0;
    if (!count) return hasTotal ? -1 : 0;
    if (!hasTotal && count < PLCF_PAGE_SIZE) return 0;
    return end;
}
#define PL_QUERY_UNRESERVED "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~"

#ifdef __OBJC__
#import <Foundation/Foundation.h>
static inline NSString *PLDownloadEncodeQuery(NSString *value) {
    return [value stringByAddingPercentEncodingWithAllowedCharacters:
        [NSCharacterSet characterSetWithCharactersInString:[NSString stringWithUTF8String:PL_QUERY_UNRESERVED]]];
}
#endif
#endif
