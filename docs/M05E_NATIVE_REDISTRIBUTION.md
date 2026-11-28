# M05e signed ARM64 APK — native provenance and redistribution gate

**Status: documentation in progress. Not approval to publish binaries.**

This is the audit trail for the existing independently signed M05e APK. It
does not change its bytes, package `com.personalmedia.android`, version code
`200012`, signature, signing-key custody or the saved GitHub Release draft.

## Recorded artifacts

| Artifact | Identification |
| --- | --- |
| User-tested independent APK | `PersonalMedia-M05e-arm64-v200012-20261128-203247.apk` |
| APK SHA-256 reported by its builder and user | `5799394F84769EEF6E5BD2895C4E828C7B494543899D46C12191668DCC6816D1` |
| MPV native library origin | [mpv-android release 2026-09-17, `app-default-universal-release.apk`](https://github.com/mpv-android/mpv-android/releases/tag/2026-09-17) |
| Upstream APK SHA-256 recorded by `STAGING-PROVENANCE.txt` | `C3B505E45B919B767B9867E7F0D16FD823D77BC7C9A6E6B181B80EA60C018A70` |
| mpv-android source | [`fdf74f6`](https://github.com/mpv-android/mpv-android/tree/fdf74f6) |
| mpv source | [`0b7ed67`](https://github.com/mpv-player/mpv/tree/0b7ed67) |
| FFmpeg source | [`094a2f8`](https://github.com/FFmpeg/FFmpeg/tree/094a2f8) |
| MPV upstream build environment | Android NDK r30 (as reported by the 2026-09-17 release) |
| libtorrent installed via vcpkg | `2.1.2`, custom triplet `pm-arm64-android` |
| OpenSSL installed via vcpkg | `3.6.5#2`, custom triplet `pm-arm64-android` |
| Boost installed via vcpkg | `1.92.0` (module-level notices still to inventory) |

The two hashes above are **records supplied by the user**; they have not been
recomputed in this documentation environment from the actual Windows binary
files. Preserve the exact APK and the build-time output until the release is
finished. Do not substitute a later rebuild under the same tag or checksum.

## Build-configuration evidence

The published [mpv-android 2026-09-17 FFmpeg script](https://github.com/mpv-android/mpv-android/blob/2026-09-17/buildscripts/scripts/ffmpeg.sh)
passes `--enable-gpl` and `--enable-version3` with `--enable-mbedtls` (among
other flags). It does **not** request `--enable-nonfree`. The sibling
[mpv script](https://github.com/mpv-android/mpv-android/blob/2026-09-17/buildscripts/scripts/mpv.sh)
builds libmpv without `-Dgpl=false` and therefore appears to retain mpv's
default GPL-2.0-or-later mode. This supports treating the shipped native
player stack as **GPL-covered**, not assuming a permissively licensed player
merely because the mpv-android app front end is MIT-licensed. Check the
actual libraries against this build recipe rather than relying on flags alone.

Independent PersonalMedia JNI/C++ links libtorrent, Boost and OpenSSL through
the native-dependency installation and app CMake integration. vcpkg records
`licenseDeclared: NOASSERTION` for the `libtorrent` and `openssl` SPDX ports;
the installed `copyright` files and upstream licence texts remain authoritative
for notice preparation. See [the inventory](../THIRD_PARTY_NOTICES.md).

## Public-release gate (all must be checked before publishing)

- [x] User reported tested ARM64 independent APK with successful playback.
- [x] Release draft contains the APK and its 64-character SHA-256 checksum.
- [x] Official upstream MPV release, source revisions and MPV build scripts
  identified.
- [x] vcpkg libtorrent, OpenSSL and Boost version information identified.
- [ ] Verify the upstream binary SHA-256 against a trusted distribution copy,
  and separately re-hash and inventory the exact signed public APK.
- [ ] Collect each applicable upstream licence/copyright text, including the
  actual vcpkg `share/*/copyright` files and any libraries statically linked
  by the upstream mpv-android build. Check Boost modules, AndroidX and NDK.
- [ ] Assemble complete **corresponding source** for GPL-covered code in the
  combined APK. This may include first-party sources, exact MPV/FFmpeg
  source revisions, libtorrent/Boost/OpenSSL source required by the combined
  work, build scripts, patches and control files needed to generate/install
  the object code. Review the actual licence obligations per component.
- [ ] Make the required source and licences available to recipients by an
  appropriate distribution method. GitHub's automatically generated
  first-party `Source code (zip)` archive is **not by itself proof** of a
  complete corresponding-source distribution.
- [ ] Recheck licence compatibility and any third-party restrictions against
  the **actual** final binary and source bundle; obtain expert advice if
  uncertain. Update release notes with direct notice/source links.
- [ ] Confirm a final installation/upgrade smoke test of the **same** APK on
  a compatible ARM64 device; only then publish the GitHub draft.

The [GPLv3](https://www.gnu.org/licenses/gpl-3.0.en.html) defines corresponding
source to include source and scripts needed to generate, install and run
covered object code; the [FFmpeg project's redistribution checklist](https://ffmpeg.org/legal.html)
also calls for matching source and build configuration. Specific compliance
can depend on the combination and licensing of the actual libraries.

## Private material that must never accompany the release

- Signing `.p12` keystore, certificate private keys or passwords.
- Session tokens, Stremio credentials, device bug reports or user content.
- Local development paths and internal build files containing credentials.

This is a **technical compliance checklist, not legal advice or a legal
clearance opinion**. The GitHub release must remain a draft until the
outstanding distribution tasks are addressed.
