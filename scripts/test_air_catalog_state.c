#include <assert.h>
#include <stdio.h>
#include "../Natives/PLCatalogState.h"

int main(void) {
    assert(PLCatalogShouldAutoLoad(0, 0, false, false));
    assert(!PLCatalogShouldAutoLoad(0, 30, false, false));
    assert(!PLCatalogShouldAutoLoad(0, 0, true, false));
    assert(!PLCatalogShouldAutoLoad(0, 0, false, true));
    assert(!PLCatalogShouldAutoLoad(30, 30, false, false));
    assert(PLCatalogShouldPrefetch(25, 30, true, false, false, true));
    assert(PLCatalogShouldPrefetch(29, 30, true, false, false, true));
    assert(!PLCatalogShouldPrefetch(24, 30, true, false, false, true));
    assert(!PLCatalogShouldPrefetch(30, 30, true, false, false, true));
    assert(!PLCatalogShouldPrefetch(0, 0, true, false, false, true));
    assert(!PLCatalogShouldPrefetch(29, 30, false, false, false, true));
    assert(!PLCatalogShouldPrefetch(29, 30, true, true, false, true));
    assert(!PLCatalogShouldPrefetch(29, 30, true, false, true, true));
    assert(!PLCatalogShouldPrefetch(29, 30, true, false, false, false));
    assert(!strcmp(PLCatalogResolveAlias("latest-release", "1.21.11", "26w01a"), "1.21.11"));
    assert(!strcmp(PLCatalogResolveAlias("latest-snapshot", "1.21.11", "26w01a"), "26w01a"));
    assert(!strcmp(PLCatalogResolveAlias("1.20.1", NULL, NULL), "1.20.1"));
    assert(PLCatalogResolveAlias("latest-release", NULL, NULL) == NULL);
    assert(PLCatalogResolveAlias("latest-release", "latest-release", NULL) == NULL);
    assert(PLCatalogResolveAlias(NULL, NULL, NULL) == NULL);
    assert(PLCatalogResolveAlias("", NULL, NULL) == NULL);
    puts("Catalog state contract: 21 checks passed");
}
