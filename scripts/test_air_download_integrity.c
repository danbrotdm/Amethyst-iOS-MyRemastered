#include "../Natives/PLDownloadIntegrityPolicy.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>

int main(void) {
    uint8_t tail[65557] = {0};
    const uint8_t sig[] = {0x50,0x4b,0x05,0x06};
    assert(!PLDownloadZipTailHasEOCD(NULL, 22));
    memcpy(tail, sig, sizeof(sig));
    for (size_t n = 0; n < 22; n++) assert(!PLDownloadZipTailHasEOCD(tail,n));
    assert(PLDownloadZipTailHasEOCD(tail,22));
    assert(!PLDownloadZipTailHasEOCD(tail,23));
    tail[20] = 4;
    assert(!PLDownloadZipTailHasEOCD(tail,25));
    assert(PLDownloadZipTailHasEOCD(tail,26));
    // Signature inside comment must not mask the valid record.
    memcpy(tail+22,sig,sizeof(sig));
    assert(PLDownloadZipTailHasEOCD(tail,26));
    tail[20] = 255; tail[21] = 255;
    assert(PLDownloadZipTailHasEOCD(tail,sizeof(tail)));
    assert(!PLDownloadZipTailHasEOCD(tail,sizeof(tail)-1));
    memset(tail,0,sizeof(tail));
    memcpy(tail+100,sig,sizeof(sig));
    assert(PLDownloadZipTailHasEOCD(tail,122));
    assert(!PLDownloadZipTailHasEOCD(tail,121));
    puts("ZIP EOCD integrity tests passed");
}
