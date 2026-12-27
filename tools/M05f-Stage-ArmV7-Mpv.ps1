# Stages ONLY armeabi-v7a native MPV/FFmpeg files from the previously pinned upstream APK.
# Never creates, edits or removes arm64-v8a files.
[CmdletBinding()]
param([string]$UpstreamApk = '', [switch]$Stage)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

Add-Type -AssemblyName System.IO.Compression.FileSystem
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if ([string]::IsNullOrWhiteSpace($UpstreamApk)) {
    $UpstreamApk = Join-Path $project 'vendor-lab\mpv-official\mpv-android-2026-09-17-universal.apk'
}
$source = (Resolve-Path -LiteralPath $UpstreamApk -ErrorAction Stop).Path
$expected = 'C3B505E45B919B767B9867E7F0D16FD823D77BC7C9A6E6B181B80EA60C018A70'
$hash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
if ($hash -ne $expected) { throw "Upstream APK SHA-256 differs from the M05e-pinned source: $hash. No files changed." }

$destDir = Join-Path $project 'app\src\main\jniLibs\armeabi-v7a'
$archive = [IO.Compression.ZipFile]::OpenRead($source)
$planned = @()
try {
    $sourceEntries = @($archive.Entries | Where-Object { $_.FullName -cmatch '^lib/armeabi-v7a/lib[A-Za-z0-9_+.-]+\.so$' })
    if ($sourceEntries.Count -eq 0) { throw 'Upstream archive has no ARMv7 native libraries.' }
    $unique = @{}
    foreach ($entry in $sourceEntries) {
        $name = [IO.Path]::GetFileName($entry.FullName)
        if ($unique.ContainsKey($name)) { throw "Duplicate ARMv7 library in source APK: $name" }
        $unique[$name] = $true
        $stream = $entry.Open()
        try {
            $header = New-Object byte[] 20
            if ($stream.Read($header, 0, 20) -ne 20 -or
                $header[0] -ne 127 -or $header[1] -ne 69 -or $header[2] -ne 76 -or $header[3] -ne 70 -or
                $header[4] -ne 1 -or $header[5] -ne 1 -or
                [BitConverter]::ToUInt16($header, 18) -ne 40) {
                throw "Expected little-endian ELF32 ARM for $name"
            }
        } finally { $stream.Dispose() }
        $dest = Join-Path $destDir $name
        if (Test-Path -LiteralPath $dest) {
            $existingHash = (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
            $inputStream = $entry.Open()
            $sha = [Security.Cryptography.SHA256]::Create()
            try { $expectedBytes = $sha.ComputeHash($inputStream) }
            finally { $sha.Dispose(); $inputStream.Dispose() }
            $entryHash = [BitConverter]::ToString($expectedBytes).Replace('-', '')
            if ($existingHash -ne $entryHash) { throw "Existing ARMv7 file differs from pinned source: $dest. No files changed." }
            Write-Host "EXISTS (matching): $name"
        } else {
            $planned += $entry
        }
    }
    foreach ($required in @('libmpv.so', 'libavcodec.so', 'libavformat.so', 'libavutil.so', 'libplayer.so')) {
        if (-not $unique.ContainsKey($required)) { throw "Pinned source APK lacks $required for ARMv7. No files changed." }
    }
    Write-Host "Pinned upstream verified; $($sourceEntries.Count) ARMv7 libraries, $($planned.Count) absent from project." -ForegroundColor Cyan
    if (-not $Stage) {
        Write-Host 'Dry run only. Add -Stage to copy missing ARMv7 libraries without changing ARM64.' -ForegroundColor Yellow
        return
    }
    if (-not (Test-Path -LiteralPath $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }
    foreach ($entry in $planned) {
        $name = [IO.Path]::GetFileName($entry.FullName)
        $dest = Join-Path $destDir $name
        [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $dest, $false)
        Write-Host "STAGED ARMv7: $name" -ForegroundColor Green
    }
    Write-Host 'PASS: ARMv7 MPV/FFmpeg files staged; all existing ARM64 files untouched.' -ForegroundColor Green
} finally { $archive.Dispose() }

