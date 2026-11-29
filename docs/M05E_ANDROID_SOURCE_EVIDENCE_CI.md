# Android M05e: collecting the vcpkg source-evidence candidate

This workflow belongs to **PersonalMedia-Android-Native only**. Do not copy it
into `PersonalMedia-HarmonyOS-Native`; that is a different project.

## Why a separate workflow?

The tested Android M05e APK contains native ARM64 code linked to libtorrent,
Boost and OpenSSL dependencies originally built on an ephemeral GitHub Actions
runner. The existing STR-5C artifact archives installed binary dependencies,
not their downloaded/patched source. The Windows VM is not expected to have
those runner-local `downloads/` or `buildtrees/` directories.

The recorded original dependency build uses:

- vcpkg commit `177e8175121536d414f405ed8b3099b325a42638`
- libtorrent 2.1.2 with **core** features only; Boost 1.92.0; OpenSSL 3.6.5
- ARM64 `pm-arm64-android`, Android API 26, NDK `27.0.12077973`
- Static dependency linkage and `c++_static`

The new source-evidence workflow reproduces those inputs in a fresh runner.
It does **not** change the Play AAB, independent APK, app build scripts,
existing dependency artifact, version code, keystore or signing identity.

## How to use (after reviewing and merging its own PR)

1. Open the Android repository's **Actions** tab.
2. Select **PersonalMedia M05e ARM64 source evidence (review only)**.
3. Choose **Run workflow** on `main`. There are no version or ABI inputs to
   accidentally change; the historical inputs are pinned in the workflow.
4. Wait for the dependency build and source packaging to finish. This can
   consume substantial runner time; no release happens automatically.
5. Download `PersonalMedia-M05e-vcpkg-arm64-source-candidate` from the workflow
   run's **Artifacts** area (retained for 14 days). Its contents include a
   candidate ZIP and `.zip.sha256` checksum sidecar.
6. Verify the ZIP's SHA-256 locally. Inspect `source-evidence-manifest.json`,
   `README-REVIEW-ONLY.txt`, patched source directories, notices and patches.
   Share **only reviewed contents** for the next audit stage.

The collector fails if expected libtorrent/OpenSSL/Boost patched sources,
downloaded source archives, or licence notices are not present. It refuses
symlinks rather than potentially including files outside the intended tree.
If it fails, preserve its error output and report it; do not weaken the checks.

## What the ZIP contains

- `patched-sources/` — vcpkg's extracted and patched buildtree source folders
- `downloaded-upstream-archives/` — original archives cached by vcpkg
- `vcpkg-port-recipes/` — port recipes/patches matching built components
- `triplets/` — the exact API-26 ARM64 triplet used for this collection
- `installed-notices/` — installed copyright and vcpkg SPDX metadata
- `source-evidence-manifest.json` — captured inputs and per-file hashes

It deliberately excludes the checked-out PersonalMedia app files, local
build logs, compiled `.a`/`.so` binaries, all signing assets and credentials.

**Not publication-ready:** the resulting artifact is *newly reconstructed
source evidence*, not an assertion that the historical M05e APK was built
from exactly these bytes. The first-party Android source, MPV/FFmpeg supporting
sources, exact configuration, licence compatibility and appropriate source
distribution still require independent review. In a public repository, Actions
artifacts may be accessible to other users; check contents before running.
