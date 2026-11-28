# Collect factual redistribution evidence for the exact user-tested M05e APK.
# READ-ONLY with respect to the APK, native dependencies, source and signing keys.
# Creates a separate, locally reviewable evidence ZIP under dist/.
[CmdletBinding()]
param(
    [string]$ApkPath,
    [string]$NativeDepsRoot,
    [string]$UpstreamMpvApkPath
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if ([string]::IsNullOrWhiteSpace($ApkPath)) {
    $ApkPath = Join-Path $project 'dist\github-m05e\PersonalMedia-M05e-arm64-v200012-20261128-203247.apk'
}
if ([string]::IsNullOrWhiteSpace($NativeDepsRoot)) {
    $NativeDepsRoot = Join-Path $project 'native-deps\installed\pm-arm64-android'
}
if ([string]::IsNullOrWhiteSpace($UpstreamMpvApkPath)) {
    $UpstreamMpvApkPath = Join-Path $project 'vendor-lab\mpv-official\mpv-android-2026-09-17-universal.apk'
}

$expectedApkHash = '5799394F84769EEF6E5BD2895C4E828C7B494543899D46C12191668DCC6816D1'
$recordedMpvHash = 'C3B505E45B919B767B9867E7F0D16FD823D77BC7C9A6E6B181B80EA60C018A70'

function Get-ZipNativeEntries {
    param([Parameter(Mandatory = $true)][string]$Path)
    $result = @()
    $archive = [System.IO.Compression.ZipFile]::OpenRead($Path)
    try {
        foreach ($entry in $archive.Entries) {
            if ($entry.FullName -notmatch '^lib/[^/]+/[^/]+\.so$') { continue }
            $entryStream = $entry.Open()
            $sha = [System.Security.Cryptography.SHA256]::Create()
            try {
                $bytes = $sha.ComputeHash($entryStream)
                $hash = ([System.BitConverter]::ToString($bytes)).Replace('-', '')
            } finally {
                $sha.Dispose()
                $entryStream.Dispose()
            }
            $result += [pscustomobject]@{
                Entry = $entry.FullName
                Bytes = $entry.Length
                SHA256 = $hash
            }
        }
    } finally {
        $archive.Dispose()
    }
    return @($result | Sort-Object Entry)
}

$apk = (Resolve-Path -LiteralPath $ApkPath -ErrorAction Stop).Path
$actualApkHash = (Get-FileHash -LiteralPath $apk -Algorithm SHA256).Hash
if ($actualApkHash -ne $expectedApkHash) {
    throw "APK checksum mismatch. Expected $expectedApkHash; found $actualApkHash. No audit ZIP created."
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$apkNative = @(Get-ZipNativeEntries -Path $apk)
foreach ($name in @('lib/arm64-v8a/libpersonalmedia.so', 'lib/arm64-v8a/libmpv.so')) {
    if ($name -notin @($apkNative | ForEach-Object { $_.Entry })) {
        throw "The exact APK is missing required native library $name"
    }
}
foreach ($item in $apkNative) {
    if (-not $item.Entry.StartsWith('lib/arm64-v8a/', [System.StringComparison]::Ordinal)) {
        throw "Unexpected ABI in exact APK: $($item.Entry)"
    }
}

$mpvRecord = [ordered]@{
    ExpectedSHA256 = $recordedMpvHash
    Found = $false
    SHA256 = $null
    MatchesRecordedHash = $null
    SourceRelease = 'https://github.com/mpv-android/mpv-android/releases/tag/2026-09-17'
}
$upstreamEntries = @()
if (Test-Path -LiteralPath $UpstreamMpvApkPath -PathType Leaf) {
    $mpvRecord.Found = $true
    $mpvRecord.SHA256 = (Get-FileHash -LiteralPath $UpstreamMpvApkPath -Algorithm SHA256).Hash
    $mpvRecord.MatchesRecordedHash = ($mpvRecord.SHA256 -eq $recordedMpvHash)
    $upstreamEntries = @(Get-ZipNativeEntries -Path $UpstreamMpvApkPath)
}

# Compare library bytes without extracting or rewriting either APK. An upstream
# entry match is evidence of identity, not proof of licence compliance.
$comparisons = @()
foreach ($item in $apkNative) {
    $candidate = @($upstreamEntries | Where-Object { $_.Entry -eq $item.Entry } | Select-Object -First 1)
    $comparisons += [pscustomobject]@{
        Entry = $item.Entry
        PresentInUpstreamMpvApk = ($candidate.Count -gt 0)
        IdenticalToUpstreamEntry = if ($candidate.Count -gt 0) { $item.SHA256 -eq $candidate[0].SHA256 } else { $null }
    }
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$outputDir = Join-Path $project ("dist\m05e-redistribution-evidence-$stamp")
if (Test-Path -LiteralPath $outputDir) { throw "Output already exists: $outputDir" }
$copyrightRoot = Join-Path $outputDir 'installed-copyrights'
New-Item -ItemType Directory -Path $copyrightRoot -Force | Out-Null

$notices = @()
$missing = @()
$informational = @()
$sharePath = Join-Path $NativeDepsRoot 'share'
if (-not (Test-Path -LiteralPath $sharePath -PathType Container)) {
    $missing += 'Native-deps share directory unavailable; no installed copyright texts collected.'
} else {
    $dirs = @(Get-ChildItem -LiteralPath $sharePath -Directory | Where-Object {
        $_.Name -in @('libtorrent', 'openssl', 'boost') -or
        $_.Name -like 'boost-*' -or $_.Name -like 'boost_*'
    } | Sort-Object Name)
    foreach ($dir in $dirs) {
        $source = Join-Path $dir.FullName 'copyright'
        if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
            if ($dir.Name -like 'boost_*') {
                # vcpkg/Boost CMake target aliases; the actual hyphenated
                # boost-* ports carry their own copyright files.
                $informational += "Boost CMake target directory (no separate notice): $($dir.Name)"
            } elseif ($dir.Name -eq 'boost-uninstall') {
                # vcpkg's empty, build-system-only uninstall helper (MIT),
                # not a runtime library. See ports/boost-uninstall/vcpkg.json.
                $informational += 'vcpkg Boost uninstall helper is an empty package; no runtime copyright file.'
            } elseif ($dir.Name -notin @('boost', 'boost-1.92.0')) {
                $missing += "No copyright file for installed package $($dir.Name)"
            }
            continue
        }
        $dest = Join-Path $copyrightRoot ($dir.Name + '.txt')
        Copy-Item -LiteralPath $source -Destination $dest -ErrorAction Stop
        $spdxPath = Join-Path $dir.FullName 'vcpkg.spdx.json'
        $portName = $null
        $portVersion = $null
        $licenseDeclared = $null
        if (Test-Path -LiteralPath $spdxPath -PathType Leaf) {
            try {
                $spdx = Get-Content -LiteralPath $spdxPath -Raw | ConvertFrom-Json
                $port = @($spdx.packages | Where-Object { $_.SPDXID -eq 'SPDXRef-port' } | Select-Object -First 1)
                if ($port.Count -gt 0) {
                    $portName = $port[0].name
                    $portVersion = $port[0].versionInfo
                    $licenseDeclared = $port[0].licenseDeclared
                }
            } catch {
                $missing += "Could not parse vcpkg SPDX metadata for $($dir.Name)"
            }
        }
        $notices += [pscustomobject]@{
            Package = $dir.Name
            VcpkgPort = $portName
            VcpkgVersion = $portVersion
            SpdxLicenseDeclared = $licenseDeclared
            File = "installed-copyrights/$($dir.Name).txt"
            SHA256 = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
        }
    }
}
foreach ($required in @('libtorrent', 'openssl')) {
    if ($required -notin @($notices | ForEach-Object { $_.Package })) {
        $missing += "Required $required installed copyright file was not collected."
    }
}
if (@($notices | Where-Object { $_.Package -like 'boost-*' -or $_.Package -like 'boost_*' }).Count -eq 0) {
    $missing += 'No Boost module-level installed copyright files were collected.'
}

$report = [ordered]@{
    Status = 'EVIDENCE ONLY - NOT A COMPLETE CORRESPONDING-SOURCE OR LICENCE DISTRIBUTION'
    ApkFile = [System.IO.Path]::GetFileName($apk)
    ApkSHA256 = $actualApkHash
    ExpectedApkSHA256 = $expectedApkHash
    LibraryInventory = $apkNative
    UpstreamMpvArchive = $mpvRecord
    LibraryByteComparisons = $comparisons
    InstalledCopyrightFiles = $notices
    InformationalPackageDirectories = $informational
    MissingEvidence = $missing
    RemainingTasks = @(
        'Collect exact corresponding source for the complete GPL-covered combined APK, including build scripts and patches.',
        'Collect all relevant upstream MPV/FFmpeg plus statically linked dependencies copyright and licence texts.',
        'Verify libtorrent/Boost/OpenSSL static link licences and source availability.',
        'Determine AndroidX and Android NDK runtime licence/notice obligations.',
        'Have final release notes point recipients to complete source and notices; review before publication.'
    )
}
$jsonPath = Join-Path $outputDir 'evidence.json'
$report | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $jsonPath -Encoding UTF8

$readme = @'
# M05e redistribution evidence — NOT publication clearance

This folder contains hashes and native library inventory of the exact M05e
independently signed APK plus copies of available installed vcpkg copyright
files. SHA-256 checks are factual records; they are not compliance certificates.

The report does NOT contain the complete GPL corresponding source, all upstream
licences, configuration scripts and patches. It does not include a compiled APK.
It does not copy signing keys, passwords or account data. However, REVIEW ALL
FILES MANUALLY BEFORE SHARING OR UPLOADING ANYWHERE.

The GitHub M05e Release must remain a draft until all outstanding obligations
are resolved, and the exact binary/source/notice set has been reviewed.

See docs/M05E_NATIVE_REDISTRIBUTION.md in the PersonalMedia repository.
'@
$readme | Set-Content -LiteralPath (Join-Path $outputDir 'README.md') -Encoding UTF8
$archivePath = "$outputDir.zip"
Compress-Archive -LiteralPath $outputDir -DestinationPath $archivePath -CompressionLevel Optimal -ErrorAction Stop

Write-Host "PASS: exact signed M05e APK SHA-256 verified: $actualApkHash" -ForegroundColor Green
Write-Host "ARM64 libraries inventoried: $($apkNative.Count)" -ForegroundColor Cyan
Write-Host "Installed copyright texts copied: $($notices.Count)" -ForegroundColor Cyan
Write-Host "Build-system/alias directories classified separately: $($informational.Count)" -ForegroundColor Cyan
if ($mpvRecord.Found) {
    Write-Host "Upstream mpv-android APK matches recorded hash: $($mpvRecord.MatchesRecordedHash)" -ForegroundColor Cyan
} else {
    Write-Warning 'Upstream mpv-android APK not found at the supplied path; provenance comparison incomplete.'
}
if ($missing.Count -gt 0) {
    Write-Warning "$($missing.Count) missing evidence items; inspect evidence.json."
}
Write-Host "Evidence ZIP created: $archivePath" -ForegroundColor Green
Write-Warning 'NOT a complete licence or corresponding-source bundle. Do NOT publish M05e based on this report alone.'
