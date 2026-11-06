[CmdletBinding()]
param([string]$GodotPath = '', [string]$TemplateDirectory = '', [string]$OutputDirectory = 'builds\player-animations')
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if (-not $GodotPath) { $GodotPath = Join-Path $projectRoot '.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe' }
if (-not $TemplateDirectory) { $TemplateDirectory = Join-Path $projectRoot '.tools\godot\export_templates\4.7.2.stable' }
foreach ($item in @($GodotPath, (Join-Path $TemplateDirectory 'windows_debug_x86_64.exe'), (Join-Path $TemplateDirectory 'windows_release_x86_64.exe'))) {
    if (-not [IO.Path]::IsPathRooted($item) -or -not (Test-Path -LiteralPath $item -PathType Leaf)) { throw "引擎或模板不存在：$item。请用 -GodotPath 和 -TemplateDirectory 指定手动安装的绝对路径。" }
}
foreach ($relative in @('project.godot','scenes\player_animation_preview.tscn','art\protagonist\animations\manifest.json','art\protagonist\animations\walk.png','art\protagonist\animations\actions.png','art\protagonist\animations\death.png')) {
    if (-not (Test-Path -LiteralPath (Join-Path $projectRoot $relative) -PathType Leaf)) { throw "动画预览缺少文件：$relative" }
}
$destination = if ([IO.Path]::IsPathRooted($OutputDirectory)) { [IO.Path]::GetFullPath($OutputDirectory) } else { [IO.Path]::GetFullPath((Join-Path $projectRoot $OutputDirectory)) }
$workspace = Join-Path $projectRoot ('.tools\animation-export\' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-' + [Guid]::NewGuid().ToString('N').Substring(0,8))
$null = New-Item -ItemType Directory -Path $workspace,$destination -Force
# Copy only the runtime project. Never recurse into prior copies, imports or builds.
foreach ($name in @('project.godot','icon.svg','scenes','scripts','art','shaders','resources','fonts','audio')) {
    $source = Join-Path $projectRoot $name
    if (Test-Path -LiteralPath $source) { Copy-Item -LiteralPath $source -Destination $workspace -Recurse }
}
$projectFile = Join-Path $workspace 'project.godot'
$projectText = [IO.File]::ReadAllText($projectFile)
$projectText = $projectText -replace '(?m)^run/main_scene=.*$', 'run/main_scene="res://scenes/player_animation_preview.tscn"'
[IO.File]::WriteAllText($projectFile, $projectText, [Text.UTF8Encoding]::new($false))
$debugTemplate = (Join-Path $TemplateDirectory 'windows_debug_x86_64.exe').Replace('\','/')
$releaseTemplate = (Join-Path $TemplateDirectory 'windows_release_x86_64.exe').Replace('\','/')
$preset = @"
[preset.0]
name="Player Animation Preview"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter=""
exclude_filter=""
script_export_mode=2
[preset.0.options]
custom_template/debug="$debugTemplate"
custom_template/release="$releaseTemplate"
debug/export_console_wrapper=0
binary_format/embed_pck=true
binary_format/architecture="x86_64"
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
codesign/enable=false
application/modify_resources=false
"@
[IO.File]::WriteAllText((Join-Path $workspace 'export_presets.cfg'), $preset, [Text.UTF8Encoding]::new($false))
function Invoke-ExportEngine([string[]]$EngineArguments, [string]$LogName) {
    $log = Join-Path $workspace $LogName
    $output = & $GodotPath @EngineArguments 2>&1
    $code = $LASTEXITCODE
    $output | Out-File -LiteralPath $log -Encoding utf8
    if ($code -ne 0 -or ($output -match '(?m)(SCRIPT ERROR:|ERROR:|WARNING:)')) { $output | Select-Object -Last 30 | Write-Host; throw "构建退出或出现诊断：code=$code；日志 $log" }
}
Invoke-ExportEngine @('--headless','--path',$workspace,'--editor','--quit-after','120') 'import.log'
$exe = Join-Path $destination 'PlayerAnimationPreview.exe'
Invoke-ExportEngine @('--headless','--path',$workspace,'--export-release','Player Animation Preview',$exe) 'export.log'
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw "导出未生成：$exe" }
@'
# 主角动画独立预览

双击 PlayerAnimationPreview.exe 即可运行；不需要安装 Godot，不依赖正式游戏。
窗口内提供四方向、待机、行走、射击、换弹、受击、冲刺、倒地与重置展示，具体按键见窗口提示。
这只是动画展示；射击、受击、装弹不会进行正式游戏的伤害计算。
关闭窗口退出。PNG 图集、源码及来源记录见项目 art/protagonist/animations。
'@ | Out-File -LiteralPath (Join-Path $destination '快速操作说明.md') -Encoding utf8
Write-Host "构建完成：$exe；隔离目录与日志：$workspace"
Get-FileHash -LiteralPath $exe -Algorithm SHA256 | Format-List
