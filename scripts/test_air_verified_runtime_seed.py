"""Regression coverage for recovering the identical prior packaged Java runtimes."""
import hashlib, os, stat, subprocess, sys, tempfile, zipfile
from pathlib import Path

SCRIPT = Path(__file__).with_name("seed_air_verified_runtimes.py")
PREFIX = "Payload/AngelAuraAmethyst.app/java_runtimes/"
VERSIONS = (8, 17, 21, 25)

def fixture(path, omit=None):
    with zipfile.ZipFile(path, "w") as archive:
        for v in VERSIONS:
            prefix = f"{PREFIX}java-{v}-openjdk/"
            archive.writestr(prefix + "release", f'JAVA_VERSION="{v}"\n')
            if v != omit:
                archive.writestr(prefix + "lib/server/libjvm.dylib", b"fixture JVM")
            archive.writestr(prefix + "lib/other.dylib", b"fixture dependency")
            link = zipfile.ZipInfo(prefix + "lib/alias.dylib")
            link.create_system = 3
            link.external_attr = (stat.S_IFLNK | 0o777) << 16
            archive.writestr(link, "other.dylib")
        archive.writestr("Payload/AngelAuraAmethyst.app/DO_NOT_COPY", b"application sentinel")
    return hashlib.sha256(path.read_bytes()).hexdigest()

def run(path, dest, sha):
    return subprocess.run([sys.executable, str(SCRIPT), str(path), str(dest), sha], capture_output=True, text=True)

with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    path = root / "prior.ipa"
    good = fixture(path)
    dest = root / "depends"
    out = run(path, dest, good)
    assert out.returncode == 0, out.stderr
    assert sorted(p.name for p in dest.iterdir()) == sorted(f"java-{v}-openjdk" for v in VERSIONS)
    for version in VERSIONS:
        jre = dest / f"java-{version}-openjdk"
        assert (jre / "release").is_file() and (jre / "lib/server/libjvm.dylib").read_bytes() == b"fixture JVM"
        assert (jre / "lib/alias.dylib").is_symlink()
        assert (jre / "lib/alias.dylib").read_bytes() == b"fixture dependency"
    assert not (dest / "DO_NOT_COPY").exists()
    assert run(path, dest, good).returncode != 0, "Existing runtime libraries must not be overwritten."
    bad = root / "wrong"
    assert run(path, bad, "0" * 64).returncode != 0
    assert not bad.exists(), "Checksum failure must not publish runtime files."
    incomplete = root / "incomplete.ipa"
    incomplete_hash = fixture(incomplete, 25)
    missing = root / "missing"
    assert run(incomplete, missing, incomplete_hash).returncode != 0
    assert not missing.exists() or not list(missing.iterdir()), "Incomplete prior package must not publish partial Java runtimes."
print("Verified fallback: all four Java runtimes, symlink preservation, checksum rejection, no app copy, no partial publication.")
