"""Validate the approved icon artwork is packaged in the new native UI."""
import hashlib,json,struct,re
from pathlib import Path
root=Path(__file__).resolve().parents[1]
ref=root/'docs/drift/Drift-V12-Final.html'
assert hashlib.sha256(ref.read_bytes()).hexdigest()=='bc4c0c227a2e8f09ab0ea23be19a92e7bfc4b9e64232c26e157113fa85de1e6c'
folder=root/'Natives/resources/DriftIcons'
icons=ref.read_text().split('const I={',1)[1].split('const activeIcons=',1)[0]
names=re.findall(r"\b([A-Za-z]\w*):'<",icons)+[name+'-active' for name in ('home','download','ai','instances','settings')]
assert len(names)==len(set(names))
manifest=json.loads((folder/'manifest.json').read_text())
assert set(manifest)==set(names)
for name in names:
    f=folder/(name+'.png')
    payload=f.read_bytes()
    assert payload[:8]==b'\x89PNG\r\n\x1a\n'
    assert struct.unpack('>II',payload[16:24])==(72,72),name
    assert len(payload)>200
    assert hashlib.sha256(payload).hexdigest()==manifest[name],name
print(f'{len(names)} exact V12 icon assets packaged and verified')
