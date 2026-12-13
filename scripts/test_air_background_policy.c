#include <assert.h>
#include <stdio.h>
#include "../Natives/PLBackgroundPolicy.h"
int main(void) {
    unsigned checks = 0;
    for (unsigned mask=0; mask<16; mask++) {
        assert(PLBackgroundCanReuse(mask&1,mask&2,mask&4,mask&8)==(mask==15));
        checks++;
    }
    for (unsigned mask=0; mask<32; mask++) {
        assert(PLBackgroundCanPlay(mask&1,mask&2,mask&4,mask&8,mask&16)==(mask==15));
        checks++;
    }
    assert(PLBackgroundImportIsCurrent(5,5)); checks++;
    assert(!PLBackgroundImportIsCurrent(5,6)); checks++;
    assert(!PLBackgroundImportIsCurrent(0,UINT64_MAX)); checks++;
    printf("Background policy: %u checks passed\n", checks);
    return 0;
}
