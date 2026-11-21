[CmdletBinding()]
param([string]$OutputPath = '')
# Run with Windows PowerShell 5.1: WPF supplies the built-in GIF encoder.
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if (-not $OutputPath) { $OutputPath = Join-Path $projectRoot 'reports\player-animations\walk-preview.gif' }
Add-Type -AssemblyName System.Drawing,PresentationCore,WindowsBase
$frameDir = Join-Path $projectRoot '.tools\animation-gif-export'
New-Item -ItemType Directory -Path $frameDir,(Split-Path -Parent $OutputPath) -Force | Out-Null
$encoder = New-Object Windows.Media.Imaging.GifBitmapEncoder
$faces = @('south','north','west','east')
$labels = @('向下 / SOUTH','向上 / NORTH','向左 / WEST','向右 / EAST')
$font = New-Object Drawing.Font('Microsoft YaHei',12,[Drawing.FontStyle]::Regular)
$titleFont = New-Object Drawing.Font('Microsoft YaHei',18,[Drawing.FontStyle]::Bold)
$textBrush = New-Object Drawing.SolidBrush([Drawing.ColorTranslator]::FromHtml('#D8E9EB'))
$mintBrush = New-Object Drawing.SolidBrush([Drawing.ColorTranslator]::FromHtml('#7BF0DB'))
$panelBrush = New-Object Drawing.SolidBrush([Drawing.ColorTranslator]::FromHtml('#172A35'))
try {
    foreach ($frameIndex in 0..3) {
        $canvas = New-Object Drawing.Bitmap(864,320)
        $graphics = [Drawing.Graphics]::FromImage($canvas)
        try {
            $graphics.Clear([Drawing.ColorTranslator]::FromHtml('#0C1823'))
            $graphics.DrawString('零界 / 主角四方向行走', $titleFont, $mintBrush, 24, 15)
            $graphics.DrawString('48×48 · 8 FPS · 透明像素帧的4倍预览', $font, $textBrush, 24, 51)
            $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
            $graphics.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::Half
            foreach ($faceIndex in 0..3) {
                $left = 24 + $faceIndex * 210
                $graphics.FillRectangle($panelBrush, $left, 87, 192, 208)
                $graphics.DrawString($labels[$faceIndex], $font, $textBrush, $left+8, 95)
                $sourcePath = Join-Path $projectRoot ('art\protagonist\animations\frames\walk\' + $faces[$faceIndex] + '_' + $frameIndex + '.png')
                $source = [Drawing.Image]::FromFile($sourcePath)
                try {
                    $graphics.DrawImage($source, [Drawing.Rectangle]::new($left,112,192,192),0,0,48,48,[Drawing.GraphicsUnit]::Pixel)
                } finally { $source.Dispose() }
            }
            $pngPath = Join-Path $frameDir ("frame-$frameIndex.png")
            $canvas.Save($pngPath,[Drawing.Imaging.ImageFormat]::Png)
        } finally { $graphics.Dispose(); $canvas.Dispose() }
        $bitmap = New-Object Windows.Media.Imaging.BitmapImage
        $bitmap.BeginInit()
        $bitmap.CacheOption = [Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $bitmap.UriSource = [Uri]$pngPath
        $bitmap.EndInit()
        $metadata = New-Object Windows.Media.Imaging.BitmapMetadata('gif')
        $metadata.SetQuery('/grctlext/Delay',[UInt16](12 + $frameIndex % 2))
        $metadata.SetQuery('/grctlext/Disposal',[byte]2)
        if ($frameIndex -eq 0) {
            $metadata.SetQuery('/appext/application',[Text.Encoding]::ASCII.GetBytes('NETSCAPE2.0'))
            $metadata.SetQuery('/appext/data',[byte[]]@(3,1,0,0,0))
        }
        $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap,$null,$metadata,$null))
    }
    $stream = [IO.File]::Create($OutputPath)
    try { $encoder.Save($stream) } finally { $stream.Dispose() }
} finally { $font.Dispose(); $titleFont.Dispose(); $textBrush.Dispose(); $mintBrush.Dispose(); $panelBrush.Dispose() }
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
    if ($imageIndex -ne 4) { throw "Expected four GIF frames, got $imageIndex" }
    [IO.File]::WriteAllBytes($OutputPath,$result.ToArray())
} finally { $result.Dispose() }
Write-Output "GIF saved: $OutputPath"
