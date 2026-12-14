#include "../Natives/PLAirRendererPolicy.h"
#include <assert.h>
#include <stdio.h>

int main(void) {
    /* The reported failing launch; explicit MobileGlues was successful. */
    assert(airAutoUsesMobileGlues("auto", "1.21.11", NULL));
    /* Upstream ANGLE compatibility boundary. */
    assert(airAutoUsesMobileGlues("auto", "1.21.6", NULL));
    assert(airAutoUsesMobileGlues("auto", "1.21.6-pre1", NULL));
    assert(airAutoUsesMobileGlues("auto", "1.21.11-rc2", NULL));
    assert(airAutoUsesMobileGlues("auto", "25w16a", NULL));
    assert(airAutoUsesMobileGlues("auto", "25w46a", NULL));
    assert(!airAutoUsesMobileGlues("auto", "25w15a", NULL));
    assert(!airAutoUsesMobileGlues("auto", "1.21.5", NULL));
    assert(!airAutoUsesMobileGlues("auto", "1.21", NULL));
    assert(!airAutoUsesMobileGlues("auto", "1.20.1", NULL));
    assert(!airAutoUsesMobileGlues("auto", "26.4", NULL));
    assert(!airAutoUsesMobileGlues("auto", "26.2", NULL));
    /* Metadata, rather than mod loader name or version, is authoritative. */
    assert(airAutoUsesMobileGlues("auto", "fabric-loader-0.18.4-1.21.11", "1.21.11"));
    assert(airAutoUsesMobileGlues("auto", "my-instance", "1.21.9"));
    assert(!airAutoUsesMobileGlues("auto", "1.21.11-looks-like-release", "1.20.1"));
    assert(!airAutoUsesMobileGlues("auto", "1.21.11-custom", NULL));
    assert(!airAutoUsesMobileGlues("auto", "1.21.60x", NULL));
    assert(!airAutoUsesMobileGlues("auto", "25w99a", NULL));
    assert(!airAutoUsesMobileGlues("auto", NULL, NULL));
    assert(!airAutoUsesMobileGlues("auto", "", ""));
    assert(!airAutoUsesMobileGlues(NULL, "1.21.11", NULL));
    assert(!airAutoUsesMobileGlues("libtinygl4angle.dylib", "1.21.11", NULL));
    assert(!airAutoUsesMobileGlues("libmetallum.dylib", "1.21.11", NULL));
    assert(!airAutoUsesMobileGlues("libmobileglues.dylib", "1.21.11", NULL));
    puts("Auto renderer compatibility boundary and explicit preference tests passed");
    return 0;
}
