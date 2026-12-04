# M05e native redistribution audit — user-supplied evidence (28 Nov 2026)

**Status: partial factual verification, not publication clearance.**

This summarizes `m05e-redistribution-evidence-20261128-212523.zip`, produced
on the user's Windows VM by the first version of the collector and shared for
review. The source ZIP and the exact APK are not included in this document.

## Exact APK and upstream comparison

- Standalone APK: `PersonalMedia-M05e-arm64-v200012-20261128-203247.apk`
- APK SHA-256 recomputed by the Windows collector:
  `5799394F84769EEF6E5BD2895C4E828C7B494543899D46C12191668DCC6816D1`.
- Upstream [mpv-android 2026-09-17 APK](https://github.com/mpv-android/mpv-android/releases/tag/2026-09-17)
  was present; its recomputed SHA-256 matched the recorded staging hash
  `C3B505E45B919B767B9867E7F0D16FD823D77BC7C9A6E6B181B80EA60C018A70`.
- All **12** native library entries are ARM64 (`lib/arm64-v8a/`).
- **10 of 12** `.so` entries have SHA-256 values identical to same-named
  entries in the upstream mpv-android APK. They are the seven FFmpeg libraries
  (`libavcodec`, `libavdevice`, `libavfilter`, `libavformat`, `libavutil`,
  `libswresample`, `libswscale`), `libmpv`, `libplayer`, and `libc++_shared`.
- `libpersonalmedia.so` and `libandroidx.graphics.path.so` are the two entries
  not present in the upstream mpv-android APK; they require independent source
  and licence/provenance review.

Library byte identity is strong provenance evidence but **does not, by itself,
prove that complete corresponding source is available or that redistribution
conditions have been met**. The upstream hash is checked against a locally
recorded staging value, not independently authenticated here.

## Interpreting the 65 vcpkg copyright warnings

The collector saved **64** installed copyright texts: 62 hyphenated Boost
modules, one `libtorrent` file, and one `openssl` file.

The prior `MissingEvidence` array held exactly:

- **64** underscore-named Boost directories, e.g. `boost_asio`,
  `boost_system`, including some feature-target names. These are consistent
  with CMake target/package alias directories, rather than 64 independently
  shipped Boost libraries. The corresponding installed `boost-*` module ports
  have collected copyright files.
- **1** `boost-uninstall` directory. The official
  [vcpkg port manifest](https://github.com/microsoft/vcpkg/blob/master/ports/boost-uninstall/vcpkg.json)
  describes this as an *internal uninstall port* and declares MIT; its
  [portfile](https://github.com/microsoft/vcpkg/blob/master/ports/boost-uninstall/portfile.cmake)
  uses `VCPKG_POLICY_EMPTY_PACKAGE`. It is not a shipped playback library.

All 62 collected Boost copyright files had the **same SHA-256**:
`C9BFF75738922193E67FA726FA225535870D2AA1059F91452C411736284AD566`.
Inspection confirmed the content is Boost Software License 1.0.

The installed libtorrent copyright file identified its BSD-style conditions
and additional included-code notices. The installed OpenSSL file starts with
the Apache License 2.0 text. vcpkg's `licenseDeclared: NOASSERTION` entries
are metadata limitations, **not** an absence of the available licence text.

The collector is updated to put the 65 build-system/alias items in an
*informational* field, retaining a separate list for genuinely missing
copyright files. This is a classification improvement, not a removal of
source/notice obligations.

## Remaining redistribution tasks

1. Verify and publish the full required corresponding source for the combined
   GPL-covered APK: first-party Android/Kotlin/JNI/native sources, the exact
   mpv-android/mpv/FFmpeg revisions, relevant transitive native source,
   configuration scripts, patches and installation/build controls.
2. Collect all applicable full notices, including the upstream mpv-android
   build's statically linked libraries, AndroidX and the C++ runtime.
3. Check which vcpkg static archives actually entered `libpersonalmedia.so`
   and record their source revisions, patches and build options.
4. Check licence compatibility and make required source/notice materials
   accessible to recipients by an appropriate method before the binary
   release goes public.

The GitHub M05e Release is intentionally still a **draft**. Neither this
report nor the evidence ZIP should be described as a complete source bundle
or legal clearance.
