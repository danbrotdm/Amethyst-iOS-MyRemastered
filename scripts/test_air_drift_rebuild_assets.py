"""Validate the approved icon artwork is packaged in the new native UI."""
import hashlib,json,struct,re
from pathlib import Path
root=Path(__file__).resolve().parents[1]
ref=root/'docs/drift/Drift-V12-Final.html'
assert hashlib.sha256(ref.read_bytes()).hexdigest()=='ed67c4e0a0a16b57385f719275761f68243dcfdf8aafd4728f4b9c28bd967ed7'
folder=root/'Natives/resources/DriftIcons'
icons=ref.read_text().split('const I={',1)[1].split('const activeIcons=',1)[0]
names=re.findall(r"\b([A-Za-z]\w*):'<",icons)+[name+'-active' for name in ('home','download','ai','instances','settings')]
overrides=json.loads(icons.split('Object.assign(I,',1)[1].split(');',1)[0])
names=list(dict.fromkeys(names+list(overrides)))
manifest=json.loads((folder/'manifest.json').read_text())
assert set(manifest)==set(names)
for name in names:
    f=folder/(name+'.png')
    payload=f.read_bytes()
    assert payload[:8]==b'\x89PNG\r\n\x1a\n'
    assert struct.unpack('>II',payload[16:24])==(72,72),name
    assert len(payload)>200
    assert hashlib.sha256(payload).hexdigest()==manifest[name],name
print(f'{len(names)} exact approved icon assets packaged and verified')
