"""Syntax-check the edited native UIKit screens before the expensive package build.

Requires the iPhoneOS SDK and checked-out native submodules, just as CMake does.
This is not a link, launch, or UIKit geometry test.
"""
from pathlib import Path
import re
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
native = root / "Natives"
sources = (
    "Drift/DriftAppearance.m",
    "Drift/DriftNavigationView.m",
    "Drift/DriftHomeView.m",
    "Drift/DriftDownloadCenterViewController.m",
    "DriftLiveDownloadCenterViewController.m",
    "Drift/DriftShellViewController.m",
    "AI/AISessionListViewController.m",
    "AccountListViewController.m",
    "AmeRootTabController.m",
    "DownloadTasksViewController.m",
    "DownloadViewController.m",
    "LauncherNewsViewController.m",
    "LauncherPreferencesViewController.m",
    "ProfileSettingsViewController.m",
    "VersionCardCell.m",
    "VersionManagerViewController.m",
    "SceneDelegate.m",
    "ios_uikit_bridge.m",
    "UpdateChecker.m",
    "DriftNativeRootViewController.m",
    "DriftLaunchCoordinator.m",
    "ModpackImportService.m",
    "ModpackExportService.m",
    "PLProfiles.m",
    "TerracottaManager.m",
    "AI/AiAgent.m",
)
# Every native UI component and actual adapter, not just the first prototype
# slice, must compile against the same arm64 device SDK before packaging.
sources = tuple(dict.fromkeys((*sources,
    *(str(p.relative_to(native)) for p in sorted((native / "Drift").glob("*.m"))),
    *(str(p.relative_to(native)) for p in sorted(native.glob("DriftLive*.m"))),
)))
sdk = subprocess.check_output(
    ["xcrun", "--sdk", "iphoneos", "--show-sdk-path"], text=True
).strip()
# Use the same native include directories as Natives/CMakeLists.txt.
cmake = (native / "CMakeLists.txt").read_text()
include_block = re.search(r"(?ms)^include_directories\(\s*(.*?)^\)", cmake)
if not include_block:
    raise SystemExit("Cannot locate native CMake include directories")
includes = re.findall(r'^\s*"([^"]+)"', include_block.group(1), re.M)

with tempfile.TemporaryDirectory(prefix="drift-native-syntax-") as directory:
    # Mirror the development config's no-secret defaults before CMake executes.
    config = re.sub(r"(?m)^#cmakedefine\s+(\w+).*$", r"/* #undef \1 */",
                    (native / "config.h.in").read_text())
    Path(directory, "config.h").write_text(config)
    command = [
        "xcrun", "--sdk", "iphoneos", "clang",
        "-target", "arm64-apple-ios14.0", "-isysroot", sdk,
        "-fsyntax-only", "-fobjc-arc", "-fblocks", "-fcommon",
        "-F", sdk + "/System/Cryptexes/OS/System/Library/Frameworks",
        "-F", str(native / "external/ZeroTierFramework/ios-example-app"),
        "-I", directory,
    ]
    for include in includes:
        command.extend(["-I", str(native / include)])
    failed = []
    for source in sources:
        print(f"[native syntax] {source}", flush=True)
        if subprocess.run(command + [str(native / source)], cwd=root).returncode:
            failed.append(source)
    print(f"Native Drift syntax: {len(sources)-len(failed)}/{len(sources)} passed", flush=True)
    if failed:
        raise SystemExit("Failed native syntax: " + ", ".join(failed))
