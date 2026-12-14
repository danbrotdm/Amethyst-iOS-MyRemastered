#pragma once
#include <stdbool.h>
#include <string.h>
#include <stdlib.h>

// Pre-classic, Classic, Indev, Infdev, Alpha and Beta launcher IDs.
static inline bool airEarlyId(const char *idStr) {
    if (!idStr) return false;
    const char *p = idStr;
    if (!strncmp(p,"rd-",3)) p += 3;
    else if (!strncmp(p,"inf-",4) || !strncmp(p,"in-",3)) p = strchr(p,'-') + 1;
    else if (!strncmp(p,"c0.",3) || !strncmp(p,"a1.",3) || !strncmp(p,"b1.",3)) p += 3;
    else return false;
    if (*p < '0' || *p > '9') return false;
    return strspn(p,"0123456789._-abcde") == strlen(p);
}

static inline bool airLegacyAuto(const char *v, int minimum, int preferred,
                                 bool inherited, bool vanillaMain) {
    if (!v || minimum > 8 || preferred > 0 || inherited || !vanillaMain) return false;
    if (airEarlyId(v)) return true;
    if (strncmp(v,"1.",2) || v[2] < '0' || v[2] > '9') return false;
    char *end;
    if (strtol(v+2,&end,10) > 16) return false;
    if (*end == '.') {
        ++end;
        if (*end < '0' || *end > '9') return false;
        if (strtol(end,&end,10) > 99) return false;
    }
    return !*end;
}
