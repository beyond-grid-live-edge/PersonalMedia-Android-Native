# Validates both ABI trees inside an APK; does not edit or resign the APK.
[CmdletBinding()]
param([Parameter(Mandatory = $true)][string]$Apk)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.IO.Compression.FileSystem

$path = (Resolve-Path -LiteralPath $Apk -ErrorAction Stop).Path
$mustHave = @(
    'libpersonalmedia.so',
    'libmpv.so', 'libplayer.so', 'libc++_shared.so',
    'libavcodec.so', 'libavdevice.so', 'libavfilter.so',
    'libavformat.so', 'libavutil.so', 'libswresample.so', 'libswscale.so'
)
$abiInfo = @{
    'armeabi-v7a' = @{ Class = 1; Machine = 40 }
    'arm64-v8a' = @{ Class = 2; Machine = 183 }
}
$expectedAbis = @('armeabi-v7a', 'arm64-v8a')
$archive = [IO.Compression.ZipFile]::OpenRead($path)
try {
    $seenPaths = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    $nativeEntries = @($archive.Entries | Where-Object { $_.FullName -cmatch '^lib/[^/]+/[^/]+\.so$' })
    if ($nativeEntries.Count -eq 0) { throw 'No native shared libraries found in APK.' }
    $libraries = @{}
    foreach ($abi in $expectedAbis) { $libraries[$abi] = @() }
    foreach ($entry in $nativeEntries) {
        if (-not $seenPaths.Add($entry.FullName)) { throw "Duplicate native ZIP entry: $($entry.FullName)" }
        $parts = $entry.FullName.Split('/')
        $abi = $parts[1]
        if (-not $abiInfo.ContainsKey($abi)) { throw "Unexpected native ABI: $abi (only two requested ABIs are permitted)." }
        $stream = $entry.Open()
        try {
            $header = New-Object byte[] 20
            if ($stream.Read($header, 0, 20) -ne 20 -or
                $header[0] -ne 127 -or $header[1] -ne 69 -or $header[2] -ne 76 -or $header[3] -ne 70 -or
                $header[5] -ne 1 -or
                $header[4] -ne $abiInfo[$abi].Class -or
                [BitConverter]::ToUInt16($header, 18) -ne $abiInfo[$abi].Machine) {
                throw "Wrong ELF architecture inside APK: $($entry.FullName)"
            }
        } finally { $stream.Dispose() }
        $libraries[$abi] += $parts[2]
    }
    foreach ($abi in $expectedAbis) {
        foreach ($name in $mustHave) {
            if ($name -notin $libraries[$abi]) { throw "Missing $abi/$name; not a complete local+Stremio+MPV APK." }
        }
        Write-Host "PASS $abi : $($libraries[$abi].Count) architecture-verified .so files" -ForegroundColor Green
    }
    $v7Only = @($libraries['armeabi-v7a'] | Where-Object { $_ -notin $libraries['arm64-v8a'] })
    $v8Only = @($libraries['arm64-v8a'] | Where-Object { $_ -notin $libraries['armeabi-v7a'] })
    if ($v7Only.Count -gt 0 -or $v8Only.Count -gt 0) {
        Write-Host "Additional libraries differ: ARMv7-only [$($v7Only -join ', ')], ARM64-only [$($v8Only -join ', ')]." -ForegroundColor Yellow
        Write-Host 'All required playback and torrent loader libraries match; inspect optional differences before distribution.' -ForegroundColor Yellow
    }
    Write-Host "PASS: both ARMv7 and ARM64 contain native MPV, FFmpeg, C++ runtime and PersonalMedia." -ForegroundColor Green
    Write-Host 'Runtime testing is still required for Stremio, libtorrent, local files, TV remote controls and codecs.' -ForegroundColor Yellow
} finally { $archive.Dispose() }

