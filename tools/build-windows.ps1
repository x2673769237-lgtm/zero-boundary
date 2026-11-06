param(
    [string]$GodotPath = (Join-Path $PSScriptRoot '..\.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe'),
    [string]$OutputDirectory = 'builds\windows',
    [string]$LogDirectory = 'reports'
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$destination = if ([IO.Path]::IsPathRooted($OutputDirectory)) { $OutputDirectory } else { Join-Path $projectRoot $OutputDirectory }
$logDir = if ([IO.Path]::IsPathRooted($LogDirectory)) { $LogDirectory } else { Join-Path $projectRoot $LogDirectory }
if (-not (Test-Path -LiteralPath $GodotPath)) { throw "Godot不存在：$GodotPath" }
New-Item -ItemType Directory -Path $destination -Force | Out-Null
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$output = & $GodotPath --headless --path $projectRoot --export-release 'Windows Desktop' (Join-Path $destination 'ZeroBoundary.exe') 2>&1
$code = $LASTEXITCODE
$exportLog = Join-Path $logDir 'export.log'
$output | Set-Content -LiteralPath $exportLog -Encoding utf8
$output | Select-Object -Last 12 | Write-Host
if ($code -ne 0 -or $output -match '(?m)(SCRIPT ERROR:|ERROR:|WARNING:)') { throw "导出失败或有诊断，退出码 $code，参阅 $exportLog" }
Copy-Item -LiteralPath (Join-Path $projectRoot 'README.md') -Destination (Join-Path $destination '使用说明.md')
Copy-Item -LiteralPath (Join-Path $projectRoot 'LICENSES.md') -Destination $destination
if (Test-Path -LiteralPath (Join-Path $projectRoot 'reports\AUDIT_REPORT.md')) {
    Copy-Item -LiteralPath (Join-Path $projectRoot 'reports\AUDIT_REPORT.md') -Destination (Join-Path $destination '审计报告.md')
}
if (Test-Path -LiteralPath (Join-Path $projectRoot 'reports\DEPTH_UPDATE.md')) {
    Copy-Item -LiteralPath (Join-Path $projectRoot 'reports\DEPTH_UPDATE.md') -Destination (Join-Path $destination '立体效果更新.md')
}
if (Test-Path -LiteralPath (Join-Path $projectRoot 'reports\m02\M02_REPORT.md')) {
    Copy-Item -LiteralPath (Join-Path $projectRoot 'reports\m02\M02_REPORT.md') -Destination (Join-Path $destination 'M02验收报告.md')
}
Get-FileHash -LiteralPath (Join-Path $destination 'ZeroBoundary.exe') -Algorithm SHA256 | Format-List
