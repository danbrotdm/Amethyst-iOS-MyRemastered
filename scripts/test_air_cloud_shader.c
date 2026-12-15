#include "../Natives/AirCloudShader.h"
#include <assert.h>

int main(void) {
    char src[] = "vec3 vertex (int i) { return my_vertex(i); } vertex(1); vertexID; vertex";
    const char *name = "minecraft:core/clouds";
    assert(!air_fix_cloud_shader(src, sizeof(src)-1, 1, name));
    assert(!air_fix_cloud_shader(src, sizeof(src)-1, 0, "minecraft:core/gui"));
    assert(air_fix_cloud_shader(src, sizeof(src)-1, 0, name) == 2);
    assert(!strcmp(src, "vec3 airVtx (int i) { return my_vertex(i); } airVtx(1); vertexID; vertex"));
    assert(!air_fix_cloud_shader(src, sizeof(src)-1, 0, name));
    return 0;
}
