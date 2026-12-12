# Builds dist\Opportunist-<version>.zip for uploading to CurseForge. The version comes from the vX.Y.Z tag on HEAD
# and fills the .toc's @project-version@ (the BigWigs packager does the same from the tag).
# Test build from an untagged commit: -Version 1.2.3-test
# The zip holds one top-level Opportunist/ folder. Lessons from earlier releases (WaterboyReimagined\release.ps1):
# entries use forward slashes (Compress-Archive on Windows PowerShell 5.1 writes backslashes) and are dated
# 00:00 UTC of today, like the commits, so the zip doesn't show when you worked.
param([string]$Version)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$src = Join-Path $PSScriptRoot "Opportunist"

$tag = $null
if (-not $Version) {
    # git writes to stderr on an untagged commit, which "Stop" would turn into an error
    $ErrorActionPreference = "Continue"
    $tag = git -C $PSScriptRoot describe --tags --exact-match --match "v[0-9]*" 2>$null
    $ErrorActionPreference = "Stop"
    if (-not $tag) { Write-Error "HEAD has no release tag. Tag the release on main first (git tag vX.Y.Z), or pass -Version for a test build."; exit 1 }
    $Version = $tag -replace "^v", ""
}
$tocVersion = if ($tag) { $tag } else { $Version }

$dist = Join-Path $PSScriptRoot "dist"
New-Item -ItemType Directory -Force $dist | Out-Null
$zipPath = Join-Path $dist "Opportunist-$Version.zip"
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }

$stamp = [DateTimeOffset]::new([DateTime]::UtcNow.Date, [TimeSpan]::Zero)
# Tests\ holds the offline specs and DemoShots.lua is the dev-only screenshot mode: not part of the addon.
$files = @(Get-ChildItem $src -Recurse -File | Where-Object { $_.FullName -notlike (Join-Path $src "Tests\*") -and $_.Name -ne "DemoShots.lua" })
$zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($f in $files) {
        $name = "Opportunist/" + $f.FullName.Substring($src.Length + 1).Replace('\', '/')
        $entry = $zip.CreateEntry($name, [System.IO.Compression.CompressionLevel]::Optimal)
        $entry.LastWriteTime = $stamp
        if ($f.Extension -eq ".toc") {
            # fill the version token and drop the dev-only block, keeping the file's bytes otherwise
            $bytes = [Text.Encoding]::UTF8.GetBytes(([IO.File]::ReadAllText($f.FullName) -replace "(?s)#@do-not-package@.*?#@end-do-not-package@\r?\n?", "").Replace("@project-version@", $tocVersion))
        } else {
            $bytes = [IO.File]::ReadAllBytes($f.FullName)
        }
        $out = $entry.Open()
        try { $out.Write($bytes, 0, $bytes.Length) } finally { $out.Dispose() }
    }
} finally { $zip.Dispose() }

Write-Host "Built $zipPath ($($files.Count) files, version $tocVersion)"
