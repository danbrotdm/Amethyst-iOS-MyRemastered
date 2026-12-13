#include "../Natives/PLDownloadAPIContract.h"
#include <assert.h>
#include <string.h>
#include <stdio.h>

int main(void) {
    assert(PLCFLoaderType("Forge") == 1);
    assert(PLCFLoaderType("Fabric") == 4);
    assert(PLCFLoaderType("Quilt") == 5);
    assert(PLCFLoaderType("NeoForge") == 6);
    assert(PLCFLoaderType("neo-forge") == 6);
    assert(PLCFLoaderType("forgery") == 0);
    assert(PLCFLoaderType(NULL) == 0);
    assert(PLCFSortField("follows") == 2);
    assert(PLCFSortField("updated") == 3);
    assert(PLCFSortField("downloads") == 6);
    assert(PLCFSortField("newest") == 11);
    assert(PLCFSortField("relevance") == 0);
    assert(PLCFSortField(NULL) == 0);
    assert(!strcmp(PLMRSortField("updated", 1), "updated"));
    assert(!strcmp(PLMRSortField("downloads", 0), "downloads"));
    assert(!strcmp(PLMRSortField("invalid", 1), "relevance"));
    assert(!strcmp(PLMRSortField(NULL, 0), "follows"));
    assert(PLCFNextFileOffset(0, 50, 125, 1) == 50);
    assert(PLCFNextFileOffset(50, 50, 125, 1) == 100);
    assert(PLCFNextFileOffset(100, 25, 125, 1) == 0);
    assert(PLCFNextFileOffset(0, 0, 0, 1) == 0);
    assert(PLCFNextFileOffset(50, 0, 100, 1) == -1);
    assert(PLCFNextFileOffset(0, 51, 51, 1) == -1);
    assert(PLCFNextFileOffset(0, 50, 0, 0) == 50);
    assert(PLCFNextFileOffset(50, 10, 0, 0) == 0);
    assert(PLCFNextFileOffset(9950, 50, 20000, 1) == 0);
    assert(PLCFNextFileOffset(10000, 1, 20000, 1) == -1);
    assert(PLCFNextFileOffset(0, 50, 25, 1) == -1);
    for (const char *c = "&+=#%? /"; *c; c++)
        assert(!strchr(PL_QUERY_UNRESERVED, *c));
    assert(strlen(PL_QUERY_UNRESERVED) == 66);
    puts("Air download API contract checks passed");
    return 0;
}
