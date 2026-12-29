from pathlib import Path
root=Path(__file__).resolve().parents[1]
jar=(root/'Natives/DriftLaunchCoordinator.m').read_text()
native=(root/'Natives/DriftNativeRootViewController.m').read_text()
create=(root/'Natives/DriftLiveInstanceCreation.m').read_text()
mods=(root/'Natives/DriftLiveResources.m').read_text()
dirs=(root/'Natives/DriftLiveDirectories.m').read_text()
assert 'JVMUsedInProcess()' in jar and 'presentVerifiedJar:' in jar
assert 'listFileInfo:' in jar and 'manifest.uncompressedSize>256*1024' in jar
assert 'Execute this JAR?' in native and 'pickJar' in native
assert 'changeLoaderForProfile:' in create and 'replacement[@"lastVersionId"]=installed' in create
assert 'replaceProfileNamed:identifier expected:expected replacement:replacement' in create
assert 'oldDirectory' in create and 'Could not preserve this instance' in create
assert 'prepareChoice:choice root:root gameDirectory:temp' in create
assert 'requiredProfileIdentifier=identifier' in native and 'P7dR8mSH' in native
assert 'resolveDependenciesFromVersionDetail:v.rawDictionary' in mods
assert 'RMFileHash(temp) isEqual:newHash' in mods and 'RMFileHash(old) isEqual:currentHash' in mods
assert '.drift-backups' in mods and 'Original retained' in mods
assert 'NSFileTypeSymbolicLink' in dirs and 'rename(temp.fileSystemRepresentation,link.fileSystemRepresentation)' in dirs
assert 'rename(rollback.fileSystemRepresentation,link.fileSystemRepresentation)' in dirs and 'PLProfiles updateCurrent' in dirs
multiplayer=(root/'Natives/DriftLiveMultiplayer.m').read_text()
page=multiplayer.split('- (DriftProfileConfigViewController*)pageWithPlayer:',1)[1].split('- (void)action:',1)[0]
assert 'TerracottaManager.shared' not in page and '[TerracottaManager existingShared]' in page
assert 'm=TerracottaManager.shared' in multiplayer.split('- (void)action:',1)[1]
assert 'if(self.didReturn)self.didReturn();' in multiplayer
assert 'if(self.didReturn)self.didReturn();' in (root/'Natives/DriftLiveFeed.m').read_text()
print('Drift secondary services: guarded JAR, loader update, mod replacement and directory switch')
