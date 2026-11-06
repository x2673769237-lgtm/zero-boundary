[CmdletBinding()]
param([ValidatePattern('^\d+\.\d+\.\d+$')][string]$Version = '4.7.2')

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$engineRoot = Join-Path $repoRoot '.tools\godot'
$downloadRoot = Join-Path $engineRoot 'downloads'
$editorRoot = Join-Path $engineRoot 'editor'
$templateRoot = Join-Path $engineRoot "export_templates\$Version.stable"
New-Item -ItemType Directory -Path $downloadRoot,$editorRoot,$templateRoot -Force | Out-Null
$editorUrl = "https://downloads.godotengine.org/?flavor=stable&platform=windows.64&slug=win64.exe.zip&version=$Version"
$templateUrl = "https://downloads.godotengine.org/?flavor=stable&platform=templates&slug=export_templates.tpz&version=$Version"
$templateObjectUrl = "https://godot-releases.nbg1.your-objectstorage.com/$Version-stable/Godot_v$Version-stable_export_templates.tpz"
$editorArchive = Join-Path $downloadRoot "Godot_v$Version-stable_win64.exe.zip"
$editorExe = Join-Path $editorRoot "Godot_v$Version-stable_win64.exe"
$consoleExe = Join-Path $editorRoot "Godot_v$Version-stable_win64_console.exe"

function Receive-OfficialFile {
    param([string]$Url,[string]$Destination,[string]$Range = '')
    $curlArguments = @('--location','--fail','--silent','--show-error','--retry','3','--connect-timeout','20','--speed-limit','16384','--speed-time','30')
    if ($Range) { $curlArguments += @('--range',$Range) }
    $temporaryFile = "$Destination.partial"
    & curl.exe @curlArguments --output $temporaryFile $Url
    if ($LASTEXITCODE -ne 0) { throw "Download failed ($LASTEXITCODE): $Url" }
    Move-Item -LiteralPath $temporaryFile -Destination $Destination -Force
}

if (-not (Test-Path -LiteralPath $editorExe)) {
    if (-not (Test-Path -LiteralPath $editorArchive)) {
        Write-Output "Downloading official Godot $Version editor..."
        Receive-OfficialFile -Url $editorUrl -Destination $editorArchive
    }
    Expand-Archive -LiteralPath $editorArchive -DestinationPath $editorRoot -Force
}

# Read the ZIP central directory using HTTP byte ranges, then fetch only Windows x64 entries.
# No export templates are installed into the user's global Godot configuration.
$tailPath = Join-Path $downloadRoot 'export_templates-tail.bin'
Receive-OfficialFile -Url $templateObjectUrl -Destination $tailPath -Range '-65536'
$tail = [IO.File]::ReadAllBytes($tailPath)
if ($tail.Length -ne 65536) { throw 'The server did not return the requested ZIP tail range.' }
$entries = @()
for ($position = 0; $position -lt $tail.Length - 46; $position++) {
    if ([BitConverter]::ToUInt32($tail,$position) -ne 0x02014b50) { continue }
    $nameLength = [BitConverter]::ToUInt16($tail,$position + 28)
    $extraLength = [BitConverter]::ToUInt16($tail,$position + 30)
    $commentLength = [BitConverter]::ToUInt16($tail,$position + 32)
    if ($position + 46 + $nameLength + $extraLength + $commentLength -gt $tail.Length) {
        throw 'Invalid ZIP central directory entry.'
    }
    $name = [Text.Encoding]::UTF8.GetString($tail,$position + 46,$nameLength)
    if ($name -match '^templates/(windows_(debug|release)_x86_64(_console)?\.exe|version\.txt)$') {
        $entries += [pscustomobject]@{
            Name = $name
            Method = [BitConverter]::ToUInt16($tail,$position + 10)
            CRC32 = [BitConverter]::ToUInt32($tail,$position + 16)
            Compressed = [BitConverter]::ToUInt32($tail,$position + 20)
            Uncompressed = [BitConverter]::ToUInt32($tail,$position + 24)
            Offset = [BitConverter]::ToUInt32($tail,$position + 42)
        }
    }
    $position += 45 + $nameLength + $extraLength + $commentLength
}
if ($entries.Count -ne 5) { throw "Expected five Windows x64 template entries, found $($entries.Count)." }
$entries | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $downloadRoot 'windows-template-entries.json') -Encoding UTF8

if (-not ('GodotProvisionCrc32' -as [type])) {
    Add-Type -TypeDefinition @'
using System.IO;
public static class GodotProvisionCrc32 {
    public static uint Compute(string path) {
        uint crc = 0xffffffffU;
        using (var stream = File.OpenRead(path)) {
            var buffer = new byte[65536];
            int count;
            while ((count = stream.Read(buffer, 0, buffer.Length)) > 0) {
                for (int i = 0; i < count; i++) {
                    crc ^= buffer[i];
                    for (int bit = 0; bit < 8; bit++)
                        crc = (crc >> 1) ^ ((crc & 1) != 0 ? 0xedb88320U : 0U);
                }
            }
        }
        return ~crc;
    }
}
'@
}

$templateRecords = @()
foreach ($entry in $entries) {
    $fileName = [IO.Path]::GetFileName($entry.Name)
    $rangePath = Join-Path $downloadRoot "$fileName.range"
    $rangeEnd = [long]$entry.Offset + $entry.Compressed + 2047
    $expectedRangeLength = [long]$entry.Compressed + 2048
    if (-not (Test-Path -LiteralPath $rangePath) -or (Get-Item -LiteralPath $rangePath).Length -ne $expectedRangeLength) {
        Write-Output "Downloading $fileName..."
        Receive-OfficialFile -Url $templateObjectUrl -Destination $rangePath -Range "$($entry.Offset)-$rangeEnd"
    }
    $bytes = [IO.File]::ReadAllBytes($rangePath)
    if ($bytes.Length -ne $expectedRangeLength -or [BitConverter]::ToUInt32($bytes,0) -ne 0x04034b50) {
        throw "Invalid ZIP local header or HTTP range for $fileName."
    }
    $localNameLength = [BitConverter]::ToUInt16($bytes,26)
    $localExtraLength = [BitConverter]::ToUInt16($bytes,28)
    $localName = [Text.Encoding]::UTF8.GetString($bytes,30,$localNameLength)
    if ($localName -ne $entry.Name) { throw "ZIP entry name mismatch for $fileName." }
    $dataOffset = 30 + $localNameLength + $localExtraLength
    if ([long]$dataOffset + $entry.Compressed -gt $bytes.Length) { throw "Truncated ZIP entry $fileName." }
    $destination = Join-Path $templateRoot $fileName
    $output = [IO.File]::Create($destination)
    try {
        if ($entry.Method -eq 0) {
            $output.Write($bytes,$dataOffset,$entry.Compressed)
        } elseif ($entry.Method -eq 8) {
            $inputStream = [IO.MemoryStream]::new($bytes,$dataOffset,[int]$entry.Compressed,$false)
            $inflater = [IO.Compression.DeflateStream]::new($inputStream,[IO.Compression.CompressionMode]::Decompress)
            try { $inflater.CopyTo($output) } finally { $inflater.Dispose(); $inputStream.Dispose() }
        } else { throw "Unsupported ZIP compression method $($entry.Method)." }
    } finally { $output.Dispose() }
    if ((Get-Item -LiteralPath $destination).Length -ne $entry.Uncompressed) { throw "Size mismatch for $fileName." }
    if ([GodotProvisionCrc32]::Compute($destination) -ne $entry.CRC32) { throw "CRC32 mismatch for $fileName." }
    $templateRecords += [pscustomobject]@{
        file = $destination
        sourceEntry = $entry.Name
        range = "$($entry.Offset)-$rangeEnd"
        bytes = $entry.Uncompressed
        crc32 = '{0:X8}' -f $entry.CRC32
        sha256 = (Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash
    }
}

$templateVersion = (Get-Content -LiteralPath (Join-Path $templateRoot 'version.txt') -Raw).Trim()
if ($templateVersion -ne "$Version.stable") { throw "Export template version mismatch: $templateVersion" }
$actualVersion = (& $consoleExe --version | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $actualVersion -notlike "$Version.stable.*") { throw "Editor version mismatch: $actualVersion" }
$editorRecords = @($editorArchive,$editorExe,$consoleExe) | ForEach-Object {
    if (Test-Path -LiteralPath $_) {
        [pscustomobject]@{ file = $_; bytes = (Get-Item -LiteralPath $_).Length; sha256 = (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash }
    }
}
$manifest = [ordered]@{
    provisionedUtc = [DateTime]::UtcNow.ToString('o')
    officialDownloadPage = 'https://godotengine.org/download/windows/'
    editorSource = $editorUrl
    editorResolvedSource = "https://godot-releases.nbg1.your-objectstorage.com/$Version-stable/Godot_v$Version-stable_win64.exe.zip"
    templatesSource = $templateUrl
    templatesResolvedSource = $templateObjectUrl
    editorVersion = $actualVersion
    templateVersion = $templateVersion
    editorFiles = @($editorRecords)
    windowsTemplateFiles = $templateRecords
    integrityNote = 'Local SHA256 hashes recorded; ZIP CRC32 checked for each extracted template. No vendor SHA256 comparison is claimed.'
}
$manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $engineRoot 'provisioning.json') -Encoding UTF8
Write-Output "Godot ready: $actualVersion"
Write-Output "Editor: $consoleExe"
Write-Output "Templates: $templateRoot"
Write-Output "Manifest: $(Join-Path $engineRoot 'provisioning.json')"
