#ifndef DRIFT_SERVER_NBT_H
#define DRIFT_SERVER_NBT_H
#include <stdint.h>
#include <stddef.h>
typedef struct {size_t countOffset, entriesStart, entriesEnd; uint32_t count;} DriftServerList;
typedef struct {size_t start,end,nameOffset,nameLength,ipOffset,ipLength;} DriftServerEntry;
// Offsets name/ip include the two-byte modified-UTF length and payload.
int DriftServerNBTList(const void*bytes,size_t length,DriftServerList*out);
int DriftServerNBTEntryAtOffset(const void*bytes,size_t length,const DriftServerList*list,size_t offset,DriftServerEntry*out);
int DriftServerNBTEntryAt(const void*bytes,size_t length,const DriftServerList*list,uint32_t index,DriftServerEntry*out);
#endif
