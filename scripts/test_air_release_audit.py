"""Source regressions for launch ownership, download completion and navigation."""
from pathlib import Path
import sys
root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]
def src(name): return (root / "Natives" / name).read_text()
panel = src("LauncherRightPanelViewController.m")
assert 'ProgressObserverContext' not in panel, 'Launch panel must not independently observe mutable download progress'
assert 'item.rawTask != self.task' in panel
assert 'item.state == DownloadTaskStateCompleted' in panel
assert panel.index('self.launchDownloadVerified = YES;') < panel.index('[self continueVerifiedLaunch];')
reset = panel[panel.index('- (void)resetLaunchAttempt {'):panel.index('- (void)startDownloadWithVersion:')]
assert reset.index('self.task = nil;') < reset.index('[self setInteractionEnabled:YES];')
assert 'self.launchPreparing || self.task' in panel
assert 'self.task != task' in panel and '[self launchSelectionIsCurrent]' in panel
assert 'if (![self ownedLauncherWindow]) return;' in panel
retry = panel[panel.index('- (void)jit_showTimeoutRetryAlert:'):panel.index('- (void)showAlert:', panel.index('- (void)jit_showTimeoutRetryAlert:'))]
assert '[self resetLaunchAttempt]' in retry
progress = src("PLTaskProgressViewController.m")
assert '[strongSelf.taskId isEqualToString:scheduledTaskId]' in progress
assert '!strongSelf.presentedViewController' in progress
bridge = src("ios_uikit_bridge.m")
assert 'if (![window.rootViewController isKindOfClass:SurfaceViewController.class])' in bridge
catalog = src("DownloadViewController.m")
assert 'if (self.vanillaPreinstallCompletion || self.vanillaPreinstallTask || self.downloadTask)' in catalog
assert 'if (self.navigationController.topViewController != self) return;' in catalog
assert 'if (self.vanillaPreinstallCompletion || self.vanillaPreinstallTask)' in catalog
print('Launch ownership, verified completion, navigation, and concurrent installation guards passed')
assert 'IconLoaderOptionsNoMirror | IconLoaderOptionsMemoryCacheOnly' in panel
assert 'dataWithContentsOfURL:[NSURL URLWithString:avatarURL]' not in panel
assert '[IconLoader cancelLoadingForImageView:self.avatarImageView]' in panel
assert 'AirCatalogProgressContext' not in catalog and 'item.rawTask != self.downloadTask' in catalog
assert 'succeeded = item.state == DownloadTaskStateCompleted' in catalog
downloader = src("MinecraftResourceDownloadTask.m")
hash_check = downloader[downloader.index('- (BOOL)checkSHAIgnorePref:'):downloader.index('- (BOOL)checkSHA:', downloader.index('- (BOOL)checkSHAIgnorePref:'))]
assert 'readDataOfLength:256 * 1024' in hash_check and 'CC_SHA1_Update' in hash_check
assert '@autoreleasepool' in hash_check and 'NSFileTypeRegular' in hash_check
assert '[attributes fileSize] > 0' in hash_check and 'caseInsensitiveCompare:localSHA' in hash_check
print('Avatar binding, manager-owned terminal state and bounded file verification guards passed')
