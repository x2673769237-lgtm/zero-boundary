param(
    [string]$GodotPath = (Join-Path $PSScriptRoot '..\.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe')
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
& (Join-Path $PSScriptRoot 'build-windows.ps1') -GodotPath $GodotPath -OutputDirectory 'builds\M03\windows' -LogDirectory 'reports\m03'
$destination = Join-Path $projectRoot 'builds\M03\windows'
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\M03-使用说明.md') -Destination (Join-Path $destination '使用说明.md') -Force
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs\M03-使用说明.md') -Destination (Join-Path $destination 'M03-使用说明.md') -Force
@'
@echo off
cd /d "%~dp0"
start "" "%~dp0ZeroBoundary.exe" -- --protocol-lab
'@ | Set-Content -LiteralPath (Join-Path $destination '启动M03协议试验.cmd') -Encoding ascii
foreach ($name in @('DELIVERY.md', 'REVIEW.md', 'validation-summary.json')) {
    $report = Join-Path $projectRoot "reports\m03\$name"
    if (Test-Path -LiteralPath $report) {
        Copy-Item -LiteralPath $report -Destination (Join-Path $destination "M03-$name") -Force
    }
}
