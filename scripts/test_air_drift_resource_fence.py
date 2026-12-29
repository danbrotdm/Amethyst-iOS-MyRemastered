"""Native manager never accepts a fallback shared directory for an isolated instance."""
from pathlib import Path
src=(Path(__file__).resolve().parents[1]/'Natives/DriftLiveResources.m').read_text()
assert 'amePCLVersionGameDirAbsolute' in src and 'self.storePath isEqual:store.profilePath' in src
assert 'scanModsForProfile:' not in src and 'scanWorldsForProfile:' not in src
assert '[[self identity:path] isEqual:self.attributes[identifier]]' in src
assert '[path isEqual:path.stringByResolvingSymlinksInPath]' in src
assert '[self verifiedPath:identifier]' in src and '![fm fileExistsAtPath:dest]' in src
print('Native resources: exact store, game directory, file identity and no shared-directory fallback')
