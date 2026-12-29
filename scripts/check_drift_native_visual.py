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
    sources=list((root/'Natives/Drift').glob('*.m'))+list((root/'tests/drift-native').glob('*.m'))+[root/'Natives/PLProfiles.m']
    sdk=run('xcrun','--sdk','iphonesimulator','--show-sdk-path')
    subprocess.run(['xcrun','--sdk','iphonesimulator','clang','-target',platform.machine()+'-apple-ios14.0-simulator','-isysroot',sdk,'-fobjc-arc','-fblocks','-framework','UIKit','-framework','CoreGraphics','-framework','QuartzCore','-framework','Foundation',*map(str,sources),'-o',str(app/'DriftVisual')],check=True)
    subprocess.run(['xcrun','--sdk','iphonesimulator','clang','-target',platform.machine()+'-apple-ios14.0-simulator','-isysroot',sdk,'-fobjc-arc','-fblocks','-fsyntax-only',str(root/'Natives/DriftLiveDownloadCenterViewController.m')],check=True)
    subprocess.run(['xcrun','--sdk','iphonesimulator','clang','-target',platform.machine()+'-apple-ios14.0-simulator','-isysroot',sdk,'-fobjc-arc','-fblocks','-fsyntax-only',str(root/'Natives/DriftLiveProfileLibrary.m')],check=True)
    subprocess.run(['xcrun','--sdk','iphonesimulator','clang','-target',platform.machine()+'-apple-ios14.0-simulator','-isysroot',sdk,'-fobjc-arc','-fblocks','-I',str(root/'Natives'),'-I',str(root/'Natives/external/UnzipKit'),'-fsyntax-only',str(root/'Natives/DriftLiveCatalog.m')],check=True)
    subprocess.run(['xcrun','--sdk','iphonesimulator','clang','-target',platform.machine()+'-apple-ios14.0-simulator','-isysroot',sdk,'-fobjc-arc','-fblocks','-I',str(root/'Natives'),'-I',str(root/'Natives/external/UnzipKit'),'-fsyntax-only',str(root/'Natives/DriftLiveAssetInstaller.m')],check=True)
    subprocess.run(['xcrun','--sdk','iphonesimulator','clang','-target',platform.machine()+'-apple-ios14.0-simulator','-isysroot',sdk,'-fobjc-arc','-fblocks','-I',str(root/'Natives'),'-fsyntax-only',str(root/'Natives/DriftLiveInstanceCreation.m')],check=True)
    subprocess.run(['xcrun','--sdk','iphonesimulator','clang','-target',platform.machine()+'-apple-ios14.0-simulator','-isysroot',sdk,'-fobjc-arc','-fblocks','-I',str(root/'Natives'),'-fsyntax-only',str(root/'Natives/DriftLiveSettings.m')],check=True)
    subprocess.run(['xcrun','--sdk','iphonesimulator','clang','-target',platform.machine()+'-apple-ios14.0-simulator','-isysroot',sdk,'-fobjc-arc','-fblocks','-I',str(root/'Natives'),'-fsyntax-only',str(root/'Natives/DriftLiveAccounts.m')],check=True)
    for adapter in ('DriftLiveAI.m','AI/AiAgent.m','DriftLaunchCoordinator.m','DriftNativeRootViewController.m','DriftLiveResources.m','DriftLiveProfileConfig.m','DriftLiveLoader.m','PLProfiles.m'):
        subprocess.run(['xcrun','--sdk','iphonesimulator','clang','-target',platform.machine()+'-apple-ios14.0-simulator','-isysroot',sdk,'-fobjc-arc','-fblocks','-I',str(root/'Natives'),'-I',str(root/'Natives/external/AltKit'),'-fsyntax-only',str(root/'Natives'/adapter)],check=True)
    plist={'CFBundleIdentifier':bundle,'CFBundleName':'DriftVisual','CFBundleExecutable':'DriftVisual','CFBundlePackageType':'APPL','CFBundleVersion':'1','CFBundleShortVersionString':'1.0','UIDeviceFamily':[1],'CFBundleSupportedPlatforms':['iPhoneSimulator'],'MinimumOSVersion':'14.0',
           'UISupportedInterfaceOrientations':['UIInterfaceOrientationPortrait','UIInterfaceOrientationLandscapeLeft','UIInterfaceOrientationLandscapeRight'],
           'UILaunchScreen':{},'UIApplicationSceneManifest':{'UIApplicationSupportsMultipleScenes':False,'UISceneConfigurations':{'UIWindowSceneSessionRoleApplication':[{'UISceneConfigurationName':'Default Configuration','UISceneDelegateClassName':'DriftTestScene'}]}}}
    (app/'Info.plist').write_bytes(plistlib.dumps(plist))
    shutil.copytree(root/'Natives/resources/DriftIcons',app/'DriftIcons')
    shutil.copy2(root/'Natives/resources/DriftLandscape.jpg',app)
    subprocess.run(['codesign','--force','--sign','-',str(app)],check=True)
    device=sim('create','Drift verification (temporary)',dtype,runtime)
    try:
        print('Booting isolated iPhone 16 Pro simulator',flush=True)
        sim('boot',device);sim('bootstatus',device,'-b');sim('install',device,str(app))
        print('Simulator booted and test host installed',flush=True)
        data=Path(sim('get_app_container',device,bundle,'data'))/'Documents'
        results={}
        for screen,orientation in [(screen,o) for screen in ['home','downloads','instances','instance-detail','catalog','asset-review','settings','accounts','ai','ai-chat'] for o in ['portrait','landscape-left','landscape-right']]+[(screen,o) for screen in ['create-review','modpack-review','settings-panel','accounts-add','ai-provider','launch-progress','resources','resource-detail','loader-picker','loader-version'] for o in ['portrait','landscape-left']]:
            capture=orientation if screen=='home' else screen+'-'+orientation
            for name in ('result.txt','stage.txt'):(data/name).unlink(missing_ok=True)
            print(f'Launching {screen} {orientation}',flush=True)
            with (dest/(capture+'.log')).open('w') as console:
                host=subprocess.Popen(['xcrun','simctl','launch','--terminate-running-process','--console',device,bundle],stdout=console,stderr=console,env=dict(os.environ,SIMCTL_CHILD_DRIFT_TEST_ORIENTATION=orientation,SIMCTL_CHILD_DRIFT_TEST_SCREEN=screen))
                try:
                    # The Intel runner can take >90s to start the isolated
                    # app even though its assertions finish within seconds.
                    # Keep a bounded startup budget, not a product retry.
                    deadline=time.monotonic()+180
                    while not (data/'result.txt').exists() and time.monotonic()<deadline and host.poll() is None:time.sleep(.5)
                    if not (data/'result.txt').exists():
                        stage=(data/'stage.txt').read_text() if (data/'stage.txt').exists() else 'no app callback'
                        subprocess.run(['xcrun','simctl','io',device,'screenshot',str(dest/(capture+'-failed.png'))],check=False)
                        subprocess.run(['xcrun','simctl','spawn',device,'log','show','--last','3m','--style','compact','--predicate','process == "DriftVisual"'],stdout=console,stderr=console,check=False,timeout=60)
                        for folder in (Path.home()/'Library/Logs/DiagnosticReports', Path.home()/'Library/Developer/CoreSimulator/Devices'/device/'data/Library/Logs/CrashReporter'):
                            for report in folder.glob('DriftVisual*'):
                                if report.is_file() and time.time()-report.stat().st_mtime < 600:
                                    shutil.copy2(report,dest/report.name)
                        raise RuntimeError(f'{orientation}: no result from native visual host; stage={stage}; console exit={host.poll()}')
                    result=(data/'result.txt').read_text()
                    if result!='ok':
                        subprocess.run(['xcrun','simctl','io',device,'screenshot',str(dest/(capture+'-failed.png'))],check=False)
                        results[capture]=result
                        (dest/'results.json').write_text(json.dumps(results,indent=2))
                        print(f'{capture}: FAILED: {result}',flush=True)
                        continue
                    time.sleep(1)
                    sim('io',device,'screenshot',str(dest/(capture+'.png')))
                finally:
                    subprocess.run(['xcrun','simctl','terminate',device,bundle],check=False,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
                    if host.poll() is None:
                        host.terminate()
                        try:host.wait(timeout=10)
                        except subprocess.TimeoutExpired:host.kill();host.wait()

            results[capture]='ok'
            (dest/'results.json').write_text(json.dumps(results,indent=2))
            print(f'{capture}: native geometry, labels and screenshot captured',flush=True)
        failures={k:v for k,v in results.items() if v!='ok'}
        if failures: raise RuntimeError(f'Native visual assertions failed: {failures}')
        print('Native Home/dock/rail checks passed; inspect screenshots against V12 before calling visual fidelity complete.')
    finally:
        subprocess.run(['xcrun','simctl','shutdown',device],check=False)
        subprocess.run(['xcrun','simctl','delete',device],check=False)
