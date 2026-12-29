#ifndef DriftImportGate_h
#define DriftImportGate_h
#include <stdbool.h>
#include <stddef.h>

// Publication is separate from transfer progress: only a verified loader,
// complete game files and unchanged target may publish an installed profile.
static inline bool DriftMayPublishImportedProfile(bool loaderOK,bool gameFilesOK,size_t failedFiles,bool sameTarget,bool cancelled){
    return loaderOK&&gameFilesOK&&failedFiles==0&&sameTarget&&!cancelled;
}
#endif
