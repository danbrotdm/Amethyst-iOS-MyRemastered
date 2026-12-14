#include <assert.h>
#include <limits.h>
#include <stdio.h>
#include "../Natives/PLAirMemoryPolicy.h"

typedef struct { int max; int calls; int seen[64]; } Probe;
static AirHeapProbeResult probe(int mb, void *ctx) {
    Probe *p = ctx;
    assert(p->calls < 64);
    p->seen[p->calls++] = mb;
    if (p->max < 0) return AirHeapProbeFatal;
    return mb <= p->max ? AirHeapProbeFits : AirHeapProbeTrySmaller;
}
int main(void) {
    // Fresh availability is never inflated when already at/over the limit.
    assert(airMemoryHeapCeilingMB(0, 500, true, 7644) == 0);
    assert(airMemoryHeapCeilingMB(1100, 50, true, 7644) == 0);
    assert(airMemoryHeapCeilingMB(1300, 500, true, 7644) == 276);
    assert(airMemoryHeapCeilingMB(1300, 0, false, 7644) == 0);
    assert(airMemoryHeapCeilingMB(1456, 0, false, 7644) == 256);
    // Low-RAM iPhone X retains the existing full native reserve.
    assert(airMemoryHeapCeilingMB(1807, 200, true, 3072) == 607);
    // Credit only bounded launcher footprint, preserving at least 1024 MB for future native use.
    assert(airMemoryHeapCeilingMB(6488, 50, true, 7644) == 5338);
    assert(airMemoryHeapCeilingMB(6488, 600, true, 7644) == 5464);
    assert(airMemoryHeapCeilingMB(6488, 600, false, 7644) == 5288);
    assert(airMemoryHeapCeilingMB(3000, 600, true, 7644) == 1976);
    assert(airMemoryHeapCeilingMB(UINT64_MAX, UINT64_MAX, true, 7644) == 7644);
    assert(airMemoryHeapCeilingMB(UINT64_MAX, 0, false, INT_MAX) == INT_MAX - 1024);
    assert(airMemoryEstimatedLimitMB(6488, 512) == 7000);
    assert(airMemoryEstimatedLimitMB(UINT64_MAX, 512) == UINT64_MAX);
    assert(airMemoryRequestedMB(3822, 7644) == 3822);
    assert(airMemoryRequestedMB(INT_MAX, 7644) == 7644);
    assert(airMemoryRequestedMB(-1, 7644) == 256);
    assert(airMemoryRequestedMB(3822, 0) == 0);
    // Fast path probes exactly once, no unnecessary reservation.
    Probe p = {.max = 4000};
    assert(airMemoryFindReservableHeapMB(3822, probe, &p) == 3822 && p.calls == 1);
    p = (Probe){.max = 2800};
    assert(airMemoryFindReservableHeapMB(3822, probe, &p) == 2798 && p.calls == 3);
    assert(p.seen[0] == 3822 && p.seen[1] == 3310 && p.seen[2] == 2798);
    p = (Probe){.max = 1024};
    assert(airMemoryFindReservableHeapMB(1100, probe, &p) == 1024 && p.calls == 2);
    p = (Probe){.max = 1023};
    assert(airMemoryFindReservableHeapMB(1100, probe, &p) == 0 && p.calls == 2);
    p = (Probe){.max = 256};
    assert(airMemoryFindReservableHeapMB(700, probe, &p) == 256 && p.calls == 2);
    p = (Probe){.max = 255};
    assert(airMemoryFindReservableHeapMB(255, probe, &p) == 0 && p.calls == 0);
    assert(airMemoryFindReservableHeapMB(0, probe, &p) == 0 && p.calls == 0);
    p = (Probe){.max = -1};
    assert(airMemoryFindReservableHeapMB(3822, probe, &p) == 0 && p.calls == 1);
    puts("Memory budgets, overflow bounds and VA fallback passed");
}
