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
# Avatar transport moved from IconLoader to AvatarManager. Test the new
# transport and both callers rather than requiring dead integration code.
avatar = src("AvatarManager.m")
home = src("LauncherNewsViewController.m")
for caller in (panel, home):
    assert 'BaseAuthenticator.current.authData' not in caller
    assert 'BaseAuthenticator *currentAuth = BaseAuthenticator.current;' in caller
    assert 'loadArtworkForAccount:' in caller
    assert '++self.artworkRequest' in caller
    assert 'dataWithContentsOfURL:' not in caller[caller.index('loadArtworkForAccount:'):].split('}];', 1)[0]
assert 'self.avatarImageView.image = placeholder;' in panel
assert 'weakSelf.artworkRequest == request && image' in panel
assert 'owner.artworkRequest != request' in home
assert 'includeBody:YES' in home and 'includeBody:NO' in panel
assert 'request.HTTPShouldHandleCookies = NO' in avatar
assert 'request.timeoutInterval = 8' in avatar
assert 'status == 200' in avatar and 'bytes.length <= 4194304' in avatar
assert 'response.URL.scheme.lowercaseString isEqual:@"https"' in avatar
assert 'ephemeralSessionConfiguration' in avatar and 'diskCapacity:0' in avatar
assert 'config.URLCredentialStorage = nil' in avatar and 'config.HTTPCookieStorage = nil' in avatar
assert 'config.timeoutIntervalForResource = 12' in avatar
assert 'AirLoadProfileSkin(account, done);' in avatar
assert 'url.scheme.lowercaseString isEqual:@"https"' in avatar
assert 'textures.minecraft.net' in avatar and 'sessionserver.mojang.com/session/minecraft/profile/' in avatar
assert 'uuid.length != 32' in avatar
assert 'dispatch_async(dispatch_get_main_queue(), ^{ completion(avatar, body); });' in avatar
snapshot = avatar[avatar.index('NSDictionary *account = @{'):avatar.index('NSString *key =', avatar.index('NSDictionary *account = @{'))]
assert all(key in snapshot for key in ('profileId', 'uuid', 'activeSkinURL'))
assert not any(key in snapshot.lower() for key in ('token', 'password', 'credential'))
assert 'AirCatalogProgressContext' not in catalog and 'item.rawTask != self.downloadTask' in catalog
assert 'succeeded = item.state == DownloadTaskStateCompleted' in catalog
downloader = src("MinecraftResourceDownloadTask.m")
hash_check = downloader[downloader.index('- (BOOL)checkSHAIgnorePref:'):downloader.index('- (BOOL)checkSHA:', downloader.index('- (BOOL)checkSHAIgnorePref:'))]
assert 'readDataOfLength:256 * 1024' in hash_check and 'CC_SHA1_Update' in hash_check
assert '@autoreleasepool' in hash_check and 'NSFileTypeRegular' in hash_check
assert '[attributes fileSize] > 0' in hash_check and 'caseInsensitiveCompare:localSHA' in hash_check
print('Avatar binding, manager-owned terminal state and bounded file verification guards passed')

launcher = src("JavaLauncher.m")
assert 'NSFileManager *fm =' not in launcher, 'fm is a preprocessor macro, not a valid local variable name'
