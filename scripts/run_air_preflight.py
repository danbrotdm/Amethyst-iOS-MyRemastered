"""Run all Air checks, report every failure and block compilation on any failure."""
import argparse
import os
from pathlib import Path
import shlex
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("--native", action="store_true", help="Also run macOS/iOS SDK and signing checks")
args = parser.parse_args()
if args.native and sys.platform != "darwin":
    parser.error("--native requires macOS with Xcode, Foundation and signing tools")
env = dict(os.environ, PYTHONUTF8="1")
results = []

def run(name, commands):
    print(f"\n[preflight] {name}", flush=True)
    passed = True
    for command in commands:
        try:
            subprocess.run(command, cwd=ROOT, env=env, check=True, timeout=180)
        except (OSError, subprocess.CalledProcessError, subprocess.TimeoutExpired) as exc:
            print(f"FAIL {name}: {exc}", flush=True)
            passed = False
            break
    results.append((name, passed))
    print(("PASS " if passed else "FAIL ") + name, flush=True)

with tempfile.TemporaryDirectory(prefix="air-preflight-") as tmp:
    scripts = ROOT / "scripts"
    cc = shlex.split(os.environ.get("CC", "cc"))
    python_tests = sorted(scripts.glob("test_air_*.py"))
    c_tests = sorted(scripts.glob("test_air_*.c"))
    if not python_tests or not c_tests:
        sys.exit("Preflight test discovery failed: missing Python or C tests")
    for test in python_tests:
        run(test.name, [[sys.executable, str(test)]])
    for test in c_tests:
        binary = str(Path(tmp) / test.stem)
        run(test.name, [cc + ["-std=c11", "-Wall", "-Wextra", "-Werror", str(test), "-o", binary, "-lm"], [binary]])
    run("JNA source and ABI", [[sys.executable, "scripts/verify_air_jna.py"]])
    run("26.4 SPV shim", [[sys.executable, "scripts/verify_264_spv_shim.py"]])
    if args.native:
        run("Drift UIKit screen syntax", [[sys.executable, "scripts/check_drift_native_syntax.py"]])
        run("iOS launch selection syntax", [[sys.executable, "scripts/test_air_launch_selection.py", "--compile"]])
        for test in sorted(scripts.glob("test_air_*.m")):
            binary = str(Path(tmp) / test.stem)
            run(test.name, [["xcrun", "--sdk", "macosx", "clang", "-fobjc-arc", "-framework", "Foundation", str(test), "-o", binary], [binary]])
        run("JNA packaging signing", [[sys.executable, "scripts/verify_air_jna.py", "--test-signing"]])
    else:
        print("\nApple SDK, Foundation, and signing checks require --native on macOS; CI gates compilation on them.")

failed = [name for name, passed in results if not passed]
print(f"\nPreflight: {len(results) - len(failed)}/{len(results)} passed")
for name in failed:
    print(f"FAILED: {name}")
sys.exit(bool(failed))
