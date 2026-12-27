# M05g TV-mode QA build. Reuses the known-good M05f dual-ABI/native dependency checks.
# Does not modify the signed M05e artifact, keystore, ABI libraries or version code.
[CmdletBinding()]
param([switch]$SkipTests)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$tvSource = Join-Path $project 'app\src\main\java\com\personalmedia\android\TvMode.kt'
$mainSource = Join-Path $project 'app\src\main\java\com\personalmedia\android\MainActivity.kt'
$previousBuilder = Join-Path $PSScriptRoot 'M05f-Build-DualAbi-Debug.ps1'
foreach ($required in @($tvSource, $mainSource, $previousBuilder)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) { throw "Missing TV build input: $required" }
}
if (-not ([IO.File]::ReadAllText($mainSource)).Contains('LocalPmTvMode provides tvUi')) {
    throw 'M05g routing is not installed. Apply the TV-mode patch first.'
}

& $previousBuilder -Build -SkipTests:$SkipTests
if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne $null) { throw 'M05f dual-ABI build failed.' }
$apk = Join-Path $project 'app\build\outputs\apk\debug\app-debug.apk'
if (-not (Test-Path -LiteralPath $apk -PathType Leaf)) { throw 'Missing verified debug APK.' }
$outputDir = Join-Path $project 'dist\dual-abi-m05g'
if (-not (Test-Path -LiteralPath $outputDir)) {
    New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
}
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$output = Join-Path $outputDir "PersonalMedia-M05g-DualABI-DEBUG-$stamp.apk"
Copy-Item -LiteralPath $apk -Destination $output -ErrorAction Stop
Write-Host "SUCCESS: M05g dual-ABI TV-mode test APK: $output" -ForegroundColor Green
Write-Host "SHA-256: $((Get-FileHash -LiteralPath $output -Algorithm SHA256).Hash)" -ForegroundColor Green
Write-Warning 'DEBUG ONLY: test on the TV and phone before considering a signed release.'
