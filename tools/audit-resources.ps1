param([string]$LogDirectory = 'reports')
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$sourceFiles = @(Get-ChildItem -LiteralPath (Join-Path $projectRoot 'scripts'),(Join-Path $projectRoot 'scenes'),(Join-Path $projectRoot 'tests'),(Join-Path $projectRoot 'resources') -Recurse -File | Where-Object Extension -in '.gd','.tscn','.tres')
$missing = @()
$references = 0
foreach ($source in $sourceFiles) {
    $content = Get-Content -LiteralPath $source.FullName -Raw
    foreach ($match in [regex]::Matches($content, 'res://[^"''\\\s)]+')) {
        $references++
        $relative = $match.Value.Substring(6).Replace('/', [IO.Path]::DirectorySeparatorChar)
        if (-not (Test-Path -LiteralPath (Join-Path $projectRoot $relative))) {
            $missing += "$($source.FullName): $($match.Value)"
        }
    }
}
$result = [ordered]@{
    sourceFiles = $sourceFiles.Count
    scripts = @($sourceFiles | Where-Object Extension -eq '.gd').Count
    scenes = @($sourceFiles | Where-Object Extension -eq '.tscn').Count
    references = $references
    missing = $missing
}
$logDir = if ([IO.Path]::IsPathRooted($LogDirectory)) { $LogDirectory } else { Join-Path $projectRoot $LogDirectory }
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$result | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $logDir 'resource-audit.json') -Encoding utf8
$result | ConvertTo-Json -Depth 4 | Write-Host
if ($missing.Count -gt 0) { throw '发现缺失资源引用。' }
