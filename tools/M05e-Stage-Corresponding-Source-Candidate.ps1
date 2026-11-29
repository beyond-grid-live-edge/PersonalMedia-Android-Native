# M05e: preserve an auditable, REVIEW-ONLY candidate source snapshot.
# Never publishes, rebuilds or re-signs an APK. Windows PowerShell 5.1 compatible.
[CmdletBinding()]
param(
    [string]$ApkPath,
    [string]$NativeDepsRoot,
    [switch]$IncludeLocalSource,
    [switch]$DownloadUpstream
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

$expectedApkHash = '5799394F84769EEF6E5BD2895C4E828C7B494543899D46C12191668DCC6816D1'
$apk = (Resolve-Path -LiteralPath $ApkPath -ErrorAction Stop).Path
$apkHash = (Get-FileHash -LiteralPath $apk -Algorithm SHA256).Hash
if ($apkHash -ne $expectedApkHash) {
    throw "Refusing different APK. Expected $expectedApkHash; got $apkHash."
}

$gradleFile = Join-Path $project 'app\build.gradle.kts'
$gradleContent = Get-Content -LiteralPath $gradleFile -Raw
if ($gradleContent -notmatch 'versionCode\s*=\s*200012\b' -or
    $gradleContent -notmatch 'versionName\s*=\s*"20\.0\.12-android-play-m05e"') {
    throw 'Current source does not declare the tested M05e version 200012; stop and inspect it.'
}

$buildInfoPath = Join-Path $NativeDepsRoot 'PM_STR5C_BUILD_INFO.json'
$info = Get-Content -LiteralPath $buildInfoPath -Raw | ConvertFrom-Json
if ($info.project -ne 'PersonalMedia-STR5C' -or
    $info.triplet -ne 'pm-arm64-android' -or
    $info.abi -ne 'arm64-v8a' -or
    $info.android_api -ne 26 -or
    $info.android_ndk -ne '27.0.12077973' -or
    $info.cxx_stl -ne 'c++_static' -or
    $info.vcpkg_commit -notmatch '^[a-fA-F0-9]{40}$') {
    throw 'Native dependency provenance does not match the recorded M05e ARM64 cloud build.'
}

# Full commit IDs come from the official mpv-android 2026-09-17 release notes.
# These six upstream snapshots are only part of that release's source graph.
$sources = @(
    [pscustomobject]@{ Name='mpv-android'; Owner='mpv-android'; Repo='mpv-android'; Revision='fdf74f6830c47dbaa8a22ac79726e8303f1db5af' },
    [pscustomobject]@{ Name='mpv'; Owner='mpv-player'; Repo='mpv'; Revision='0b7ed670f7c353dd3dd4f8ae0fc788a181a15aa6' },
    [pscustomobject]@{ Name='FFmpeg'; Owner='FFmpeg'; Repo='FFmpeg'; Revision='094a2f8a2a5e7fa64736e067de224ce28fdf5979' },
    [pscustomobject]@{ Name='dav1d'; Owner='videolan'; Repo='dav1d'; Revision='362bc1138228390a0a521ecf3af18b23c6afeb9e' },
    [pscustomobject]@{ Name='libass'; Owner='libass'; Repo='libass'; Revision='b2fe9d8770678a7b5271387d38c20657ebf3429a' },
    [pscustomobject]@{ Name='libplacebo'; Owner='haasn'; Repo='libplacebo'; Revision='3330a515d62139259c26239014f286e233bd3a5c' },
    [pscustomobject]@{ Name='vcpkg'; Owner='microsoft'; Repo='vcpkg'; Revision=([string]$info.vcpkg_commit) }
)

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$outputDir = Join-Path $project "dist\m05e-source-candidate-$stamp"
if (Test-Path -LiteralPath $outputDir) { throw "Source candidate exists already: $outputDir" }
New-Item -ItemType Directory -Path $outputDir -ErrorAction Stop | Out-Null
$sourceDir = Join-Path $outputDir 'first-party-source'
$archivesDir = Join-Path $outputDir 'upstream-source-archives'
$noticesDir = Join-Path $outputDir 'installed-copyrights'
New-Item -ItemType Directory -Path $archivesDir, $noticesDir -Force | Out-Null

$warnings = @()
$copiedFiles = @()
$noticeFiles = @()
$downloaded = @()

if ($IncludeLocalSource) {
    New-Item -ItemType Directory -Path $sourceDir -Force | Out-Null
    # Explicit allow-list. No entire project tree, private keystore, Gradle
    # caches, jniLibs, native-deps, vendor-lab, generated build or bug reports.
    $allowed = @(
        'app/src/main/java', 'app/src/main/cpp', 'app/src/main/res',
        'app/src/main/assets', 'app/src/main/AndroidManifest.xml', 'app/src/test',
        'app/build.gradle.kts', 'app/proguard-rules.pro',
        'build.gradle.kts', 'settings.gradle.kts', 'gradlew', 'gradlew.bat',
        'gradle/wrapper/gradle-wrapper.properties', 'gradle/libs.versions.toml',
        'LICENSE', 'THIRD_PARTY_NOTICES.md', '.gitignore', 'README.md',
        'tools/STR5B-triplets',
        'tools/STR5B-Build-Libtorrent.ps1',
        'tools/STR5C-Build-With-Cloud-Libraries.ps1',
        'tools/STR5C-Install-GitHub-Dependencies.ps1',
        'tools/STR5C-Package-Dependencies.py',
        'tools/M05e-Build-Signed-Independent-Apk.ps1',
        'tools/Install-OfficialMpv.ps1',
        '.github/workflows/personalmedia-android-libtorrent.yml'
    )
    $projectPrefix = $project.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
    $blockedFileExtensions = @('.p12', '.pfx', '.jks', '.keystore', '.key', '.pem', '.apk', '.aab', '.so', '.a')
    foreach ($relative in $allowed) {
        $sourcePath = Join-Path $project $relative
        if (-not (Test-Path -LiteralPath $sourcePath)) { continue }
        $item = Get-Item -LiteralPath $sourcePath
        $files = if ($item.PSIsContainer) {
            @(Get-ChildItem -LiteralPath $sourcePath -File -Recurse -ErrorAction Stop)
        } else { @($item) }
        foreach ($file in $files) {
            if (-not $file.FullName.StartsWith($projectPrefix, [StringComparison]::OrdinalIgnoreCase)) {
                $warnings += "Skipped file outside source project: $($file.Name)"
                continue
            }
            $subpath = $file.FullName.Substring($projectPrefix.Length).Replace('\', '/')
            $hasReparsePoint = ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
            $ancestor = $file.Directory
            while (-not $hasReparsePoint -and $null -ne $ancestor -and
                $ancestor.FullName.StartsWith($projectPrefix, [StringComparison]::OrdinalIgnoreCase)) {
                $hasReparsePoint = ($ancestor.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
                $ancestor = $ancestor.Parent
            }
            if ($hasReparsePoint -or
                $subpath -match '(?i)(^|/)(jniLibs|third_party|build|\.git|\.gradle|\.cxx)(/|$)' -or
                $subpath -match '(?i)(^|/)(\.env(?:\..*)?|local\.properties)$' -or
                $file.Extension.ToLowerInvariant() -in $blockedFileExtensions -or
                $file.Length -gt 10000000) {
                $warnings += "Skipped source candidate file (excluded type/size): $subpath"
                continue
            }
            $dest = Join-Path $sourceDir ($subpath.Replace('/', [IO.Path]::DirectorySeparatorChar))
            $parent = Split-Path -Path $dest -Parent
            if (-not (Test-Path -LiteralPath $parent)) {
                New-Item -ItemType Directory -Force -Path $parent | Out-Null
            }
            Copy-Item -LiteralPath $file.FullName -Destination $dest -ErrorAction Stop
            $copiedFiles += [pscustomobject]@{
                Path = $subpath
                Bytes = $file.Length
                SHA256 = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
            }
        }
    }
    if ($copiedFiles.Count -eq 0) { $warnings += 'No first-party source files were copied.' }
    foreach ($requiredDocument in @('LICENSE', 'THIRD_PARTY_NOTICES.md')) {
        if ($requiredDocument -notin @($copiedFiles | ForEach-Object { $_.Path })) {
            $warnings += "Required distribution document absent from the local source snapshot: $requiredDocument"
        }
    }
} else {
    $warnings += 'First-party source snapshot omitted: -IncludeLocalSource not used.'
}

$shareRoot = Join-Path $NativeDepsRoot 'share'
if (Test-Path -LiteralPath $shareRoot -PathType Container) {
    foreach ($dir in @(Get-ChildItem -LiteralPath $shareRoot -Directory | Where-Object {
        $_.Name -in @('libtorrent', 'openssl') -or $_.Name -like 'boost-*'
    })) {
        $copyright = Join-Path $dir.FullName 'copyright'
        if (-not (Test-Path -LiteralPath $copyright -PathType Leaf)) { continue }
        $dest = Join-Path $noticesDir ($dir.Name + '.txt')
        Copy-Item -LiteralPath $copyright -Destination $dest -ErrorAction Stop
        $noticeFiles += [pscustomobject]@{
            Package = $dir.Name
            SHA256 = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
        }
    }
}
foreach ($required in @('libtorrent', 'openssl')) {
    if ($required -notin @($noticeFiles | ForEach-Object { $_.Package })) {
        $warnings += "Missing installed copyright file for $required"
    }
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

foreach ($src in $sources) {
    $uri = "https://codeload.github.com/$($src.Owner)/$($src.Repo)/zip/$($src.Revision)"
    $destName = "$($src.Name)-$($src.Revision.Substring(0,12)).zip"
    $destination = Join-Path $archivesDir $destName
    $ok = $false
    $sha = $null
    $errorMessage = $null
    if ($DownloadUpstream) {
        $partial = "$destination.partial"
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -Uri $uri -OutFile $partial -UseBasicParsing -TimeoutSec 600 -ErrorAction Stop
            if ((Get-Item -LiteralPath $partial).Length -lt 1024) {
                throw 'Source archive was implausibly small.'
            }
            $zip = [IO.Compression.ZipFile]::OpenRead($partial)
            try {
                if ($zip.Entries.Count -lt 10) { throw 'Source ZIP contains too few entries.' }
                foreach ($entry in $zip.Entries) {
                    $name = $entry.FullName.Replace('\', '/')
                    if ($name.StartsWith('/') -or $name -match '^[A-Za-z]:' -or
                        $name -match '(^|/)\.\.(?:/|$)') {
                        throw "Unsafe source ZIP entry: $name"
                    }
                }
            } finally { $zip.Dispose() }
            Move-Item -LiteralPath $partial -Destination $destination -ErrorAction Stop
            $sha = (Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash
            $ok = $true
        } catch {
            $errorMessage = $_.Exception.Message
            $warnings += "Could not fetch/verify source snapshot $($src.Name): $errorMessage"
            if (Test-Path -LiteralPath $partial) {
                Remove-Item -LiteralPath $partial -Force -ErrorAction SilentlyContinue
            }
        }
    } else {
        $warnings += "Source snapshot not downloaded: $($src.Name) (-DownloadUpstream not used)."
    }
    $downloaded += [pscustomobject]@{
        Name = $src.Name
        Repository = "$($src.Owner)/$($src.Repo)"
        Commit = $src.Revision
        SourceArchiveUrl = $uri
        Downloaded = $ok
        File = if ($ok) { "upstream-source-archives/$destName" } else { $null }
        SHA256 = $sha
        Error = $errorMessage
    }
}

$gitCommit = $null
$gitDirty = $null
if ((Test-Path -LiteralPath (Join-Path $project '.git')) -and
    (Get-Command git -ErrorAction SilentlyContinue)) {
    $gitCommitResult = @(& git -C $project rev-parse HEAD 2>$null)
    if ($LASTEXITCODE -eq 0 -and $gitCommitResult.Count -gt 0) {
        $gitCommit = $gitCommitResult[0]
        $status = @(& git -C $project status --porcelain 2>$null)
        if ($LASTEXITCODE -eq 0) { $gitDirty = ($status.Count -gt 0) }
    }
}

$manifest = [ordered]@{
    Status = 'INCOMPLETE SOURCE CANDIDATE - NOT REDISTRIBUTION CLEARANCE'
    ExactApkFile = [IO.Path]::GetFileName($apk)
    ExactApkSHA256 = $apkHash
    SourceVersionDeclared = '20.0.12-android-play-m05e (200012)'
    FirstPartySourceIncluded = [bool]$IncludeLocalSource
    FirstPartySourceVerifiedAgainstExactApk = $false
    FirstPartyGitRevisionIfPresent = $gitCommit
    FirstPartyGitWorkingTreeDirtyIfPresent = $gitDirty
    FirstPartyFiles = $copiedFiles
    InstalledDependencyBuild = [ordered]@{
        Triplet = $info.triplet
        Ndk = $info.android_ndk
        AndroidApi = $info.android_api
        CxxStl = $info.cxx_stl
        VcpkgCommit = $info.vcpkg_commit
    }
    InstalledCopyrightFiles = $noticeFiles
    UpstreamSources = $downloaded
    Warnings = $warnings
    StillNeeded = @(
        'Confirm snapshot of first-party sources EXACTLY matches the tested signed APK (including any applied overlays and uncommitted changes).',
        'Fetch/check source and patches for vcpkg-built libtorrent 2.1.2, Boost 1.92.0 and OpenSSL 3.6.5 against the exact vcpkg package build.',
        'Fetch/check mpv-android tag dependencies: mbedTLS, libxml2, fontconfig, FreeType, FriBidi, HarfBuzz, libunibreak, Lua and curl.',
        'Document exact native configure flags and patches, licenses and static link relationships; inspect AndroidX and NDK notices.',
        'Review all content for credentials/private material before making any source publicly downloadable.',
        'Arrange a complete, legally reviewed corresponding-source/notice distribution method before publishing the APK.'
    )
}
$manifestPath = Join-Path $outputDir 'candidate-manifest.json'
$manifest | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $manifestPath -Encoding UTF8

$readme = @'
# PersonalMedia M05e — source candidate, NOT corresponding-source clearance

This ZIP is an intermediate source-collection aid for the EXACT signed M05e
independent ARM64 APK. It is not itself guaranteed to be complete or to
reproduce the APK. Review candidate-manifest.json and resolve StillNeeded.

Included first-party files reflect the local source tree at collection time,
not a verified historical build snapshot. Git commit/version alone cannot
prove binary correspondence. The source archives are snapshots of official
upstream commits, not a proof that they include every static dependency.

NO APK, private signing keystore, media collection or local.properties is
intentionally copied. Review every included file manually for credentials,
private data and distribution rights BEFORE sharing or uploading any ZIP.

Do not publish this as a complete source bundle without reviewing all GPL
corresponding-source and third-party notice requirements.
'@
$readme | Set-Content -LiteralPath (Join-Path $outputDir 'README.md') -Encoding UTF8
$bundlePath = "$outputDir.zip"
Compress-Archive -LiteralPath $outputDir -DestinationPath $bundlePath -CompressionLevel Optimal -ErrorAction Stop

Write-Host "PASS: exact M05e APK hash $apkHash" -ForegroundColor Green
Write-Host "Local source files copied: $($copiedFiles.Count)" -ForegroundColor Cyan
Write-Host "Installed copyright texts copied: $($noticeFiles.Count)" -ForegroundColor Cyan
Write-Host "Upstream source snapshots obtained: $(@($downloaded | Where-Object { $_.Downloaded }).Count) / $($sources.Count)" -ForegroundColor Cyan
Write-Host "Source candidate ZIP: $bundlePath" -ForegroundColor Green
Write-Host "Manifest: $manifestPath" -ForegroundColor Cyan
Write-Warning 'NOT complete corresponding source. Review the manifest and all candidate files before sharing.'
