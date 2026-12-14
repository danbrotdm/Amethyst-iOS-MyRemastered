"""Check the native JNA dependency at source and in final Air installation archives."""
import argparse
import hashlib
from pathlib import Path
import struct
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
LIBRARY = "Natives/resources/Frameworks/libjnidispatch.dylib"
MEMBER = "Payload/AngelAuraAmethyst.app/Frameworks/libjnidispatch.dylib"
# Device-tested upstream PR #178 (RuriMeiko), not a desktop JNA extraction.
SHA256 = "b8b877ddd332a737e5b30ea4a7c8ec09828dc4ba6ba720c04ec94c4684728d6c"
JNI_VERSION = (6 << 16) | (1 << 8) | 6
MIN_IOS = 14 << 16
JNI_CHECKSUM = b"147a998f0cbc89681a1ae6c0dd121629"

def verify_macho(data):
    magic, cpu, _, filetype, count, size, _, _ = struct.unpack_from("<8I", data)
    assert (magic, cpu, filetype) == (0xfeedfacf, 0x0100000c, 6), "Not an ARM64 Mach-O dylib"
    assert 32 + size <= len(data)
    offset = 32
    platform = identity = symtab = signature = None
    dependencies = []
    for _ in range(count):
        command, length = struct.unpack_from("<2I", data, offset)
        assert length >= 8 and offset + length <= 32 + size, "Malformed Mach-O command"
        if command in (0xc, 0xd, 0x80000018, 0x8000001f, 0x80000023):
            name_offset = struct.unpack_from("<I", data, offset + 8)[0]
            assert 24 <= name_offset < length
            name = data[offset + name_offset:offset + length].split(b"\0", 1)[0].decode()
            if command == 0xd:
                identity = (name, struct.unpack_from("<I", data, offset + 16)[0])
            else:
                dependencies.append(name)
        elif command == 0x32:  # LC_BUILD_VERSION
            platform = struct.unpack_from("<2I", data, offset + 8)
        elif command == 0x2:  # LC_SYMTAB
            symtab = struct.unpack_from("<4I", data, offset + 8)
        elif command == 0x1d:  # LC_CODE_SIGNATURE
            signature = struct.unpack_from("<2I", data, offset + 8)
        offset += length
    assert offset == 32 + size
    assert platform == (2, MIN_IOS), f"Unexpected platform/minimum OS: {platform}"
    assert identity == ("@rpath/libjnidispatch.dylib", JNI_VERSION), f"JNA ABI mismatch: {identity}"
    assert set(dependencies) == {"/System/Library/Frameworks/Foundation.framework/Foundation",
                                "/usr/lib/libSystem.B.dylib"}, f"Unexpected dependencies: {dependencies}"
    assert b"6.1.6\0" in data and JNI_CHECKSUM in data, "JNA native ABI/checksum mismatch"
    assert signature is not None, "Missing code signature load command"
    sig_offset, sig_size = signature
    assert sig_size >= 12 and sig_offset + sig_size <= len(data), "Invalid signature bounds"
    assert struct.unpack_from(">I", data, sig_offset)[0] == 0xfade0cc0, "Missing signature superblob"
    assert symtab is not None
    sym_offset, sym_count, str_offset, str_size = symtab
    assert sym_offset + 16 * sym_count <= len(data) and str_offset + str_size <= len(data)
    strings = data[str_offset:str_offset + str_size]
    exports = set()
    for i in range(sym_count):
        index, kind, section, _, _ = struct.unpack_from("<IBBHQ", data, sym_offset + i * 16)
        # Defined, external (not debug/private) symbol.
        if kind & 0xe1 == 1 and kind & 0x0e == 0x0e and section and index < str_size:
            name = strings[index:].split(b"\0", 1)[0]
            if name.startswith(b"_Java_com_sun_jna_"):
                exports.add(name.decode())
    for suffix in ("getNativeVersion", "getAPIChecksum", "initIDs", "invokeInt", "createNativeCallback"):
        assert "_Java_com_sun_jna_Native_" + suffix in exports, f"Missing JNI export: {suffix}"
    assert len(exports) == 69, f"Expected 69 JNI exports, found {len(exports)}"
    return len(exports)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--archive", action="append", type=Path, default=[])
    parser.add_argument("--verify-codesign", action="store_true")
    args = parser.parse_args()
    launcher = (ROOT / "Natives/JavaLauncher.m").read_text()
    assert 'if (!launchJar) {\n        PUSH_MARGV_FORMAT(@"-Djna.boot.library.path=%@", frameworksPath);' in launcher
    assert 'libjnidispatch.dylib' in launcher
    for path in ("Natives/MinecraftResourceUtils.m", "JavaApp/src/launcher/net/kdt/pojavlaunch/Tools.java"):
        assert "net.java.dev.jna:jna:5.13.0" in (ROOT / path).read_text(), f"JNA pin changed: {path}"
    source = (ROOT / LIBRARY).read_bytes()
    assert hashlib.sha256(source).hexdigest() == SHA256, "Bundled JNA changed; review provenance and ABI before updating checksum"
    exports = verify_macho(source)
    print(f"JNA source: iOS ARM64, ABI 6.1.6, {exports} JNI exports, expected dependencies and signature")
    for archive in args.archive:
        with zipfile.ZipFile(archive) as ipa:
            assert ipa.namelist().count(MEMBER) == 1, f"Missing or duplicate JNA library in {archive}"
            data = ipa.read(MEMBER)
        verify_macho(data)
        if args.verify_codesign:
            # Validate integrity of CI's packaged signature, not device provisioning/trust.
            with tempfile.TemporaryDirectory() as directory:
                dylib = Path(directory) / "libjnidispatch.dylib"
                dylib.write_bytes(data)
                dylib.chmod(0o755)
                subprocess.run(["codesign", "--verify", "--strict", str(dylib)], check=True)
        print(f"JNA package verified: {archive}")

if __name__ == "__main__":
    main()
