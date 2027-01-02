"""Run real production UIKit shell/Home/navigation in an isolated iOS simulator.
No full Air build or data access. A missing simulator is a hard gate failure.
On macOS with Xcode 26+, run: python3 scripts/check_drift_native_visual.py OUTPUT_DIR
"""
import hashlib,json,os,platform,plistlib,shutil,subprocess,sys,tempfile,time,urllib.request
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
final=os.environ.get('DRIFT_FINAL_VISUAL')=='1'
full_cases=[(screen,o) for screen in ['home','downloads','instances','instance-detail','catalog','asset-review','settings','accounts','ai','ai-chat'] for o in ['portrait','landscape-left','landscape-right']]+[(screen,o) for screen in ['create-review','modpack-review','settings-panel','accounts-add','ai-provider','launch-progress','resources','resource-detail','loader-picker','loader-version','avatar-crop','news','controls-editor'] for o in ['portrait','landscape-left']]
suites=[(dtype,'',full_cases)]
if final:
    # Recheck changed surfaces and add a genuine compact-device run.
    focus=['home','settings','settings-panel','accounts','ai','ai-chat','downloads','catalog','instances','instance-detail','launch-progress','create-review','controls-editor']
    small=next((x['identifier'] for name in ('iPhone SE (3rd generation)','iPhone 13 mini') for x in info['devicetypes'] if x['name']==name),None)
    if not small: raise SystemExit('No compact iPhone simulator available for final visual gate')
    suites=[(dtype,'',[(screen,o) for screen in focus for o in ['portrait','landscape-left']]+[(screen,'landscape-right') for screen in ['home','settings','ai','downloads','catalog','instances']]),(small,'compact-',[(screen,o) for screen in ['home','downloads','catalog','instances','settings','accounts','ai','controls-editor'] for o in ['portrait','landscape-left']])]
    (dest/'devices.json').write_text(json.dumps({'runtime':runtime,'suites':[{'device':d,'prefix':p,'cases':c} for d,p,c in suites]},indent=2))
with tempfile.TemporaryDirectory(prefix='drift-visual-') as tmp:
    app=Path(tmp)/'DriftVisual.app';app.mkdir()
    sources=list((root/'Natives/Drift').glob('*.m'))+list((root/'tests/drift-native').glob('*.m'))+[root/'Natives/PLProfiles.m']
    sdk=run('xcrun','--sdk','iphonesimulator','--show-sdk-path')
    base=['xcrun','--sdk','iphonesimulator','clang','-target',platform.machine()+'-apple-ios14.0-simulator','-isysroot',sdk,'-fobjc-arc','-fblocks']
    adapters=('DriftLiveDownloadCenterViewController.m','DriftLiveProfileLibrary.m','DriftLiveCatalog.m','DriftLiveAssetInstaller.m','DriftLiveInstanceCreation.m','DriftLiveSettings.m','DriftLiveAccounts.m','DriftLiveAI.m','AI/AiAgent.m','DriftLaunchCoordinator.m','DriftNativeRootViewController.m','DriftLiveResources.m','DriftLiveProfileConfig.m','DriftLiveInstanceStorage.m','DriftLiveFeed.m','DriftLiveSpecialSettings.m','DriftLiveRuntime.m','DriftLiveServers.m','DriftLiveMultiplayer.m','DriftLiveDirectories.m','ModpackExportService.m','DriftLiveLoader.m','PLProfiles.m')
    syntax_failures=[]
    for adapter in adapters:
        print(f'Checking native adapter: {adapter}',flush=True)
        if subprocess.run(base+['-I',str(root/'Natives'),'-I',str(root/'Natives/external/UnzipKit'),'-I',str(root/'Natives/external/AltKit'),'-fsyntax-only',str(root/'Natives'/adapter)]).returncode:
            syntax_failures.append(adapter)
    if syntax_failures:
        raise SystemExit('Native adapter syntax failed: '+', '.join(syntax_failures))
    subprocess.run(base+['-framework','UIKit','-framework','CoreGraphics','-framework','QuartzCore','-framework','Foundation','-framework','UniformTypeIdentifiers','-framework','AVFoundation',*map(str,sources),'-o',str(app/'DriftVisual')],check=True)
    plist={'CFBundleIdentifier':bundle,'CFBundleName':'DriftVisual','CFBundleExecutable':'DriftVisual','CFBundlePackageType':'APPL','CFBundleVersion':'1','CFBundleShortVersionString':'1.0','UIDeviceFamily':[1],'CFBundleSupportedPlatforms':['iPhoneSimulator'],'MinimumOSVersion':'14.0',
           'UISupportedInterfaceOrientations':['UIInterfaceOrientationPortrait','UIInterfaceOrientationLandscapeLeft','UIInterfaceOrientationLandscapeRight'],
           'UILaunchScreen':{},'UIApplicationSceneManifest':{'UIApplicationSupportsMultipleScenes':False,'UISceneConfigurations':{'UIWindowSceneSessionRoleApplication':[{'UISceneConfigurationName':'Default Configuration','UISceneDelegateClassName':'DriftTestScene'}]}}}
    (app/'Info.plist').write_bytes(plistlib.dumps(plist))
    shutil.copytree(root/'Natives/resources/DriftIcons',app/'DriftIcons')
    shutil.copytree(root/'Natives/resources/DriftIdentityIcons',app/'DriftIdentityIcons')
    shutil.copytree(root/'Natives/resources/ModLoaderIcons',app/'ModLoaderIcons')
    # Fetch official Mojang artwork ONLY into the disposable test host, not the IPA.
    fixture=app/'DriftMinecraftTestIcons';fixture.mkdir()
    for kind,digest in {'release':'b62ca8ec10d07e6bf5ac8dae0c8c1d2e6a1e3356','snapshot':'958d57021d8009de55d6e9e19957a72545e3c30c'}.items():
        url=f'https://resources.download.minecraft.net/{digest[:2]}/{digest}'
        for attempt in range(3):
            try:
                with urllib.request.urlopen(url,timeout=20) as response: data=response.read(1000000)
                if hashlib.sha1(data).hexdigest()!=digest: raise ValueError('Mojang icon digest mismatch')
                (fixture/f'{kind}.png').write_bytes(data);break
            except Exception:
                if attempt==2: raise
                time.sleep(2)
    shutil.copy2(root/'Natives/resources/DriftLandscape.jpg',app)
    subprocess.run(['codesign','--force','--sign','-',str(app)],check=True)
    results={}
    for device_type,prefix,cases in suites:
        device=sim('create','Drift verification (temporary)',device_type,runtime)
        try:
            print(f'Booting isolated {device_type} simulator',flush=True)
            sim('boot',device);sim('bootstatus',device,'-b');sim('install',device,str(app))
            print('Simulator booted and test host installed',flush=True)
            data=Path(sim('get_app_container',device,bundle,'data'))/'Documents'
            for screen,orientation in cases:
                capture=prefix+(orientation if screen=='home' else screen+'-'+orientation)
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
        finally:
            subprocess.run(['xcrun','simctl','shutdown',device],check=False)
            subprocess.run(['xcrun','simctl','delete',device],check=False)
    failures={k:v for k,v in results.items() if v!='ok'}
    if failures: raise RuntimeError(f'Native visual assertions failed: {failures}')
    print('Native visual checks passed; inspect screenshots against V12 before calling visual fidelity complete.')
