"""Run real production UIKit shell/Home/navigation in an isolated iOS simulator.
No full Air build or data access. A missing simulator is a hard gate failure.
On macOS with Xcode 26+, run: python3 scripts/check_drift_native_visual.py OUTPUT_DIR
"""
import json,os,platform,plistlib,shutil,subprocess,sys,tempfile,time
from pathlib import Path
root=Path(__file__).resolve().parents[1]
if sys.platform!='darwin' or len(sys.argv)!=2:
    raise SystemExit('Requires macOS Xcode 26+ and a screenshot output directory')
dest=Path(sys.argv[1]).resolve();dest.mkdir(parents=True,exist_ok=True)
def run(*args,**kw):return subprocess.check_output(args,text=True,**kw).strip()
def sim(*args,**kw):return run('xcrun','simctl',*args,**kw)
info=json.loads(sim('list','-j'))
runtime=next((x['identifier'] for x in reversed(info['runtimes']) if x.get('isAvailable') and x['identifier'].startswith('com.apple.CoreSimulator.SimRuntime.iOS-') and int(x['version'].split('.')[0])>=26),None)
dtype=next((x['identifier'] for x in info['devicetypes'] if x['name']=='iPhone 16 Pro'),None)
if not runtime or not dtype: raise SystemExit('iOS 26+ iPhone 16 Pro simulator unavailable; visual gate not passed')
bundle='com.air-devs.drift-visual-test'
with tempfile.TemporaryDirectory(prefix='drift-visual-') as tmp:
    app=Path(tmp)/'DriftVisual.app';app.mkdir()
    sources=list((root/'Natives/Drift').glob('*.m'))+list((root/'tests/drift-native').glob('*.m'))
    sdk=run('xcrun','--sdk','iphonesimulator','--show-sdk-path')
    subprocess.run(['xcrun','--sdk','iphonesimulator','clang','-target',platform.machine()+'-apple-ios14.0-simulator','-isysroot',sdk,'-fobjc-arc','-fblocks','-framework','UIKit','-framework','CoreGraphics','-framework','QuartzCore','-framework','Foundation',*map(str,sources),'-o',str(app/'DriftVisual')],check=True)
    plist={'CFBundleIdentifier':bundle,'CFBundleName':'DriftVisual','CFBundleExecutable':'DriftVisual','CFBundlePackageType':'APPL','CFBundleVersion':'1','CFBundleShortVersionString':'1.0','UIDeviceFamily':[1],
           'UISupportedInterfaceOrientations':['UIInterfaceOrientationPortrait','UIInterfaceOrientationLandscapeLeft','UIInterfaceOrientationLandscapeRight'],
           'UILaunchScreen':{},'UIApplicationSceneManifest':{'UIApplicationSupportsMultipleScenes':False,'UISceneConfigurations':{'UIWindowSceneSessionRoleApplication':[{'UISceneConfigurationName':'Default Configuration','UISceneDelegateClassName':'DriftTestScene'}]}}}
    (app/'Info.plist').write_bytes(plistlib.dumps(plist))
    shutil.copytree(root/'Natives/resources/DriftIcons',app/'DriftIcons')
    shutil.copy2(root/'Natives/resources/DriftLandscape.jpg',app)
    subprocess.run(['codesign','--force','--sign','-',str(app)],check=True)
    device=sim('create','Drift verification (temporary)',dtype,runtime)
    try:
        sim('boot',device);sim('bootstatus',device,'-b');sim('install',device,str(app))
        data=Path(sim('get_app_container',device,bundle,'data'))/'Documents'
        for orientation in ['portrait','landscape-left','landscape-right']:
            for name in ('result.txt','drift.png'):(data/name).unlink(missing_ok=True)
            sim('launch','--terminate-running-process',device,bundle,env=dict(os.environ,SIMCTL_CHILD_DRIFT_TEST_ORIENTATION=orientation))
            deadline=time.monotonic()+30
            while not (data/'result.txt').exists() and time.monotonic()<deadline:time.sleep(.5)
            if not (data/'result.txt').exists():raise RuntimeError(f'{orientation}: no result from native visual host')
            result=(data/'result.txt').read_text()
            if result!='ok':raise RuntimeError(f'{orientation}: {result}')
            shutil.copy2(data/'drift.png',dest/(orientation+'.png'))
            print(f'{orientation}: native geometry, labels and screenshot captured',flush=True)
        print('Native Home/dock/rail checks passed; inspect screenshots against V12 before calling visual fidelity complete.')
    finally:
        subprocess.run(['xcrun','simctl','shutdown',device],check=False)
        subprocess.run(['xcrun','simctl','delete',device],check=False)
