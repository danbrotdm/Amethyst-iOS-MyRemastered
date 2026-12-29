#include <assert.h>
#include <stdio.h>
#include "../Natives/Drift/DriftImportGate.h"
int main(void){
    assert(DriftMayPublishImportedProfile(true,true,0,true,false));
    assert(!DriftMayPublishImportedProfile(false,true,0,true,false));
    assert(!DriftMayPublishImportedProfile(true,false,0,true,false));
    assert(!DriftMayPublishImportedProfile(true,true,1,true,false));
    assert(!DriftMayPublishImportedProfile(true,true,0,false,false));
    assert(!DriftMayPublishImportedProfile(true,true,0,true,true));
    puts("Import publication gate: six terminal-state cases passed");
    return 0;
}
