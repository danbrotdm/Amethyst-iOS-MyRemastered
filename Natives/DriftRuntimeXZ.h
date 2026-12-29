#ifndef DRIFT_RUNTIME_XZ_H
#define DRIFT_RUNTIME_XZ_H
#include <stdint.h>
#include <stddef.h>
typedef void (*DriftRuntimeProgress)(void *context, uint64_t compressedBytes);
typedef int (*DriftRuntimeCancel)(void *context);
int DriftExtractRuntimeXZ(const char *source,const char *staging,uint64_t maxBytes,DriftRuntimeProgress progress,DriftRuntimeCancel cancel,void *context,char *error,size_t errorSize);
#endif
