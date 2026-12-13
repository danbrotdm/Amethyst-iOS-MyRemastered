#include "../Natives/PLDownloadProgressContract.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    assert(PLDownloadWeight(0) == 1);
    assert(PLDownloadWeight(1250) == 1250);
    assert(PLDownloadWeight(UINT64_MAX) == INT64_MAX);
    assert(PLDownloadUnverifiedUnits(1, 0) == 0);
    assert(PLDownloadUnverifiedUnits(1, 10000) == 0);
    assert(PLDownloadUnverifiedUnits(100, -1) == 0);
    assert(PLDownloadUnverifiedUnits(100, 0) == 0);
    assert(PLDownloadUnverifiedUnits(100, 50) == 50);
    assert(PLDownloadUnverifiedUnits(100, 100) == 99);
    assert(PLDownloadUnverifiedUnits(100, 200) == 99);
    assert(PLDownloadUnverifiedUnits(100, 1) == 1);
    assert(PLDownloadUnverifiedUnits(INT64_MAX, INT64_MAX) == INT64_MAX - 1);
    puts("Download progress contract: 12 checks passed");
}
