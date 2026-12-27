# Read-only dependency preflight by default. -Build compiles and checks a dual-ABI *debug* APK.
# Existing signed M05e APKs, release scripts and ARM64 staged libraries are never modified.
[CmdletBinding()]
param([switch]$Build, [switch]$SkipTests)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$gradlePath = Join-Path $project 'app\build.gradle.kts'
$gradle = [IO.File]::ReadAllText($gradlePath)
if (-not $gradle.Contains('pmNativeTorrent && pmTorrentAbis == "dual"')) {
    throw 'Dual ABI Gradle opt-in missing. Run .\tools\M05f-Enable-DualAbi.ps1 -Apply first.'
}
if ($gradle -notmatch 'PM_REQUIRE_LIBTORRENT' -and $gradle -notmatch 'pmTorrent') {
    throw 'Expected real libtorrent Gradle configuration is missing.'
}

$installed = Join-Path $project 'native-deps\installed'
$map = @(
    @{ Abi = 'armeabi-v7a'; Triplet = 'pm-arm-neon-android'; ElfClass = 1; Machine = 40 },
    @{ Abi = 'arm64-v8a'; Triplet = 'pm-arm64-android'; ElfClass = 2; Machine = 183 }
)
$mpvChain = @(
    'libmpv.so', 'libplayer.so', 'libc++_shared.so',
    'libavcodec.so', 'libavdevice.so', 'libavfilter.so',
    'libavformat.so', 'libavutil.so', 'libswresample.so', 'libswscale.so'
)

function Assert-ELF([string]$File, [int]$Class, [int]$Machine) {
    $stream = [IO.File]::OpenRead($File)
    try {
        $header = New-Object byte[] 20
        if ($stream.Read($header, 0, 20) -ne 20 -or
            $header[0] -ne 127 -or $header[1] -ne 69 -or $header[2] -ne 76 -or $header[3] -ne 70 -or
            $header[4] -ne $Class -or $header[5] -ne 1 -or
            [BitConverter]::ToUInt16($header, 18) -ne $Machine) {
            throw "Wrong ELF class/machine: $File"
        }
    } finally { $stream.Dispose() }
}

foreach ($target in $map) {
    $abi = $target.Abi
    $prefix = Join-Path $installed $target.Triplet
    foreach ($relative in @(
        'PM_STR5C_BUILD_INFO.json',
        'include\libtorrent\session.hpp',
        'lib\libssl.a', 'lib\libcrypto.a'
    )) {
        $candidate = Join-Path $prefix $relative
        if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) {
            throw "Missing real $abi libtorrent/OpenSSL dependency: $candidate. Import the matching STR5C artifact first."
        }
    }
    $info = Get-Content -LiteralPath (Join-Path $prefix 'PM_STR5C_BUILD_INFO.json') -Raw | ConvertFrom-Json
    if ($info.triplet -ne $target.Triplet -or $info.abi -ne $abi -or
        $info.android_api -ne 26 -or $info.cxx_stl -ne 'c++_static') {
        throw "Incorrect libtorrent build metadata for $abi. Do not link other-ABI static archives."
    }
    if (@(Get-ChildItem -LiteralPath (Join-Path $prefix 'lib') -Filter '*torrent*.a' -File).Count -lt 1 -or
        @(Get-ChildItem -LiteralPath (Join-Path $prefix 'share') -Recurse -Filter 'LibtorrentRasterbarConfig.cmake' -File).Count -lt 1) {
        throw "Real libtorrent archive or CMake config missing for $abi."
    }
    foreach ($name in $mpvChain) {
        $library = Join-Path $project "app\src\main\jniLibs\$abi\$name"
        if (-not (Test-Path -LiteralPath $library -PathType Leaf)) {
            throw "Missing $abi native playback dependency: $name. Stage from the pinned upstream MPV APK."
        }
        Assert-ELF -File $library -Class $target.ElfClass -Machine $target.Machine
    }
    Write-Host "PASS $abi : native MPV/FFmpeg and *real* ABI-matched libtorrent/Boost/OpenSSL present" -ForegroundColor Green
}
if (-not $Build) {
    Write-Host 'PASS: dual-ABI input preflight. Use -Build to compile a separate test APK.' -ForegroundColor Green
    return
}
if ([string]::IsNullOrWhiteSpace($env:JAVA_HOME) -or
    -not (Test-Path -LiteralPath (Join-Path $env:JAVA_HOME 'bin\java.exe') -PathType Leaf)) {
    throw 'Set JAVA_HOME to your working JDK 17 before building.'
}

$gradlew = Join-Path $project 'gradlew.bat'
if (-not (Test-Path -LiteralPath $gradlew -PathType Leaf)) { throw "Gradle wrapper missing: $gradlew" }
$gradleArgs = @(':app:assembleDebug', '-PpmTorrent=true', '-PpmTorrentAbis=dual',
    "-PpmTorrentDepsRoot=$installed", '--stacktrace')
if (-not $SkipTests) { $gradleArgs += ':app:testDebugUnitTest' }
Push-Location $project
try {
    Write-Host 'Compiling both ARMv7 and ARM64, with real torrent engine enabled...' -ForegroundColor Cyan
    & $gradlew @gradleArgs
    if ($LASTEXITCODE -ne 0) { throw 'Gradle failed: no APK is ready for testing.' }
} finally { Pop-Location }

$debugApk = Join-Path $project 'app\build\outputs\apk\debug\app-debug.apk'
if (-not (Test-Path -LiteralPath $debugApk -PathType Leaf)) {
    throw 'Gradle reported success but debug APK was not found.'
}
& (Join-Path $PSScriptRoot 'M05f-Verify-DualAbi-Apk.ps1') -Apk $debugApk
if (-not $?) { throw 'Dual-ABI APK verification failed.' }

$outputDir = Join-Path $project 'dist\dual-abi-m05f'
if (-not (Test-Path -LiteralPath $outputDir)) { New-Item -ItemType Directory -Path $outputDir -Force | Out-Null }
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$output = Join-Path $outputDir "PersonalMedia-M05f-DualABI-DEBUG-$stamp.apk"
Copy-Item -LiteralPath $debugApk -Destination $output -ErrorAction Stop
$hash = (Get-FileHash -LiteralPath $output -Algorithm SHA256).Hash
Write-Host "SUCCESS: dual-ABI debug test APK: $output" -ForegroundColor Green
Write-Host "SHA-256: $hash" -ForegroundColor Green
Write-Warning 'DEBUG SIGNATURE: do not publish, and do not uninstall or overwrite your known-good phone APK. Test first on a spare 32-bit device/TV.'

