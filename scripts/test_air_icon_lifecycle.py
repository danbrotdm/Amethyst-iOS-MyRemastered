from pathlib import Path
import sys
root = Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[1]
icon = (root/'Natives/IconLoader.m').read_text()
vc = (root/'Natives/DownloadViewController.m').read_text()
load = vc.split('- (void)loadIconFromURL:')[1].split('/// 配置标签')[0]
assert load.index('cancelLoadingForImageView:self.iconView') < load.index('if (![iconUrl')
assert load.index('self.currentIconURL = nil') < load.index('if (![iconUrl')
assert 'UISceneWillEnterForegroundNotification' in icon
assert 'UISceneDidEnterBackgroundNotification' in icon
assert 'UIApplication.sharedApplication.connectedScenes' in icon
assert 'UISceneDidActivateNotification' in vc
assert 'notification.object != windowScene' in vc
print("Icon lifecycle source guards passed")
