# Opt-in ABI selector only. Does not change ARM64 logic, version, or Kotlin code.
[CmdletBinding()]
param([switch]$Apply)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$gradlePath = Join-Path $project 'app\build.gradle.kts'
if (-not (Test-Path -LiteralPath $gradlePath -PathType Leaf)) {
    throw "Missing Android app Gradle file: $gradlePath"
}
$original = [IO.File]::ReadAllText($gradlePath)
$already = 'pmNativeTorrent && pmTorrentAbis == "dual"'
if ($original.Contains($already)) {
    Write-Host 'PASS: the opt-in dual-ABI selector already exists. No changes made.' -ForegroundColor Green
    return
}
$pattern = 'abiFilters\s*\+=\s*if\s*\(pmNativeTorrent\s*&&\s*pmTorrentAbis\s*==\s*"arm64-v8a"\)\s*listOf\("arm64-v8a"\)\s*else\s*listOf\("armeabi-v7a",\s*"arm64-v8a",\s*"x86",\s*"x86_64"\)'
$regex = [regex]::new($pattern)
$occurrences = $regex.Matches($original)
if ($occurrences.Count -ne 1) {
    throw 'Expected exactly one stock M05e abiFilters expression. No changes made; inspect app/build.gradle.kts manually.'
}
$replacement = @'
abiFilters += when {
                pmNativeTorrent && pmTorrentAbis == "arm64-v8a" -> listOf("arm64-v8a")
                pmNativeTorrent && pmTorrentAbis == "dual" -> listOf("armeabi-v7a", "arm64-v8a")
                else -> listOf("armeabi-v7a", "arm64-v8a", "x86", "x86_64")
            }
'@
if (-not $Apply) {
    Write-Host 'Ready to add an opt-in dual-ABI Gradle selector. Run again with -Apply to back up and make the one-expression change.' -ForegroundColor Yellow
    return
}
$suffix = Get-Date -Format 'yyyyMMdd-HHmmss'
$backup = "$gradlePath.m05e-before-dual-$suffix.bak"
if (Test-Path -LiteralPath $backup) { throw "Backup already exists: $backup" }
[IO.File]::Copy($gradlePath, $backup)
$updated = $regex.Replace($original, $replacement, 1)
[IO.File]::WriteAllText($gradlePath, $updated, [Text.UTF8Encoding]::new($false))
Write-Host "PASS: opt-in -PpmTorrentAbis=dual enabled. Original backed up to: $backup" -ForegroundColor Green
Write-Host 'The original -PpmTorrentAbis=arm64-v8a behaviour remains unchanged.' -ForegroundColor Green

