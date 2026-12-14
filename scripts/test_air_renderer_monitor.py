from pathlib import Path
native = Path(__file__).resolve().parents[1] / "Natives"
source = (native / "JavaLauncher.m").read_text()
main = (native / "main.m").read_text()
assert main.count("airObserveStartupBytes(buf, (size_t)rsize);") == 1
game = source.split("int launchJVM(", 1)[1].split("return pJLI_Launch(", 1)[0]
assert game.index('isEqualToString:@"auto"] && versionId.length && airClassicGL') < game.index('airPickGL(') < game.index('init_loadMobileGluesConfig(effectiveRenderer)')
assert 'selectedProfileName' in game and 'versionId, base' in game
assert 'if (!launchJar && [rendererPreference isEqualToString:@"auto"])' in game
assert game.count('__atomic_store_n(&airWatchingGL, true') == 1
probe = source.split("void airObserveStartupBytes",2)[-1].split("int launchJVM(",1)[0]
assert 'airFailureMask(prior)' in probe and 'setInteger:-failed' in probe
assert 'setInteger:airCurrentGL' in probe
assert 'pJLI_Launch(' not in probe and 'setPrefObject(' not in probe
