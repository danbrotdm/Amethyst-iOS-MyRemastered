from pathlib import Path
root=Path(__file__).resolve().parents[1]
source=(root/'Natives/DriftLiveSpecialSettings.m').read_text()
feed=(root/'Natives/DriftLiveFeed.m').read_text()
native=(root/'Natives/DriftNativeRootViewController.m').read_text()
assert 'secureTextEntry=YES' in source
assert 'completionHandler(nil)' in source and 'https://api.curseforge.com/v1/' in source
assert 'if(key.length)' in source and 'setCurseForgeAPIKey:nil' in source
assert 'AmeLauncherSetPreferredLanguageOverride' in source
assert 'willPerformHTTPRedirection' in source and 'ephemeralSessionConfiguration' in source
assert 'self.mediaToken=NSUUID.UUID.UUIDString' in source
assert 'setVideoBackgroundWithURL' in source and 'asset.playable' in source
assert 'AmeLauncherAvailableLanguageCodes' in source and 'AiSettings.sharedSettings.systemPrompt' in source
assert 'DriftConfigurePalette' in native and 'rebuildAppearance' in native
assert 'MinecraftNewsService.sharedService' in feed and 'AnnouncementService.sharedService' in feed
assert '[MinecraftNewsService isSafeNewsLink:' in feed
print('Drift special settings and feed: real service bindings, credential fence and native theme refresh')
