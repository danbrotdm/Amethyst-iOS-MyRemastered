"""Recover only iOS Java runtimes from a previously verified Air IPA.

The build workflow pins the prior IPA digest and uses this only when the
original upstream Java downloads are unavailable. The normal build regenerates
libawt_xawt and applies the existing platform/signing pipeline.
"""
import hashlib
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

PREFIX = "Payload/AngelAuraAmethyst.app/java_runtimes/"
VERSIONS = (8, 17, 21, 25)

def main():
    ipa, dest, expected = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
    h = hashlib.sha256()
    with ipa.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            h.update(chunk)
    if h.hexdigest() != expected.lower():
        raise SystemExit("Prior Air IPA SHA-256 mismatch; refusing to recover runtimes")
    names = [f"java-{v}-openjdk" for v in VERSIONS]
    if any((dest / name).exists() or (dest / name).is_symlink() for name in names):
        raise SystemExit("Existing runtime directories must not be overwritten")
    # The exact trusted IPA is checksum-verified before this extraction.
    # Check all expected runtime entries and only extract those four trees.
    with zipfile.ZipFile(ipa) as archive:
        entries = set(archive.namelist())
        for name in names:
            for rel in ("release", "lib/server/libjvm.dylib"):
                if PREFIX + name + "/" + rel not in entries:
                    raise SystemExit(f"Missing verified runtime component: {name}/{rel}")
    dest.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="air-jre-seed-", dir=dest.parent) as work:
        stage = Path(work)
        subprocess.run(["unzip", "-q", str(ipa.resolve()), *[PREFIX + name + "/*" for name in names], "-d", str(stage)], check=True)
        source = stage / PREFIX
        for name in names:
            runtime = source / name
            for rel in ("release", "lib/server/libjvm.dylib"):
                if not (runtime / rel).is_file() or not (runtime / rel).stat().st_size:
                    raise SystemExit(f"Incomplete runtime: {name}/{rel}")
            for path in runtime.rglob("*"):
                if path.is_symlink() and not path.resolve().is_relative_to(runtime.resolve()):
                    raise SystemExit(f"Runtime symlink leaves its tree: {path}")
        dest.mkdir(parents=True, exist_ok=True)
        for name in names:
            # Same filesystem, preserve native executable modes and relative symlinks.
            (source / name).rename(dest / name)
            print(f"Recovered verified {name}")

if __name__ == "__main__":
    main()
