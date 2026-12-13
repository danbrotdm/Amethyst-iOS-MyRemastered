from pathlib import Path
import sys
root=Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[1]
b=(root/'Natives/BackgroundManager.m').read_text()
p=(root/'Natives/PLPreferences.m').read_text()
s=(root/'Natives/SceneDelegate.m').read_text()
def section(src,start,end):
    return src.split(start,1)[-1].split(end,1)[0]
win=section(b,'- (void)applyBackgroundToWindow:', '- (void)applyBackgroundToSplitViewController:')
split=section(b,'- (void)applyBackgroundToSplitViewController:', '- (void)removeGlobalBackground')
imports=section(b,'#pragma mark - Set Background','#pragma mark - Check Background')
check={
"window ownership assigned after cleanup": win.find('[self removeGlobalBackground];',win.find('return;')) < win.find('self.currentWindow = window;') and 'self.currentWindow = window;' in win,
"split ownership assigned after cleanup": split.find('[self removeGlobalBackground];',split.find('return;')) < split.find('self.currentSplitVC = splitVC;') and 'self.currentSplitVC = splitVC;' in split,
"detached global container removed by identity": '[self.globalBackgroundContainer removeFromSuperview]' in b,
"replace only after import file succeeds": 'clearBackgroundInternal' not in imports and 'commitImportedBackground' in imports,
"unique import files and generation fence": 'NSUUID.UUID.UUIDString' in imports and 'PLBackgroundImportIsCurrent' in imports,
"only own video loops": 'playerItem != self.videoPlayer.currentItem' in b,
"manual pause survives foreground": 'PLBackgroundCanPlay' in b and 'self.videoManuallyPaused' in b,
"no synchronous defaults flushing": '[defaults synchronize]' not in b,
"same host wallpaper reused": 'PLBackgroundCanReuse' in b,
"legacy preference migration iterates populated defaults": 'NSMutableDictionary *migrated = [PLPreferences defaultPrefForGlobal:YES]' in p,
"malformed preference section replaced safely": '![pref[section] isKindOfClass:[NSDictionary class]]' in p,
"scene disconnect removes both observers": 'removeObserver:self name:AmeLauncherLanguageChangedNotification' in s,
}
for k,v in check.items():print(('PASS' if v else 'FAIL')+' '+k)
print(f'{sum(check.values())}/{len(check)} source checks')
sys.exit(not all(check.values()))
