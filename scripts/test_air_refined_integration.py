"""Static wiring guards (not a native UIKit runtime test)."""
from pathlib import Path
import sys
root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1]
def src(name): return (root / "Natives" / name).read_text()
shell = src("AmeRootTabController.m")
scene = src("SceneDelegate.m")
home_root = src("LauncherRootViewController.m")
home = src("LauncherNewsViewController.m")
panel = src("LauncherRightPanelViewController.m")
hook = src("UIKit+hook.m")
geometry = src("PLAirLayoutPolicy.h")
assert 'setTabBarHidden:animated:' in shell and 'instancesRespondToSelector' in shell
assert 'self.tabBar.hidden' not in shell
assert 'fixedCoordinateSpace' in shell and 'toCoordinateSpace:self.view' in shell
assert 'PLAirNotchSideFromFixedSpace(top.x, bottom.x, width)' in shell
assert 'self.view.safeAreaInsets' in shell
assert 'didUpdateCoordinateSpace:' in scene
assert 'self.window.rootViewController=[[DriftNativeRootViewController alloc] init];' in scene
assert '[[PLAirRefinedController alloc]' not in scene
assert '[[LauncherRootViewController alloc]' not in scene
assert '[[LauncherCardLayoutViewController alloc]' not in scene
bridge=src("ios_uikit_bridge.m")
assert 'if ([tmpRootVC isKindOfClass:DriftNativeRootViewController.class])' in bridge
assert '[[LauncherSplitViewController alloc]' not in bridge
assert '[[SurfaceViewController alloc] initWithMetadata:metadata]' in bridge
assert 'AmeGameLandscapeLockEnter();' in bridge and 'AmeGameLandscapeLockExit();' in bridge
assert shell.index('sharedRightPanelController = _launchPanel') < shell.index('_tabs = [AmeRootTabController tabControllerWithHomeViewController:home]')
assert 'if (self.sharedRightPanelController)' in home_root
assert 'AmeHomeSwitchToTab(self, 0, NO);' in home_root
assert shell.count('[[LauncherRightPanelViewController alloc] init]') == 1
for child in ('self.tabs','self.launchPanel'):
    assert f'[self addChildViewController:{child}]' in shell
    assert f'[{child} didMoveToParentViewController:self]' in shell
assert 'self.tabs.selectedIndex = index' in shell and 'setSelectedIndex:' in shell
assert 'ShowHomePage' in shell
assert 'UIAccessibilityTraitSelected' in shell
assert 'self.railButtons[i].frame = CGRectMake' in shell and 'g.railWidth - 8, buttonHeight' in shell and 'MAX(44, MIN(60, slot - 2))' in shell
assert '[self.tabs setRefinedLayoutActive:NO]' in shell
assert '[self.launchPanel setRefinedPanelVisible:NO]' in shell
assert shell.index('self.launchPanel.view.frame = self.panelContainer.bounds;', shell.index('- (void)viewWillLayoutSubviews')) < shell.index('[self.launchPanel setRefinedPanelVisible:YES]')
assert 'self.norightLaunchCapsule.hidden = refined' in home
assert 'self.norightJITPill.hidden = refined || self.homeEditing' in home
assert 'self.headerActionRow.hidden = refined || self.homeEditing' in home
assert 'if (refined) twoRows = YES;' in home
assert '[self hasRefinedLaunchPanel] ? 0 : kNoRightCapsuleHeight + 10.0' in home
assert 'PLAirRefinedLayoutDidChangeNotification' in home
assert '((PLAirRefinedController *)host).tabs' in panel
assert '((PLAirRefinedController *)current).tabs' in hook
assert 'if (!self.refinedLauncherPanel || self.refinedPanelVisible)' in panel
assert 'self.downloadCenterButton.hidden = !self.refinedLauncherPanel' in panel
assert 'self.launchHeightConstraint.constant = 44' in panel
assert 'self.refinedLauncherPanel ? 44' in panel
assert 'UIApplicationDidBecomeActiveNotification' in panel
visibility = panel[panel.index('- (void)setRefinedPanelVisible:'):panel.index('#pragma mark', panel.index('- (void)setRefinedPanelVisible:'))]
assert 'deactivateConstraints' in visibility and 'activateConstraints' in visibility
assert '.hidden =' not in visibility
assert 'sa.left + edge' in geometry
assert 'width - sa.left - sa.right - 2 * edge' in geometry
prefs = src("PLPrefTableViewController.m")
assert 'PLAirPickDisplayValue(value, item)' in prefs
assert '[selectedValue isEqual:value]' in prefs
assert '[selectedValue isEqual:pickKeys[i]]' in prefs
assert 'MIN(pickKeys.count, pickList.count)' in prefs
assert 'UIView *anchor = cell ?: self.tableView;' in prefs
assert 'refinedLaunchPanelVisible' in shell and 'refinedLaunchPanelVisible' in home
assert 'layoutForTabIndex:self.tabs.selectedIndex' in shell and 'notch, 0)' in shell
assert shell.index('[self.refinedHost layoutForTabIndex:selectedIndex]') < shell.index('[super setSelectedIndex:selectedIndex]')
assert 'configurationWithPointSize:18' in shell
assert 'self.refinedLauncherPanel ? self.executeJarBtn.topAnchor' in panel
assert 'self.refinedLauncherPanel ? self.manageVersionBtn.topAnchor' in panel
# The material may unmask its host; it must not own the content clip.
for container in ("rail", "center", "panelContainer"):
    assert f"PLAirInstallGlassBacking(self.{container})" in shell
assert "@[self.railBacking, self.centerBacking, self.panelBacking]" in shell
assert "surface.layer.cornerCurve = kCACornerCurveContinuous" in shell
assert "surface.clipsToBounds = YES" in shell
assert "self.center.layer.cornerRadius = 0" not in shell
assert "self.center.clipsToBounds = NO" not in shell
background = src("BackgroundManager.m")
assert "blurView.layer.cornerCurve = view.layer.cornerCurve" in background
assert "blurView.layer.maskedCorners = view.layer.maskedCorners" in background
print("Refined containment, state, safe area and touch sizing source guards passed")
