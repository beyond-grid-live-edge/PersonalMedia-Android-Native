# M05e: compare collected Windows source to GitHub PR #7 merge

The Windows PersonalMedia project was assembled from extracted project and
hotfix ZIPs, so it has no `.git` directory or Git commit associated with that
folder. This is not itself a problem, but the existing source candidate
manifest's `FirstPartyGitRevisionIfPresent` is therefore `null`.

[PR #7](https://github.com/beyond-grid-live-edge/PersonalMedia-Android-Native/pull/7)
merged the M05e source and independent-APK build workflow into `main`, with
merge revision `7e96b4896f699f7b640027480481af4080ada839`.

The new comparison tool uses the original 144-file snapshot manifest from
28 November 2026. It fetches the **pinned** GitHub source ZIP at that merge
revision and compares files without overwriting any source in your Windows
project, rebuilding, or touching the signed APK or keystore.

## Windows PowerShell steps

From the existing Windows ARM64 VM project:

```powershell
cd "C:\Users\OseasyVM\Downloads\PersonalMedia"

Invoke-WebRequest `
    -Uri "https://raw.githubusercontent.com/beyond-grid-live-edge/PersonalMedia-Android-Native/docs/m05e-redistribution-evidence-collector/tools/M05e-Compare-Source-With-GitHub.ps1" `
    -OutFile ".\tools\M05e-Compare-Source-With-GitHub.ps1"

# Read/inspect the script before running it.
Unblock-File ".\tools\M05e-Compare-Source-With-GitHub.ps1"
Set-ExecutionPolicy -Scope Process -ExecutionPolicy RemoteSigned

.\tools\M05e-Compare-Source-With-GitHub.ps1 `
    -ManifestPath ".\dist\m05e-source-candidate-20261128-214745\candidate-manifest.json"
```

It produces `dist\m05e-source-comparison-<timestamp>\comparison-report.json`
and `comparison-files.csv`. Please share **only the report JSON** initially;
its data consists of file paths and hashes rather than source code, but
review it before sharing. The fetched public GitHub ZIP stays in the local
report folder and need not be shared.

## Status meanings

| Result | Meaning |
| --- | --- |
| `EXACT_MATCH` | Current Windows bytes match both the collected manifest and the pinned GitHub revision. |
| `LINE_ENDINGS_ONLY` | Windows bytes match the manifest; the content matches GitHub after only newline normalization. |
| `CONTENT_DIFFERENT` | Windows bytes match the manifest, but source differs from GitHub beyond newline changes. |
| `NOT_IN_REFERENCE` | File was recorded in the manifest but is absent from pinned GitHub revision. |
| `LOCAL_CHANGED_SINCE_MANIFEST` | Current Windows file differs from the collected snapshot; the script cannot assert what was on disk at collection time. |
| `LOCAL_MISSING` | Current Windows project no longer has the file listed in the manifest. |
| `LOCAL_SYMLINK` | Current file is a reparse point; the tool refuses to dereference it. |

The tool compares **only** files explicitly recorded in the provided
manifest. Missing files such as `LICENSE` and `THIRD_PARTY_NOTICES.md`
in the original collection require a newer source candidate snapshot and
do not magically appear in the original 144-file comparison.

Even all `EXACT_MATCH` entries would show only that the current local source,
the historical manifest and the GitHub revision agree. They would **not**
prove which source was compiled into the signed APK. Reproducible build
evidence, native dependencies, build scripts and upstream licences remain
separate requirements before publishing the binary.

The script is intended for Windows PowerShell 5.1 and needs to be exercised
on the user's actual Windows VM; static review is not runtime verification.
