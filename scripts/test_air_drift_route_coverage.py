"""Verify source audit accounts for every pinned route and preference.
This is coverage bookkeeping, not a claim of runtime verification."""
import json,re
from pathlib import Path
root=Path(__file__).resolve().parents[1]
a=json.loads((root/'docs/drift/native-rebuild-inventory.json').read_text())
b=json.loads((root/'docs/drift/native-route-coverage.json').read_text())
assert len(a['routes'])==len(b['routes'])==114
assert {r['id'] for r in a['routes']}=={r['id'] for r in b['routes']}
assert b['settings']['count']==sum(map(len,a['settings'].values()))==96
assert all((root/p).exists() for r in b['routes'] for p in r['source'])
schema=(root/b['settings']['schema']).read_text()
assert len(set(re.findall(r'@"id":@"([^"]+)"',schema)))==96
scene=(root/'Natives/SceneDelegate.m').read_text()
for old in ('[[LauncherRootViewController alloc]','[[LauncherCardLayoutViewController alloc]','[[PLAirRefinedController alloc]','[[VersionIsolationWizardViewController alloc]'):
    assert old not in scene
assert 'self.window.rootViewController=[[DriftNativeRootViewController alloc] init]' in scene
print('Source route audit: 114 routes, 96 preferences; native launch root, preserved game runtime. Device results separate.')
