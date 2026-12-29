"""Native root launch must retain exact instance/account identity and verified terminal state."""
from pathlib import Path
root=Path(__file__).resolve().parents[1]/'Natives'
launch=(root/'DriftLaunchCoordinator.m').read_text()
assert 'LauncherRightPanelViewController' not in launch
assert 'item.rawTask!=self.task' in launch
assert 'item.state==DownloadTaskStateCompleted' in launch
game=launch[launch.index('- (void)downloadChanged:'):launch.index('- (void)presentJITPrompt:')]
assert game.index('item.state==DownloadTaskStateCompleted') < game.index('[self invokeAfterJITEnabled:^{')
assert 'launchDownloadVerified=YES' in game and 'launchSelectionIsCurrent' in game
assert 'weak.task!=task||!weak.verified||weak.launchHandoffPending' in launch
assert '[weak launchSelectionIsCurrent]' in launch and 'UIKit_launchMinecraftSurfaceVC(window,metadata)' in launch
for key in ('launchStore','launchAccountId','launchVersionId','launchGameDirectory','launchProfileDirectory'):
    assert key in launch.split('- (BOOL)launchSelectionIsCurrent',1)[1].split('- (void)launchSelectedProfile',1)[0]
assert '[auth refreshTokenWithCallback:' in launch and 'weak.authRefreshing=NO' in launch
assert launch.index('[auth refreshTokenWithCallback:') < launch.index('[weak resolveVersionForAttempt:')
assert 'cancelAfterAuthRefresh=YES' in launch and 'if(weak.cancelAfterAuthRefresh){[weak resetLaunchAttempt];return;}' in launch
assert 'AMEJITWaitReadyVerified()' in launch and 'JIT26IsLikelyDebuggerKeepAttached()' in launch
candidate=(root/'DriftNativeRootViewController.m').read_text()
assert 'LauncherRootViewController alloc' not in candidate and 'LauncherRightPanelViewController alloc' not in candidate
assert 'DriftRouteStack alloc' in candidate and 'makeDownloadTabWithDark' in candidate and 'makeAIWithDark' in candidate and 'makeSettingsWithDark' in candidate
print('Native launch: exact task success + identity fence, actual JIT verification, single new root')
