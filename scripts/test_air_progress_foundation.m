// Run on macOS only: clang -fobjc-arc -framework Foundation scripts/test_air_progress_foundation.m -o /tmp/air-foundation-test && /tmp/air-foundation-test
#import <Foundation/Foundation.h>
#include <assert.h>
#import "../Natives/PLDownloadProgressContract.h"

static NSProgress *reserveFile(NSProgress *root, uint64_t size) {
    NSProgress *file = [NSProgress new];
    file.totalUnitCount = PLDownloadWeight(size);
    root.totalUnitCount += file.totalUnitCount;
    [root addChild:file withPendingUnitCount:file.totalUnitCount];
    return file;
}
int main(void) {
    @autoreleasepool {
        NSProgress *root = [NSProgress new];
        root.totalUnitCount = 1;
        NSProgress *known = reserveFile(root, 100);
        NSProgress *unknown = reserveFile(root, 0);
        assert(root.totalUnitCount == 102);
        root.completedUnitCount += 1;  // scheduling guard
        known.completedUnitCount = PLDownloadUnverifiedUnits(100, 100);
        unknown.completedUnitCount = PLDownloadUnverifiedUnits(1, 200);
        assert(!root.finished);
        known.completedUnitCount = 0; // retry reuses same reservation
        assert(root.totalUnitCount == 102 && !root.finished);
        known.completedUnitCount = known.totalUnitCount;
        assert(!root.finished);
        unknown.completedUnitCount = unknown.totalUnitCount;
        assert(root.finished);

        NSProgress *cached = [NSProgress new];
        cached.totalUnitCount = 1;
        cached.completedUnitCount += 1; // nothing to transfer
        assert(cached.finished);

        NSProgress *failed = [NSProgress new];
        failed.totalUnitCount = 1;
        NSProgress *file = reserveFile(failed, 10);
        failed.completedUnitCount += 1;
        file.completedUnitCount = PLDownloadUnverifiedUnits(10, 10);
        [failed cancel];
        assert(failed.cancelled && !failed.finished);
        puts("Foundation download progress scenarios passed");
    }
    return 0;
}
