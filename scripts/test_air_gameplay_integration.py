from pathlib import Path
root=Path(__file__).resolve().parents[1]
surface=(root/'Natives/SurfaceViewController.m').read_text()
prefs=(root/'Natives/PLPreferences.m').read_text()
assert '@"game_window_adaptive": @YES' in prefs, 'Adaptive game window preference missing'
assert 'DriftMakeGameGeometry(' in surface, 'Actual game surface must use the geometry helper'
assert 'self.surfaceView.frame = self.surfaceView.superview.bounds' in surface, 'Surface dimensions must use parent-local bounds, not inset frame'
assert 'gameInputView' in surface and 'locationInView:self.rootView' not in surface, 'All input paths must use one game-local coordinate space'
assert 'CGRectIntersection' in surface, 'Respect custom safe area without placing controls outside viewport'
assert 'self.airAdaptiveWindow = getPrefBool(@"video.game_window_adaptive")' in surface, 'Mode must be latched before launch'
print('Gameplay integration: viewport preference, actual render and touch coordinates, safe controls')
overlay=(root/'Natives/GameMenuOverlayView.m').read_text()
navigation=(root/'Natives/SurfaceViewController+Navigation.m').read_text()
assert 'applyGameGeometry:' in overlay and 'utilityButtons' in overlay, 'Camera rail utilities missing'
assert 'AmeFocuslessButton' in overlay and 'return nil;' in overlay, 'Keep hardware focus and pass-through'
assert 'DriftGameQuickMenuView' in navigation and 'actionWindowMode' in navigation, 'Native quick actions and adaptive/immersive selector missing'
assert 'actionForceClose' in navigation and 'UIAlertActionStyleDestructive' in navigation, 'Keep force-close confirmation'
print('Gameplay menu: native quick actions, safe rail and preserved destructive confirmation')

# Simulator fixture compiles Drift/*.m; the product CMake list is explicit.
cmake=(root/'Natives/CMakeLists.txt').read_text()
for unit in ('DriftControlsLibraryViewController.m','DriftGameQuickMenuView.m'):
    assert f'Drift/{unit}' in cmake, f'{unit} must be linked into the actual iOS app'
print('Gameplay native link registration passed')
