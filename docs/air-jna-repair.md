# Air: signed JNA dispatch repair

The 6.0.0 device log showed Java 25 and verified JIT working while Minecraft
26.4 failed in NativeLibrariesBootstrap.loadJNA. JNA 5.13.0 was selected by both
the native downloader and Java launcher, but app Frameworks lacked the matching
native dispatch library. Its fallback extracted a macOS native from the JAR into
the instance data directory, which stock iOS rejected with an invalid signature.

This change incorporates the iOS ARM64 libjnidispatch from RuriMeiko's
[upstream PR #178](https://github.com/herbrine8403/Amethyst-iOS-MyRemastered/pull/178)
and preserves its source attribution and license notices. That PR documents
successful JNA loading on a stock iPhone 13 in Minecraft 26.3. This is not a
claim that Minecraft 26.4 has been tested or works end to end.

- Java JNA version: 5.13.0
- Native JNI ABI: 6.1.6 (matches JNA build.xml)
- Native JNA checksum: 147a998f0cbc89681a1ae6c0dd121629
- iOS ARM64, deployment target 14.0, 69 JNI exports
- Upstream git blob: bfa55a3b786eedc0ad9d8b0da7d4add6408cc190
- Original SHA256: b8b877ddd332a737e5b30ea4a7c8ec09828dc4ba6ba720c04ec94c4684728d6c

The package recipe copies the dylib to the app's Frameworks. Build #6 passed
Xcode compilation and created an IPA, but Apple codesign rejected JNA after
the generic vtool/ldid platform-retagging sequence. On macOS iOS builds the
recipe now explicitly ad-hoc signs the staged dylib with Apple codesign after
the last Mach-O edit, then verifies its ABI and signature before packaging.
The sideload signer must still sign it along with the other Mach-O files. We do not enable the dyld
validation hook or alter entitlements to make JNA work. Arbitrary Execute JAR
tasks are not forced to use the fixed Minecraft JNA version.

The workflow runs the portable Air tests and a real Objective-C compiler probe
of the launch selection method before expensive compilation. It verifies the
source JNA binary, exercises the complete signing sequence on a temporary copy
before compilation, and checks both the final IPA and TIPA for the expected
platform, ABI, dependency list, native exports and signature. On macOS it also
runs codesign verification on the extracted library. CI signature validation
cannot prove the final device-specific signing or provisioning is correct.

The included script builds the library from JNA's upstream 5.13.0 sources on
macOS/Xcode; the checked-in binary is the original upstream PR binary, not a
locally rebuilt one. To rebuild manually, use
`bash scripts/build_jnidispatch_ios.sh /absolute/path/to/libjnidispatch.dylib`.
Review the rebuilt dylib and update its pinned checksum only after verification.

On-device follow-up: retry the exact launch that failed; inspect the [JNA] line
and, with debug logging enabled, JNA's load trace for the Frameworks path.
Then test vanilla 26.4 and an older supported version. Other graphics or
native library compatibility issues may still emerge after JNA initializes.
