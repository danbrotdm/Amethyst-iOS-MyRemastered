from pathlib import Path
root=Path(__file__).resolve().parents[1]
def src(name):return (root/'Natives/Drift'/name).read_text()
a=src('DriftAIViewController.m')
assert 'more.widthAnchor constraintEqualToConstant:44' in a, 'AI overflow button must be compact'
i=src('DriftInstancesViewController.m')
assert 'DriftApplyActionGlyph(self.back,@"back"' in i
assert 'play.widthAnchor constraintGreaterThanOrEqualToConstant:112' in i
assert 'playWidth.priority=UILayoutPriorityRequired-1' in i
assert 'DriftPairTrailingRows' in src('DriftLoaderPickerViewController.m')
assert 'DriftPairTrailingRows' in src('DriftAccountsViewController.m')
assert 'DriftPairTrailingRows' in src('DriftCreateInstanceViewController.m')
assert 'DriftPairTrailingRows' in src('DriftAssetDetailViewController.m')
assert 'NSLocalizedString(@"Legacy",nil)' in src('DriftCatalogViewController.m')
assert 'DriftGlyph(name,18)' in src('DriftAppearance.m')
print('Visual audit layout contract passed')
