#ifndef DRIFT_RUNTIME_ARCHIVE_H
#define DRIFT_RUNTIME_ARCHIVE_H
#include <stddef.h>
#include <stdint.h>
// The caller supplies a freshly created private staging directory. Nothing is
// published or extracted into an installed runtime. read must return exact bytes.
typedef int (*DriftTarRead)(void *context, void *buffer, size_t length);
typedef int (*DriftTarCancelled)(void *context);
int DriftExtractRuntimeTar(const char *stagingPath, DriftTarRead read, DriftTarCancelled cancelled, void *context, uint64_t maxBytes, char *error, size_t errorSize);
#endif
