#ifndef PLDownloadIntegrityPolicy_h
#define PLDownloadIntegrityPolicy_h
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

// An EOCD must contain the entire fixed record and the declared comment.
// This is a truncation check, not full ZIP or CRC validation.
static inline bool PLDownloadZipTailHasEOCD(const uint8_t *tail, size_t length) {
    if (!tail || length < 22) return false;
    for (size_t i = length - 22;; --i) {
        if (tail[i] == 0x50 && tail[i+1] == 0x4b &&
            tail[i+2] == 0x05 && tail[i+3] == 0x06) {
            size_t comment = (size_t)tail[i+20] | ((size_t)tail[i+21] << 8);
            if (comment == length - i - 22) return true;
        }
        if (i == 0) break;
    }
    return false;
}
#endif
