from pathlib import Path
import re
root = Path(__file__).resolve().parents[1] / "Natives"
def read(name):
    return (root / (name + ".m")).read_text()
cards = read("LauncherCardLayoutViewController")
for orientation, pad, icon, gap in [('Portrait',11,32,7), ('Landscape',10,30,6)]:
    height = float(re.search(r'kE1CardHeight'+orientation+r'\s*= ([\d.]+)',cards)[1])
    assert height >= 2*pad+icon+gap+18+2+14+4+44
assert 'if (cols < 1) cols = 1;' in cards and 'CGFloat btnH = 44.0;' in cards
for name in ['sidebarVersionButton','sidebarLoaderButton','sidebarSortButton','sidebarResetButton','sidebarSourceContainer']:
    assert name+'.heightAnchor constraintEqualToConstant:44]' in read('DownloadViewController')
footer = read('PLTaskProgressViewController')
assert 'actions.contentLayoutGuide' in footer and 'actions.heightAnchor constraintEqualToConstant:44' in footer
assert 'self.view.safeAreaLayoutGuide.trailingAnchor' in footer
assert 'MAX(52.0, fit.height)' in read('PLPrefTableViewController')
assert 'seg.heightAnchor    constraintGreaterThanOrEqualToConstant:44' in read('BackgroundSettingsViewController')
for name in ['kModelLabelHeight','kInputFieldHeight','kSendButtonSize']:
    assert name+' = 44.0;' in read('AI/AIInputBarView')
assert 'editButton.widthAnchor constraintEqualToConstant:44' in read('AI/AIProviderConfigViewController')
assert 'UIKeyboardWillChangeFrameNotification' in read('AI/AIViewController')
