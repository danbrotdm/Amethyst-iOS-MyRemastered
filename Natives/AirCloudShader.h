#pragma once
#include <string.h>

// Metal reserves "vertex". Keep offsets unchanged for shader diagnostics.
static inline int air_fix_cloud_shader(char *src, size_t len, int kind, const char *name) {
    if (!src || kind != 0 || !name || strcmp(name, "minecraft:core/clouds")) return 0;
    int count = 0;
    for (size_t i = 0; i + 6 <= len; ++i) {
        if (memcmp(src + i, "vertex", 6)) continue;
        if (i && strchr("_abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789", src[i-1])) continue;
        size_t j = i + 6;
        while (j < len && strchr(" \t\r\n", src[j])) ++j;
        if (j == len || src[j] != '(') continue;
        memcpy(src + i, "airVtx", 6);
        ++count;
    }
    return count;
}
