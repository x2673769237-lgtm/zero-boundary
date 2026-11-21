[CmdletBinding()]
param([string]$GodotPath = '', [switch]$ImportOnly)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path -LiteralPath (Join-Path $projectRoot 'project.godot'))) { throw "未找到项目：$projectRoot" }
if (-not $GodotPath) { $GodotPath = Join-Path $projectRoot '.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe' }
if (-not [IO.Path]::IsPathRooted($GodotPath) -or -not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
    throw "找不到 Godot 引擎：$GodotPath。请手动安装兼容引擎，再运行：powershell -ExecutionPolicy Bypass -File `"$PSCommandPath`" -GodotPath `"C:\完整路径\Godot_console.exe`""
}
foreach ($relative in @('scenes\player_animation_preview.tscn','art\protagonist\animations\manifest.json','art\protagonist\animations\walk.png','art\protagonist\animations\actions.png','art\protagonist\animations\death.png')) {
    if (-not (Test-Path -LiteralPath (Join-Path $projectRoot $relative) -PathType Leaf)) { throw "动画预览缺少文件：$relative" }
}
$logRoot = Join-Path $projectRoot ('.tools\animation-preview\' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
$null = New-Item -ItemType Directory -Path $logRoot -Force
function Invoke-PreviewEngine([string[]]$EngineArguments, [string]$LogName) {
    $log = Join-Path $logRoot $LogName
    $output = & $GodotPath @EngineArguments 2>&1
    $code = $LASTEXITCODE
    $output | Out-File -LiteralPath $log -Encoding utf8
    if ($code -ne 0 -or ($output -match '(?m)(SCRIPT ERROR:|ERROR:|WARNING:)')) { $output | Write-Host; throw "Godot 退出或出现诊断：code=$code；日志 $log" }
}
Write-Host "独立主角动画预览；引擎：$GodotPath；日志：$logRoot"
Invoke-PreviewEngine @('--headless','--path',$projectRoot,'--editor','--quit-after','120') 'import.log'
if (-not $ImportOnly) {
    Invoke-PreviewEngine @('--path',$projectRoot,'res://scenes/player_animation_preview.tscn') 'preview.log'
}
