# M05e: compare the exact candidate-manifest source snapshot to PR #7's merge.
# Read-only against the existing PersonalMedia project and signed APK.
# Runs on Windows PowerShell 5.1. Outputs only file names and hashes to dist/.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$ManifestPath
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$projectPrefix = $project.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
$manifestFile = (Resolve-Path -LiteralPath $ManifestPath).Path
$manifest = Get-Content -LiteralPath $manifestFile -Raw | ConvertFrom-Json
$expectedApkSha256 = '5799394F84769EEF6E5BD2895C4E828C7B494543899D46C12191668DCC6816D1'
$referenceCommit = '7e96b4896f699f7b640027480481af4080ada839'
$repository = 'beyond-grid-live-edge/PersonalMedia-Android-Native'

if ($manifest.ExactApkSHA256 -ne $expectedApkSha256 -or
    $manifest.SourceVersionDeclared -notmatch '200012' -or
    -not $manifest.FirstPartySourceIncluded -or
    @($manifest.FirstPartyFiles).Count -lt 1) {
    throw 'Not the expected user-tested M05e first-party source manifest.'
}

$seen = @{}
foreach ($file in $manifest.FirstPartyFiles) {
    $relative = [string]$file.Path
    if ([string]::IsNullOrWhiteSpace($relative) -or
        $relative.StartsWith('/') -or $relative.StartsWith('\') -or
        $relative -match '^[A-Za-z]:' -or
        $relative -match '(^|[/\\])\.\.([/\\]|$)' -or
        $relative -match '[\\]' -or
        $seen.ContainsKey($relative) -or
        ([string]$file.SHA256) -notmatch '^[A-Fa-f0-9]{64}$') {
        throw "Invalid or repeated source manifest path/hash: $relative"
    }
    $seen[$relative] = $true
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$reportDir = Join-Path $project "dist\m05e-source-comparison-$stamp"
if (Test-Path -LiteralPath $reportDir) { throw "Report directory already exists: $reportDir" }
New-Item -ItemType Directory -Path $reportDir -Force | Out-Null
$archiveFile = Join-Path $reportDir 'pr7-merge-reference.zip'
$sourceUrl = "https://codeload.github.com/$repository/zip/$referenceCommit"

Write-Host "Downloading pinned GitHub source at PR #7 merge $referenceCommit..." -ForegroundColor Cyan
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Invoke-WebRequest -Uri $sourceUrl -OutFile $archiveFile -UseBasicParsing -TimeoutSec 600 -ErrorAction Stop
if ((Get-Item -LiteralPath $archiveFile).Length -lt 1024) {
    throw 'GitHub archive was implausibly small.'
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-EntrySha256 {
    param([Parameter(Mandatory = $true)]$Entry)
    $stream = $Entry.Open()
    $hasher = [Security.Cryptography.SHA256]::Create()
    try {
        return ([BitConverter]::ToString($hasher.ComputeHash($stream))).Replace('-', '')
    } finally {
        $hasher.Dispose()
        $stream.Dispose()
    }
}

function Test-OnlyLineEndingsDiffer {
    param(
        [Parameter(Mandatory = $true)][string]$LocalFile,
        [Parameter(Mandatory = $true)]$Entry
    )

    # Only compare reasonably sized UTF-8 source files, never compressed/binary assets.
    $extension = [IO.Path]::GetExtension($LocalFile).ToLowerInvariant()
    $textExtensions = @(
        '.kt', '.kts', '.cpp', '.c', '.h', '.hpp', '.java', '.xml', '.md',
        '.txt', '.ps1', '.py', '.bat', '.cmd', '.pro', '.properties',
        '.yml', '.yaml', '.json', '.toml', '.gitignore', '.gradlew'
    )
    if ($extension -notin $textExtensions -and
        [IO.Path]::GetFileName($LocalFile) -ne 'gradlew') { return $false }
    if ((Get-Item -LiteralPath $LocalFile).Length -gt 10000000 -or
        $Entry.Length -gt 10000000) { return $false }

    $stream = $null
    $reader = $null
    try {
        $utf8 = [Text.UTF8Encoding]::new($false, $true)
        $localText = [IO.File]::ReadAllText($LocalFile, $utf8)
        $stream = $Entry.Open()
        $reader = [IO.StreamReader]::new($stream, $utf8, $true)
        $referenceText = $reader.ReadToEnd()
        $localNormal = $localText.Replace("`r`n", "`n").Replace("`r", "`n")
        $referenceNormal = $referenceText.Replace("`r`n", "`n").Replace("`r", "`n")
        return $localNormal -ceq $referenceNormal
    } catch {
        return $false
    } finally {
        if ($null -ne $reader) { $reader.Dispose() }
        elseif ($null -ne $stream) { $stream.Dispose() }
    }
}

$archive = [IO.Compression.ZipFile]::OpenRead($archiveFile)
$results = @()
try {
    $entries = @{}
    $archiveRoot = $null
    foreach ($entry in $archive.Entries) {
        $path = $entry.FullName.Replace('\', '/')
        if ($path.StartsWith('/') -or $path -match '^[A-Za-z]:' -or
            $path -match '(^|/)\.\.(/|$)') {
            throw "Unsafe entry in reference source ZIP: $path"
        }
        $slash = $path.IndexOf('/')
        if ($slash -lt 1) { throw "Malformed GitHub source ZIP entry: $path" }
        $root = $path.Substring(0, $slash)
        if ($null -eq $archiveRoot) { $archiveRoot = $root }
        if ($root -ne $archiveRoot) { throw 'Unexpected mixed archive roots.' }
        $relative = $path.Substring($slash + 1)
        if ([string]::IsNullOrEmpty($relative) -or $relative.EndsWith('/')) { continue }
        if ($entries.ContainsKey($relative)) { throw "Duplicate GitHub ZIP path: $relative" }
        $entries[$relative] = $entry
    }
    if (-not $archiveRoot.EndsWith($referenceCommit, [StringComparison]::OrdinalIgnoreCase)) {
        throw "GitHub source archive root did not identify pinned commit: $archiveRoot"
    }

    foreach ($file in $manifest.FirstPartyFiles) {
        $relative = [string]$file.Path
        $manifestHash = ([string]$file.SHA256).ToUpperInvariant()
        $localPath = Join-Path $project ($relative.Replace('/', [IO.Path]::DirectorySeparatorChar))
        $localHash = $null
        $referenceHash = $null
        $status = $null

        if (-not (Test-Path -LiteralPath $localPath -PathType Leaf)) {
            $status = 'LOCAL_MISSING'
        } else {
            $item = Get-Item -LiteralPath $localPath
            $hasReparsePoint = ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
            $ancestor = $item.Directory
            while (-not $hasReparsePoint -and $null -ne $ancestor -and
                $ancestor.FullName.StartsWith($projectPrefix, [StringComparison]::OrdinalIgnoreCase)) {
                $hasReparsePoint = ($ancestor.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
                $ancestor = $ancestor.Parent
            }
            if ($hasReparsePoint) {
                $status = 'LOCAL_SYMLINK'
            } else {
                $localHash = (Get-FileHash -LiteralPath $localPath -Algorithm SHA256).Hash
                if ($localHash -ne $manifestHash) { $status = 'LOCAL_CHANGED_SINCE_MANIFEST' }
            }
        }

        if ($entries.ContainsKey($relative)) {
            $reference = $entries[$relative]
            $referenceHash = Get-EntrySha256 -Entry $reference
            if ($null -eq $status) {
                if ($manifestHash -eq $referenceHash) {
                    $status = 'EXACT_MATCH'
                } elseif (Test-OnlyLineEndingsDiffer -LocalFile $localPath -Entry $reference) {
                    $status = 'LINE_ENDINGS_ONLY'
                } else {
                    $status = 'CONTENT_DIFFERENT'
                }
            }
        } elseif ($null -eq $status) {
            $status = 'NOT_IN_REFERENCE'
        }

        $results += [pscustomobject]@{
            Path = $relative
            Status = $status
            ManifestSHA256 = $manifestHash
            CurrentLocalSHA256 = $localHash
            GitHubReferenceSHA256 = $referenceHash
        }
    }
} finally {
    $archive.Dispose()
}

$counts = [ordered]@{}
foreach ($group in @($results | Group-Object Status | Sort-Object Name)) {
    $counts[$group.Name] = $group.Count
}
$report = [ordered]@{
    Status = 'SOURCE COMPARISON ONLY - NOT BINARY CORRESPONDENCE OR LICENCE CLEARANCE'
    ReferenceRepository = $repository
    ReferenceCommit = $referenceCommit
    ReferenceArchiveUrl = $sourceUrl
    ReferenceArchiveSHA256 = (Get-FileHash -LiteralPath $archiveFile -Algorithm SHA256).Hash
    SourceManifest = $manifestFile
    ManifestApkSHA256 = $expectedApkSha256
    ManifestFileCount = @($manifest.FirstPartyFiles).Count
    Counts = $counts
    Files = $results
    Limitations = @(
        'A matching local source snapshot and GitHub revision does not prove either source snapshot compiled into the signed APK.',
        'Only the files in candidate-manifest.json are compared; source/build files missing from that list are not validated.',
        'Native and transitive dependencies, patches, notices and a complete rebuilding procedure remain separately unverified.',
        'LINE_ENDINGS_ONLY means textual newlines normalize to the same content but the distributed source bytes still differ.'
    )
}
$jsonOut = Join-Path $reportDir 'comparison-report.json'
$csvOut = Join-Path $reportDir 'comparison-files.csv'
$report | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $jsonOut -Encoding UTF8
$results | Export-Csv -LiteralPath $csvOut -NoTypeInformation -Encoding UTF8

Write-Host 'Completed M05e source-to-GitHub revision comparison (no project source files changed).' -ForegroundColor Green
foreach ($name in $counts.Keys) { Write-Host "  $name : $($counts[$name])" }
Write-Host "Report: $jsonOut" -ForegroundColor Cyan
Write-Host "Details: $csvOut" -ForegroundColor Cyan
Write-Warning 'This is NOT proof of exact source-to-APK correspondence or redistribution compliance.'
