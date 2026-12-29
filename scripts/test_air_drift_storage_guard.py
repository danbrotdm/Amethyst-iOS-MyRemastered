"""Source-level regression guard; real archive IO needs the native SDK."""
from pathlib import Path
root=Path(__file__).resolve().parents[1]
export=(root/'Natives/ModpackExportService.m').read_text()
storage=(root/'Natives/DriftLiveInstanceStorage.m').read_text()
native=(root/'Natives/DriftNativeRootViewController.m').read_text()
assert 'NSHomeDirectory()' not in export, 'export must not use unrelated home directory'
assert 'launcher_profiles.json' not in export, 'game options must not export other profiles'
assert 'fileOptions & ModpackExportFileMods' in export
assert '[archive writeData:data filePath:' in export
assert 'error:error])return NO' in export
assert 'stringByResolvingSymlinksInPath' in export
assert 'return ![self checkCancelledWithError:error]' in export
assert '@"saves":@"0"' in storage and '@"servers":@"0"' in storage
assert 'service.cancelled&&[self current]' in storage
assert 'StorageSameFile' in storage and 'confirmDelete:' in storage
assert 'initForExportingURLs:@[url] asCopy:YES' in storage
assert 'pageForProfile:identifier export:' in native
print('Drift storage guards: exact target, private defaults, no false export success')
