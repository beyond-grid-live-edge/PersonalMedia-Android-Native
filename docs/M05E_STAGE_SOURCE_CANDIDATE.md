# M05e: corresponding-source candidate collection — NOT release approval

The user-tested M05e standalone APK is signed and functioning. Its exact
SHA-256 is `5799394F84769EEF6E5BD2895C4E828C7B494543899D46C12191668DCC6816D1`.

The GitHub Release should remain a **draft** while we assemble and review
third-party notices and the corresponding source for the combined GPL-covered
APK. The GNU GPLv3 includes source and scripts used to generate, install and
run relevant object code in its corresponding-source definition. See also
[FFmpeg's redistribution guidance](https://ffmpeg.org/legal.html).

This script stages a **candidate** from identified sources without rebuilding,
re-signing or publishing the app. Even a successful run does **not** prove that
the candidate rebuilds the APK, contains every dependency, or satisfies all
third-party licensing conditions.

## Run on the Windows ARM64 VM

Once `tools/M05e-Stage-Corresponding-Source-Candidate.ps1` has been reviewed
and added to your existing PersonalMedia project:

```powershell
cd "C:\Users\OseasyVM\Downloads\PersonalMedia"

Unblock-File -LiteralPath '.\tools\M05e-Stage-Corresponding-Source-Candidate.ps1'
Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned

.\tools\M05e-Stage-Corresponding-Source-Candidate.ps1 `
    -IncludeLocalSource `
    -DownloadUpstream
```

This will fetch seven upstream source ZIPs from GitHub. Depending on your
connection, allow time and disk space for the archives and the resulting
candidate ZIP. **Do not publish or upload the candidate ZIP yet.**

If you only want a local metadata/source-inventory dry run, omit the switches.
To use a different APK or dependency prefix, pass `-ApkPath` and/or
`-NativeDepsRoot` explicitly. The script refuses any APK whose SHA-256 does
not match the original tested M05e file.

## What the script copies or downloads

| Source | Behaviour |
| --- | --- |
| PersonalMedia source | With `-IncludeLocalSource`, copies an allow-listed snapshot of Kotlin, C++, Java, Android resources, manifest, selected Gradle files, native build scripts, GitHub Action workflow, `LICENSE` and `THIRD_PARTY_NOTICES.md` |
| Native dependencies | Reads `PM_STR5C_BUILD_INFO.json` to validate Android API 26, NDK `27.0.12077973`, c++_static and the **exact vcpkg commit**; copies installed Boost/libtorrent/OpenSSL copyright files |
| MPV source | With `-DownloadUpstream`, fetches official full-commit source archives for `mpv-android`, `mpv`, FFmpeg, dav1d, libass and libplacebo |
| vcpkg source/build recipes | Downloads the official vcpkg repository at the exact commit recorded in the imported cloud dependency artifact |

Source commits for the six MPV-related archives are pinned to the
[mpv-android 2026-09-17 upstream release](https://github.com/mpv-android/mpv-android/releases/tag/2026-09-17).
Only repository *source archives* are downloaded. They are not executed.

The output goes to `dist\m05e-source-candidate-<date>-<time>\` and a ZIP of
that directory, with `candidate-manifest.json`. The manifest records each
source archive URL, full commit SHA, download result, actual SHA-256, copied
first-party file hashes and unresolved requirements.

The collector now warns explicitly if `LICENSE` or `THIRD_PARTY_NOTICES.md`
is missing from the local project. The user's first collection on
2026-11-28 predates this check and did **not** include either document.
Do not alter an existing manifest or candidate ZIP by hand; restore the
documents and generate a new snapshot if they are needed in that snapshot.
For the separate hash comparison of the original 144-file snapshot, see
[`M05E_COMPARE_GITHUB_SOURCE.md`](M05E_COMPARE_GITHUB_SOURCE.md).

## Important privacy and accuracy notes

The collector deliberately does **not** copy APK/AAB binaries, `.p12` or
other keystores, private keys, signing passwords, `local.properties`, native
compiled archives, cache directories, device reports or user media. A source
directory can still contain hard-coded secrets or third-party assets. **Review
every file and the manifest manually before sharing anything.**

The local source snapshot may differ from the source actually used to build
the previously signed APK. A matching version number and Git commit **do not
prove** source-to-binary correspondence, especially if overlay files or
uncommitted edits were present. The manifest explicitly records this as
unverified and, when applicable, whether the Git working tree was dirty.

## Expected unresolved items

- Original source and build configuration for libtorrent 2.1.2, OpenSSL
  3.6.5 and Boost 1.92.0, beyond the vcpkg port recipes/patches. Verify
  exact source hashes and patches against the cloud-built static archives.
- MPV upstream's additional dependencies not yet archived here: mbedTLS,
  libxml2, fontconfig, FreeType, FriBidi, HarfBuzz, libunibreak, Lua and curl.
- AndroidX, NDK and other applicable licence/notice records.
- Full provenance and build/install scripts for the *actual* combined APK,
  including modified first-party source and any staged third-party patches.

## What to send for the next review

**Send `candidate-manifest.json` first, not the large ZIP.** It identifies
which source archives were obtained, what is still missing and whether your
working tree may have drifted since the tested APK. It contains file names
and hashes but should still be reviewed before sharing. We can decide which
specific source files or archives to review next.

This is an engineering reproducibility checklist, not legal advice or a
compliance certificate.
