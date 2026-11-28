# PersonalMedia Android M05e — third-party licensing inventory

> **Review draft — not a complete licence bundle or redistribution clearance.** This
> records the sources identified for the tested M05e ARM64 APK. Before publishing
> the binary, include the applicable *complete* upstream copyright notices and
> licence texts, resolve the remaining items below, and provide corresponding
> source as required. See [the release compliance checklist](docs/M05E_NATIVE_REDISTRIBUTION.md).

PersonalMedia's first-party Android code is licensed **GPL-3.0-only**; the text
is in [`LICENSE`](LICENSE). That licence does not replace the separate licences
and copyright notices for third-party code.

## Native libraries observed in the M05e Android bundle

| Shipped ARM64 ELF | Component and provenance | Licence information to distribute |
| --- | --- | --- |
| `libpersonalmedia.so` | PersonalMedia JNI/C++, also links the vcpkg-built libtorrent/Boost/OpenSSL dependencies | PersonalMedia GPL-3.0-only plus the linked dependencies' notices and applicable source obligations |
| `libmpv.so` | [mpv](https://github.com/mpv-player/mpv/tree/0b7ed67) extracted from [mpv-android 2026-09-17](https://github.com/mpv-android/mpv-android/releases/tag/2026-09-17) | mpv GPL-2.0-or-later in its default build; see [upstream Copyright](https://github.com/mpv-player/mpv/blob/0b7ed67/Copyright) and [`LICENSE.GPL`](https://github.com/mpv-player/mpv/blob/0b7ed67/LICENSE.GPL) |
| `libavcodec.so`, `libavdevice.so`, `libavfilter.so`, `libavformat.so`, `libavutil.so`, `libswresample.so`, `libswscale.so` | [FFmpeg revision `094a2f8`](https://github.com/FFmpeg/FFmpeg/tree/094a2f8) from that upstream mpv-android APK | The pinned [FFmpeg build script](https://github.com/mpv-android/mpv-android/blob/2026-09-17/buildscripts/scripts/ffmpeg.sh) enables both `--enable-gpl` and `--enable-version3`; see [FFmpeg legal guidance](https://ffmpeg.org/legal.html) and its applicable GPLv3 licence |
| `libplayer.so` | Native player bridge from the mpv-android APK (verify the exact component's notices) | [mpv-android](https://github.com/mpv-android/mpv-android/tree/2026-09-17) has an MIT-licensed application codebase; separately check its linked libraries |
| `libc++_shared.so` | Android NDK C++ runtime, included among staged native libraries | Retain the relevant Android NDK/LLVM runtime notices and licence terms; verify exact file origin |
| `libandroidx.graphics.path.so` | AndroidX graphics/path dependency | Verify the exact resolved AndroidX artifact version and its corresponding licence/notice text |

The list above names the 12 ELF files observed by the M05e Play AAB build
check. The separately signed independent APK was reported as successfully
verified, but its complete final contents and matching upstream checksums
must still be checked before public binary distribution.

## Native components linked into those libraries

| Component | Version identified | Upstream / licence information |
| --- | --- | --- |
| [libtorrent-rasterbar](https://github.com/arvidn/libtorrent) | **2.1.2**, vcpkg package `libtorrent:pm-arm64-android` | BSD-3-Clause; installed `share/libtorrent/copyright` exists. Include that exact copyright text. |
| [OpenSSL](https://www.openssl-library.org/source/license/) | **3.6.5#2** (vcpkg port revision `#2`) | Apache-2.0 for OpenSSL 3.x; installed `share/openssl/copyright` exists. Include that exact text and required notices. |
| [Boost](https://www.boost.org/users/license.html) | **1.92.0** | Generally Boost Software License 1.0. The `boost-1.92.0` meta-package did not contain a copyright/SPDX file in the inspected installation; inspect the actual installed `boost-*` modules and their notices. |

vcpkg's automatically generated SPDX records for libtorrent and OpenSSL
report `licenseDeclared: NOASSERTION`. That means **the generated SPDX field
does not declare a licence**; it does *not* make the code public domain or
override the upstream licence and local `copyright` files.

## Additional mpv-android native build dependencies

The [2026-09-17 upstream release](https://github.com/mpv-android/mpv-android/releases/tag/2026-09-17)
identifies the following components in its build. Determine which are included
or statically linked into the extracted M05e libraries, then carry their
applicable copyright/licence notices and corresponding-source requirements:

- mbedTLS 3.6.7; dav1d `362bc11`; libxml2 2.15.4; fontconfig 2.18.3;
  FreeType 2.14.3; FriBidi 1.0.16; HarfBuzz 14.4.0; libunibreak 8.0.
- libass `b2fe9d8`; Lua 5.2.4; libplacebo `3330a51`; curl 8.21.0.
- mpv-android `fdf74f6`; mpv `0b7ed67`; FFmpeg `094a2f8`.

This list describes the **upstream build**, not a claim that every item is
independently shipped as an ELF or that every licence has already been cleared.

## Items required before this becomes release-ready

- [ ] Preserve **full** original licence and copyright/attribution texts for
  each included third-party component. Do not replace them with this summary.
- [ ] Verify the exact downloaded upstream MPV APK and inspect the final
  independent APK for the actual shipped libraries.
- [ ] Record the actual native build flags/versions and determine complete
  corresponding source, patches and build scripts for GPL/LGPL components.
- [ ] Make the required corresponding source available alongside the signed
  APK under a compliant distribution method; a first-party-only repository
  source ZIP is not automatically sufficient.
- [ ] Review AndroidX and NDK runtime licence notices and any statically
  linked native dependencies not yet inventoried.

No user media, paid-stream access, signing keys, passwords, tokens or device
bug reports are included in this inventory.
