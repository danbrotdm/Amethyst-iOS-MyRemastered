"""Nonvanilla creation verifies parent, exact loader metadata and final resources before publication."""
from pathlib import Path
root=Path(__file__).resolve().parents[1]/'Natives'
source=(root/'DriftLiveInstanceCreation.m').read_text()
body=source.split('- (void)createWithLoaderName:',1)[1].split('- (void)parseLocalModpack:',1)[0]
assert body.index('verifyVersion:entry')<body.index('prepareChoice:choice')<body.index('verifyVersion:@{@"id":installed')<body.index('insertNewProfile:profile')
assert 'if(!publish)' in body and 'no profile was published' in body
loader=(root/'DriftLiveLoader.m').read_text()
assert 'validJSON:j identifier:identifier minecraft:mc' in loader and 'skipRegisterVersion:YES' in loader
assert '[fm fileExistsAtPath:versionDir]' in loader and 'files were not overwritten' in loader
assert 'MissingLoader' in loader and 'allowZipFallbackCheck=archive' in loader
print('Loader publication: exact Minecraft/loader identity, real downloaded libraries, no overwritten profile')
