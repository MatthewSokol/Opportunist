# Makes the in-game icon from the project logo: docs/logo.png -> Opportunist/Icon.tga,
# 128x128, 32-bit uncompressed TGA (every WoW client loads TGA; sizes must be powers of two).
#   powershell -ExecutionPolicy Bypass -File tools/make-icon.ps1
param([string]$Src = "$PSScriptRoot\..\docs\logo.png", [string]$Dst = "$PSScriptRoot\..\Opportunist\Icon.tga", [int]$Size = 128)
Add-Type -AssemblyName PresentationCore
$fs = [IO.File]::OpenRead((Resolve-Path $Src))
try { $frame = [Windows.Media.Imaging.BitmapDecoder]::Create($fs, "None", "OnLoad").Frames[0] } finally { $fs.Close() }
$scaled = New-Object Windows.Media.Imaging.TransformedBitmap($frame, (New-Object Windows.Media.ScaleTransform(($Size / $frame.PixelWidth), ($Size / $frame.PixelHeight))))
$bgra = New-Object Windows.Media.Imaging.FormatConvertedBitmap($scaled, [Windows.Media.PixelFormats]::Bgra32, $null, 0)
$stride = $Size * 4
$pixels = New-Object byte[] ($stride * $Size)
$bgra.CopyPixels($pixels, $stride, 0)
# TGA header: no id, no color map, type 2 (truecolor), 32 bpp, descriptor 0x28 (top-left origin, 8 alpha bits).
$h = New-Object byte[] 18
$h[2] = 2; $h[12] = $Size % 256; $h[13] = [int][Math]::Floor($Size / 256); $h[14] = $Size % 256; $h[15] = [int][Math]::Floor($Size / 256); $h[16] = 32; $h[17] = 0x28
New-Item -ItemType Directory -Force (Split-Path $Dst) | Out-Null
$out = [IO.File]::Create($Dst)
try { $out.Write($h, 0, 18); $out.Write($pixels, 0, $pixels.Length) } finally { $out.Close() }
Write-Host "Wrote $Dst ($Size x $Size)"
