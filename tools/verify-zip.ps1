# Checks a release zip before it's uploaded (dev-routine's verifyPackage stage; wow-mod-dev's zip checks):
# one top-level Opportunist/ folder, forward slashes, the .toc version filled in, every .toc-listed file present,
# no dev files, and every entry dated 00:00.
#   powershell -File tools/verify-zip.ps1 dist\Opportunist-1.0.0.zip
param([Parameter(Mandatory = $true)][string]$Zip)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression.FileSystem

$failed = 0
function Check($ok, $label, $detail) {
    if ($ok) { Write-Host "PASS  $label" } else { Write-Host "FAIL  $label  ($detail)"; $script:failed++ }
}

$z = [System.IO.Compression.ZipFile]::OpenRead((Resolve-Path $Zip))
try {
    $names = @($z.Entries | ForEach-Object { $_.FullName })
    $tops = @($names | ForEach-Object { ($_ -split '[\\/]')[0] } | Sort-Object -Unique)
    Check ($tops.Count -eq 1 -and $tops[0] -eq "Opportunist") "one top-level Opportunist/ folder" ($tops -join ", ")
    $back = @($names | Where-Object { $_ -match '\\' })
    Check ($back.Count -eq 0) "forward-slash paths" ($back -join ", ")

    $tocEntry = $z.GetEntry("Opportunist/Opportunist.toc")
    Check ($null -ne $tocEntry) "Opportunist/Opportunist.toc present" "missing"
    if ($tocEntry) {
        $r = New-Object IO.StreamReader($tocEntry.Open())
        $toc = $r.ReadToEnd(); $r.Dispose()
        $ver = ([regex]::Match($toc, '(?m)^## Version:\s*(.+?)\s*$')).Groups[1].Value
        Check ($ver -and $ver -ne "@project-version@") "TOC version filled in ($ver)" "still @project-version@"
        $listed = @($toc -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith("#") })
        $missing = @($listed | Where-Object { $names -notcontains ("Opportunist/" + $_.Replace('\', '/')) })
        Check ($missing.Count -eq 0) "every TOC file in the zip ($($listed -join ', '))" ($missing -join ", ")
        Check ($toc -notmatch 'do-not-package|DemoShots') "no dev-only TOC block (screenshot mode)" "the .toc still loads DemoShots.lua"
    }

    $dev = @($names | Where-Object { $_ -match '/(tools|docs|dist|Tests|\.devroutine)/|CLAUDE\.md|BACKLOG\.md|TESTING\.md|RELEASING\.md|\.ps1$|\.luacheckrc|\.pkgmeta|DemoShots\.lua' })
    Check ($dev.Count -eq 0) "no dev files" ($dev -join ", ")
    $timed = @($z.Entries | Where-Object { $_.LastWriteTime.TimeOfDay.TotalSeconds -ne 0 -and $_.LastWriteTime.UtcDateTime.TimeOfDay.TotalSeconds -ne 0 })
    Check ($timed.Count -eq 0) "entries dated 00:00" (($timed | ForEach-Object { $_.FullName }) -join ", ")
} finally { $z.Dispose() }

if ($failed) { Write-Host "`nZip NOT OK: $failed failed"; exit 1 }
Write-Host "`nZip OK"
