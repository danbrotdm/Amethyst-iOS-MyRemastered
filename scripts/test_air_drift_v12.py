"""Drift source integration contracts; runtime UIKit verification remains separate."""
from pathlib import Path
root = Path(__file__).resolve().parents[1]
native = root / 'Natives'
home = (native / 'LauncherNewsViewController.m').read_text()
shell = (native / 'AmeRootTabController.m').read_text()
catalog = (native / 'DownloadViewController.m').read_text()
accounts = (native / 'AccountListViewController.m').read_text()
assert '[self setupDriftHome]' in home
assert 'driftColumns.axis' in home and 'driftLaunchStack' in home
assert 'driftRecentProfiles' in home and 'SelectedProfileChanged' in home
assert 'norightPostAction:@"launch"' in home and 'norightPostAction:@"versionPicker"' in home
assert 'norightPostAction:@"accountManager"' in home
assert 'self.driftPlayButton.enabled = launchEnabled.boolValue' in home
assert 'self.topbarDownloadCenterPill.hidden = YES' in home
load = home[home.index('- (void)viewDidLoad {',home.index('@implementation LauncherNewsViewController')):home.index('#pragma mark - ★ [NORIGHT]',home.index('@implementation LauncherNewsViewController'))]
assert '[self setupHeader]' not in load and '[self setupCollectionView]' not in load
assert 'driftWidgetsTapped' not in home and 'homeEditPersistLayout' in home
assert 'notch, 0)' in shell and 'caption.text = button.accessibilityLabel' in shell
assert (native / 'resources/DriftLandscape.jpg').stat().st_size > 1000
assert 'driftDownloadCenterButton' in catalog and 'norightPostAction:@"downloadCenter"' in catalog
assert 'self.driftAccountAddItem' in accounts and 'self.tableView.tableFooterView' in accounts
# A Drift-only layout must not repeatedly run inactive legacy constraints;
# the previous guard returned before updating lastHeaderSafeWidth.
layout = home[home.index('- (void)viewDidLayoutSubviews {', home.index('@implementation LauncherNewsViewController')):home.index('- (void)applyHomeSafeAreaInsets {', home.index('@implementation LauncherNewsViewController'))]
assert 'if (self.driftSurface) {' in layout and '[self driftUpdateLayout];\n        return;' in layout
# Preserve the actual artwork's colours and keep a long user-defined name readable.
assert '[avatar imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal]' in home
assert 'self.driftProfileButton.titleLabel.adjustsFontSizeToFitWidth = YES' in home
assert 'row.titleLabel.adjustsFontSizeToFitWidth = YES' in home
# A malformed/unselected segment must not lead to an out-of-range UIKit lookup.
assert 'filterIndex < self.versionFilterSegment.numberOfSegments' in catalog

assert "scripts/check_drift_native_syntax.py" in (root / "scripts/run_air_preflight.py").read_text()
print("Drift native source integration guards passed")
