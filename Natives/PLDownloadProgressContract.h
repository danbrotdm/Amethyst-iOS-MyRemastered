#ifndef PL_DOWNLOAD_PROGRESS_CONTRACT_H
#define PL_DOWNLOAD_PROGRESS_CONTRACT_H
#include <stdint.h>

// Unknown-size files still reserve a unit. Every logical file retains one unit
// until HTTP, disk publication and integrity validation succeed.
static inline int64_t PLDownloadWeight(uint64_t expected) {
    if (expected == 0) return 1;
    return expected > (uint64_t)INT64_MAX ? INT64_MAX : (int64_t)expected;
}
static inline int64_t PLDownloadUnverifiedUnits(int64_t weight, int64_t transferred) {
    if (weight <= 1 || transferred <= 0) return 0;
    return transferred < weight ? transferred : weight - 1;
}
#endif
