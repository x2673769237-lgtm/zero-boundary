[CmdletBinding()]
param([string]$OutputPath = '')
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if (-not $OutputPath) { $OutputPath = Join-Path $projectRoot 'reports\stance-refinement\moving-reload.gif' }
Add-Type -AssemblyName PresentationCore,WindowsBase
$inputPath = Join-Path $projectRoot 'reports\stance-refinement\gpu\moving-reload-comparison.png'
if (-not (Test-Path -LiteralPath $inputPath)) { throw 'Run capture-stance-refinement.gd first.' }
$bitmap = New-Object Windows.Media.Imaging.BitmapImage
$bitmap.BeginInit()
$bitmap.CacheOption = [Windows.Media.Imaging.BitmapCacheOption]::OnLoad
$bitmap.UriSource = [Uri]$inputPath
$bitmap.EndInit()
$encoder = New-Object Windows.Media.Imaging.GifBitmapEncoder
foreach ($index in 0..5) {
    $left = ($index % 3) * 576
    $top = [int][Math]::Floor($index / 3) * 512
    $crop = New-Object Windows.Media.Imaging.CroppedBitmap($bitmap, ([Windows.Int32Rect]::new($left,$top,576,512)))
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($crop))
}
$stream = [IO.File]::Create($OutputPath)
try { $encoder.Save($stream) } finally { $stream.Dispose() }
# Some Windows WIC encoders omit animation timing metadata. Write the standard
# loop extension and per-frame graphic-control blocks without changing pixels.
$bytes = [IO.File]::ReadAllBytes($OutputPath)
$offset = 13
if ($bytes[10] -band 128) { $offset += 3 * [int][Math]::Pow(2, (($bytes[10] -band 7) + 1)) }
$result = New-Object IO.MemoryStream
try {
    $header = [Text.Encoding]::ASCII.GetBytes('GIF89a')
    $result.Write($header,0,$header.Length)
    $result.Write($bytes,6,$offset-6)
    $loop = [byte[]]@(0x21,0xFF,0x0B) + [Text.Encoding]::ASCII.GetBytes('NETSCAPE2.0') + [byte[]]@(3,1,0,0,0)
    $result.Write($loop,0,$loop.Length)
    $imageIndex = 0
    while ($offset -lt $bytes.Length) {
        $start = $offset
        $marker = $bytes[$offset]
        if ($marker -eq 0x21) {
            $label = $bytes[$offset+1]
            $offset += 2
            do { $length = [int]$bytes[$offset]; $offset += $length + 1 } while ($length -gt 0)
            if ($label -ne 0xF9 -and $label -ne 0xFF) { $result.Write($bytes,$start,$offset-$start) }
        } elseif ($marker -eq 0x2C) {
            $delay = [byte](12 + $imageIndex % 2)
            $control = [byte[]]@(0x21,0xF9,4,8,$delay,0,0,0)
            $result.Write($control,0,$control.Length)
            $packed = $bytes[$offset+9]
            $offset += 10
            if ($packed -band 128) { $offset += 3 * [int][Math]::Pow(2, (($packed -band 7) + 1)) }
            $offset++
            do { $length = [int]$bytes[$offset]; $offset += $length + 1 } while ($length -gt 0)
            $result.Write($bytes,$start,$offset-$start)
            $imageIndex++
        } elseif ($marker -eq 0x3B) {
            $result.WriteByte(0x3B)
            break
        } else { throw "Invalid GIF block at byte $offset" }
    }
    if ($imageIndex -ne 6) { throw "Expected six GIF frames, got $imageIndex" }
    [IO.File]::WriteAllBytes($OutputPath,$result.ToArray())
} finally { $result.Dispose() }
Write-Output "GIF saved: $OutputPath"
