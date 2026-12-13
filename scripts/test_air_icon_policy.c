#include <assert.h>
#include <stdio.h>
#include "../Natives/PLIconPolicy.h"
int main(void) {
    assert(PLIconCanStart(0)); assert(PLIconCanStart(5)); assert(!PLIconCanStart(6)); assert(!PLIconCanStart(7));
    assert(PLIconPendingPrefetchAllowed(0)); assert(PLIconPendingPrefetchAllowed(23)); assert(!PLIconPendingPrefetchAllowed(24));
    assert(!PLIconAcceptHTTPStatus(0)); assert(!PLIconAcceptHTTPStatus(199)); assert(PLIconAcceptHTTPStatus(200));
    assert(PLIconAcceptHTTPStatus(299)); assert(!PLIconAcceptHTTPStatus(300)); assert(!PLIconAcceptHTTPStatus(404));
    assert(PLIconShouldFallback(true,false,true)); assert(!PLIconShouldFallback(false,false,true));
    assert(!PLIconShouldFallback(true,true,true)); assert(!PLIconShouldFallback(true,false,false));
    assert(!PLIconAcceptDataSize(0)); assert(PLIconAcceptDataSize(1)); assert(PLIconAcceptDataSize(32ULL*1024*1024)); assert(!PLIconAcceptDataSize(32ULL*1024*1024+1));
    puts("Icon pipeline policy: 21 checks passed"); return 0;
}
