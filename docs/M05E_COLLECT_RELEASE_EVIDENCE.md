# M05e redistribution evidence collector (Windows)

This read-only audit helps prepare, but **does not complete**, the licensing
review for the signed standalone ARM64 APK. It does not rebuild or re-sign the
app, alter the Play Console, publish a GitHub Release, or touch your `.p12` key.

## Run from your PersonalMedia project

In a new PowerShell session:

```powershell
cd "C:\Users\OseasyVM\Downloads\PersonalMedia"

# First review the downloaded script. If it is blocked because the ZIP was
# downloaded from the internet, unblock ONLY this file (not the whole folder).
Unblock-File -LiteralPath '.\tools\M05e-Collect-Redistribution-Evidence.ps1'
Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned

.\tools\M05e-Collect-Redistribution-Evidence.ps1
```

The script specifically checks the signed file:

`dist\github-m05e\PersonalMedia-M05e-arm64-v200012-20261128-203247.apk`

against its recorded SHA-256:

`5799394F84769EEF6E5BD2895C4E828C7B494543899D46C12191668DCC6816D1`

It stops rather than silently accepting a different APK. If your Windows
project stores the **same** APK somewhere else, pass its explicit path:

```powershell
.\tools\M05e-Collect-Redistribution-Evidence.ps1 `
  -ApkPath 'C:\path\to\exact\PersonalMedia-M05e-arm64-v200012-20261128-203247.apk'
```

You can likewise override `-NativeDepsRoot` and `-UpstreamMpvApkPath` if you
moved their directories.

## What it collects

It creates a new folder and ZIP under `dist\m05e-redistribution-evidence-*`:

| Output | Purpose |
| --- | --- |
| `evidence.json` | SHA-256 of exact APK, shipped `.so` names, SHA-256 of every ARM64 `.so`, optionally compares `.so` byte hashes with the official upstream mpv-android APK |
| `installed-copyrights/*.txt` | Copies unmodified installed vcpkg copyright files for libtorrent, OpenSSL and available Boost modules; inventories versions and SPDX fields where present |
| `README.md` | Explains that this is incomplete evidence, **not** a redistributable corresponding-source archive |

`InformationalPackageDirectories` reports Boost CMake target aliases (such as
`boost_asio`) and the vcpkg `boost-uninstall` build helper separately, instead
of presenting each as a missing runtime licence. This classification reflects
the 28 November audit; verify it against your installed ports if they change.
`MissingEvidence` is still used for actual absent required copyright files.
Even a zero `MissingEvidence` count is **not** licence/source clearance.

All original APKs, native libraries, installed vcpkg files and keys are left
unchanged. No credentials, device bug reports or media files are deliberately
collected. **Review the generated ZIP before sharing it.** In particular,
never include the private signing keystore or passwords.

If the upstream MPV APK is not in `vendor-lab\mpv-official`, the report notes
that the byte comparison could not be done. A matching hash only establishes
identity with the locally recorded provenance hash; it does not independently
authenticate the upstream release or establish licence compliance.

## Outstanding work before publishing GitHub M05e

1. Review `evidence.json` for missing copyright files and any unexpected APK
   libraries. Resolve differences with the exact user-tested binary.
2. Obtain **complete source** and build/install scripts for the GPL-covered
   combination, pinned to the shipped MPV, FFmpeg, first-party and native
   dependencies, including patches and generated build options as applicable.
3. Collect and check complete licence/notice texts for MPV, FFmpeg, upstream
   native libraries, libtorrent/Boost/OpenSSL, AndroidX and the NDK runtime.
4. Review source-distribution and licence-compatibility obligations for the
   actual combined binary; publish appropriate source/notice assets and links
   for recipients *before or together with* the APK, as required.
5. Only then reassess the saved GitHub M05e Release draft.

This is a technical audit aid, not a legal clearance opinion. The
[GNU GPLv3](https://www.gnu.org/licenses/gpl-3.0.en.html) and
[FFmpeg legal guidance](https://ffmpeg.org/legal.html) explain why notices
alone are insufficient for relevant combined binaries.
