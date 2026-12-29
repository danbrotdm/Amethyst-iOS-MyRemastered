"""Every V12 setting has one exact legacy store key and logical destination."""
import json,re
from pathlib import Path
root=Path(__file__).resolve().parents[1]
inventory=json.loads((root/'docs/drift/native-rebuild-inventory.json').read_text())['settings']
source=(root/'Natives/Drift/DriftSettingsSchema.m').read_text()
sections={'mirrors':'download','controls':'control','ai-settings':'ai'}
expected={f'{sections.get(section,section)}.{row["key"]}' for section,rows in inventory.items() for row in rows}
found=re.findall(r'@"id":@"([^"]+)"',source)
assert len(found)==96==len(set(found))
assert set(found)==expected
assert '@"id":@"java.allocated_memory"' in source and '@"min":@(250)' in source
assert '@"id":@"general.ui_theme"' in source and '@"options":@[@"dark", @"light", @"auto"]' in source
assert '@"id":@"video.renderer"' in source
print('Settings schema: all 96 actual preference identities represented')
