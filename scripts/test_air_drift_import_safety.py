"""Guard the actual import write boundary; C tests cover the gate cases."""
from pathlib import Path
source=(Path(__file__).resolve().parents[1]/'Natives/ModpackImportService.m').read_text()
start=source.index('- (BOOL)importModpack:(NSDictionary *)modpackInfo\n             progress:')
end=source.index('- (void)cleanupAbortedImportWithGameDir:',start)
body=source[start:end]
existing=body[body.index('if ([fm fileExistsAtPath:gameDirAbsolute])'):body.index('NSError *dirError')]
assert 'removeItemAtPath' not in existing and 'return NO;' in existing
assert 'withIntermediateDirectories:NO' in body
assert body.index('DriftMayPublishImportedProfile')<body.index('[self createProfileForModpack:')<body.index('state:DownloadTaskStateCompleted]')
assert 'profileStoreAtStart' in body and 'gameRootAtStart' in body
assert 'loaderSuccess,versionDLOK,self.failedFiles.count+requiredSkipped' in body
assert 'missingRequiredMeta>0' in source
assert '@"required": @(DriftModpackFileRequired(fileInfo,isCurseForge))' in source
publication=source.split('- (nullable NSString *)createProfileForModpack:',1)[1].split('#pragma mark - Get Imported Modpacks',1)[0]
assert 'insertNewProfile:profile withName:profileName error:error' in publication
profiles=(Path(__file__).resolve().parents[1]/'Natives/PLProfiles.m').read_text().split('- (BOOL)insertNewProfile:',1)[1].split('- (void)saveProfile:',1)[0]
assert profiles.index('saveJSONToFile(sanitized,self.profilePath)') < profiles.index('self.profiles[name]=profile;')
assert 'if (failure) { if(error)*error=failure; return NO; }' in profiles
print('Import: existing directory protected; verification before profile publication')
