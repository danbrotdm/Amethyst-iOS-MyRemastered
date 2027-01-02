from pathlib import Path
import json
r=Path(__file__).resolve().parents[1]
d=r/'Natives/resources/controlmap'
templates={name:json.loads((d/f'air-{name}.json').read_text()) for name in ['minimal','classic','combat','builder','controller']}
def keys(m):
 return [k for x in m['mControlDataList'] for k in x['keycodes'] if k]
assert set(keys(templates['minimal'])) >= {32,340,341,-3,-4}
assert len(templates['minimal']['mJoystickDataList'])==1
assert set(keys(templates['classic'])) >= {87,65,83,68}
assert not templates['classic']['mJoystickDataList']
assert templates['builder']['mDrawerDataList']
assert not any(templates['controller'][g] for g in ('mControlDataList','mJoystickDataList','mDrawerDataList'))
for n,m in templates.items():
 assert m['version']==7 and m['scaledAt']==100
 for b in m['mControlDataList']:
  assert len(b['keycodes'])==4 and b['width']>=44 and b['height']>=44
  assert b['dynamicX'] and b['dynamicY'] and 0<=b['opacity']<=1
print('Five compatible, distinct touch presets including blank controller mode.')
