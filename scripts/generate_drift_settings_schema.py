"""Generate descriptors from the pinned V12 route inventory and real legacy keys.
The native controller owns the presentation. The store adapter owns special actions.
"""
import json,re,subprocess,tempfile
from pathlib import Path
root=Path(__file__).resolve().parents[1]
reference=(root/'docs/drift/Drift-V12-Final.html').read_text()
source=reference[reference.index('<script>')+8:reference.rindex('</script>')]
with tempfile.TemporaryDirectory() as d:
 f=Path(d)/'schema.js';f.write_text(source+'\nconsole.log(JSON.stringify({logicalSettings,specialSettingRoutes,rootSettings,groupNames}));')
 meta=json.loads(subprocess.check_output(['node',str(f)],text=True))
inventory=json.loads((root/'docs/drift/native-rebuild-inventory.json').read_text())['settings']
routes={key:route for route,keys in meta['logicalSettings'].items() for key in keys}
assert len(routes)==sum(map(len,inventory.values()))
sections={'mirrors':'download','controls':'control','ai-settings':'ai'}
choices={
 'mod_mirror':['official','mcim'],'ui_theme':['dark','light','auto'],'glass_style':['auto','native','liquid'],
 'appicon':['AppIcon-Light','CustomIcon'],'announcement_preview_level':['full','summary','title_only'],
 **{k:['auto','official_first','mirror_first'] for k in ['fileSource','assetSearchSource','assetDownloadSource','modLoaderSource']},
 'enable_no_error':['0','1','2'],'multidraw_mode':['0','1','2'],'custom_gl_version':['0','4.0','4.1','4.2','4.3','4.4','4.5','4.6'],
 'fsr1_setting':['0','1','2','3'],'tap_click_mode':['auto','left','right'],
 'jit_enabler':['auto','stikjit','stikdebug','sidestore','stosdebug','jitstreamer','sidejitserver','altstore','sideloadly','trollstore','jailbreak','manual'],
 'safety_mode':['0','1','2']
}
labels={
 'mod_mirror':['Official source','MCIM mirror'],'ui_theme':['Dark','Light','System'],'glass_style':['Auto','Native','Liquid Glass'],
 'appicon':['Default','Custom'],'announcement_preview_level':['Detailed','Summary','Title only'],
 **{k:['Auto','Official first','Mirror first'] for k in ['fileSource','assetSearchSource','assetDownloadSource','modLoaderSource']},
 'enable_no_error':['Default','Always no error','Never'],'multidraw_mode':['Auto','Indirect','Emulated'],'custom_gl_version':['Default','OpenGL 4.0','OpenGL 4.1','OpenGL 4.2','OpenGL 4.3','OpenGL 4.4','OpenGL 4.5','OpenGL 4.6'],
 'fsr1_setting':['Off','Ultra quality','Quality','Performance'],'tap_click_mode':['Auto (by target)','Always left','Always right'],
 'jit_enabler':['Automatic','StikJIT','StikDebug','SideStore','StosDebug','JITStreamer','SideJITServer','AltStore','Sideloadly','TrollStore','Jailbreak','Manual'],
 'safety_mode':['Safe (read-only)','Ask before changes','Auto-approve']
}
bounds={'resolution':[25,150],'max_glsl_cache_size':[0,256],'press_duration':[100,1000],'tap_click_duration':[100,1000],'tap_click_move':[2,40],'button_scale':[50,500],'mouse_scale':[25,300],'mouse_speed':[25,300],'gyroscope_sensitivity':[50,300],'allocated_memory':[250,250]}
types={'typeSwitch':'switch','typeSlider':'slider','typePickField':'picker','typeTextField':'text','typeChildPane':'route','typeButton':'route'}
fields=[]
for raw_section,rows in inventory.items():
 for row in rows:
  key=row['key'];section=sections.get(raw_section,raw_section)
  kind=types[row['type']]
  # Text editor uses the exact stored value instead of opening an old page.
  dest=meta['specialSettingRoutes'].get(key,key if kind=='route' else '')
  f={'id':f'{section}.{key}','key':key,'title':row['label'],'route':routes[key],'kind':kind}
  # The new persistent dock/rail has no hidden legacy sidebar. The two
  # legacy app-icon controls are one real native system-icon selection page.
  if key=='appicon':f.update(kind='route',title='App icon',destination='app-icon')
  if key in ('hidden_sidebar','custom_appicon'):f['legacyHidden']=1
  if dest and key!='appicon':f['destination']=dest
  if key in choices and key!='appicon':f['options']=choices[key];f['labels']=labels[key]
  if key in bounds:f['min'],f['max']=bounds[key]
  fields.append(f)
directory=[{'route':route,'title':meta['groupNames'][name][0],'subtitle':meta['groupNames'][name][1],'icon':meta['groupNames'][name][2]} for route,name in meta['rootSettings']]
children={
 'settings-general':[('appearance','Theme & Liquid Glass','System appearance and color palette','palette')],
 'settings-video':[('settings-mobileglues','MobileGlues','Advanced renderer options','sliders')],
 'settings-controls':[('controls-touch','Touch controls','Layout, gestures and visibility','controller'),('controls-gamepad','Gamepad','Controller configuration','controller'),('controls-mouse','Mouse & trackpad','Pointer and tap behavior','monitor'),('controls-keyboard','Keyboard gestures','Keyboard shortcut gestures','terminal'),('controls-gyro','Gyroscope','Motion input','sliders')]
}
child={k:[{'route':r,'title':t,'subtitle':s,'icon':i} for r,t,s,i in v] for k,v in children.items()}
def objc(x):
 if isinstance(x,str): return '@'+json.dumps(x,ensure_ascii=False)
 if isinstance(x,int): return f'@({x})'
 if isinstance(x,list):return '@['+', '.join(map(objc,x))+']'
 if isinstance(x,dict):return '@{'+', '.join(objc(k)+':'+objc(v) for k,v in x.items())+'}'
 raise TypeError(x)
output='''// Generated by scripts/generate_drift_settings_schema.py from approved inventory.
#import "DriftSettingsSchema.h"
NSArray<NSDictionary *> *DriftSettingsDirectory(void){return @[
'''+',\n'.join('    '+objc(d) for d in directory)+'''\n];}
NSArray<NSDictionary *> *DriftSettingsFields(void){return @[
'''+',\n'.join('    '+objc(f) for f in fields)+'''\n];}
NSArray<NSDictionary *> *DriftSettingsChildRoutes(NSString *route){
    NSDictionary *children='''+objc(child)+''';return children[route]?:@[];
}
NSDictionary *DriftSettingsRoute(NSString *route){
    for(NSDictionary *r in DriftSettingsDirectory()){if([r[@"route"] isEqual:route])return r;
        for(NSDictionary *child in DriftSettingsChildRoutes(r[@"route"]))if([child[@"route"] isEqual:route])return child;}
    return nil;
}
'''
(root/'Natives/Drift/DriftSettingsSchema.m').write_text(output)
