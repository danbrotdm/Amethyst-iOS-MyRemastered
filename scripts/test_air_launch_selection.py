"""Regression for the native launch account snapshot (including compiler check on macOS)."""
from pathlib import Path
import argparse
import re
import subprocess
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument("--compile", action="store_true")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
panel = (root / "Natives/LauncherRightPanelViewController.m").read_text()
method = re.search(r"(?ms)^- \(BOOL\)launchSelectionIsCurrent \{.*?^\}", panel).group()
assert "BaseAuthenticator.current.authData" not in panel, "current returns id; dot-property lookup does not compile"
assert "BaseAuthenticator *currentAuth = BaseAuthenticator.current;" in method
assert '[currentAuth.authData[@"accountId"] description]' in method
assert "return currentAuth &&" in method
assert "self.launchProfileName" in method and "self.launchVersionId" in method
assert "self.launchAccountId" in method and "self.launchGameDirectory" in method

if args.compile:
    # Compile the actual production method against the real authenticator/profile headers.
    # Keep the probe small: no renderer or third-party SDK dependencies.
    source = """#import <Foundation/Foundation.h>
#include <stdlib.h>
#import "authenticator/BaseAuthenticator.h"
#import "PLProfiles.h"
@interface AirLaunchSelectionProbe : NSObject
@property(nonatomic, copy) NSString *launchProfileName;
@property(nonatomic, copy) NSString *launchVersionId;
@property(nonatomic, copy) NSString *launchAccountId;
@property(nonatomic, copy) NSString *launchGameDirectory;
@end
@implementation AirLaunchSelectionProbe
""" + method + "\n@end\n"
    with tempfile.TemporaryDirectory() as directory:
        probe = Path(directory) / "LaunchSelection.m"
        probe.write_text(source)
        subprocess.run(["xcrun", "--sdk", "iphoneos", "clang",
                        "-target", "arm64-apple-ios14.0",
                        "-isysroot", subprocess.check_output(["xcrun", "--sdk", "iphoneos", "--show-sdk-path"], text=True).strip(),
                        "-fsyntax-only", "-fobjc-arc", "-fblocks",
                        "-I", str(root / "Natives"), str(probe)], check=True)
print("Launch selection regression passed" + (" (native compiler)" if args.compile else " (source)"))
