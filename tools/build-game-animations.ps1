[CmdletBinding()]
param([string]$GodotPath = '', [string]$TemplateDirectory = '', [string]$OutputDirectory = 'builds\player-integration')
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if (-not $GodotPath) { $GodotPath = Join-Path $projectRoot '.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe' }
if (-not $TemplateDirectory) { $TemplateDirectory = Join-Path $projectRoot '.tools\godot\export_templates\4.7.2.stable' }
foreach ($item in @($GodotPath, (Join-Path $TemplateDirectory 'windows_debug_x86_64.exe'), (Join-Path $TemplateDirectory 'windows_release_x86_64.exe'))) {
    if (-not [IO.Path]::IsPathRooted($item) -or -not (Test-Path -LiteralPath $item -PathType Leaf)) { throw "引擎或模板不存在：$item；请用 -GodotPath 和 -TemplateDirectory 指定绝对路径。" }
}
foreach ($relative in @('project.godot','scenes\main.tscn','scenes\player.tscn','scripts\animation\player_visual_controller.gd','art\protagonist\animations\manifest.json','art\protagonist\animations\walk.png','art\protagonist\animations\actions.png','art\protagonist\animations\death.png')) {
    if (-not (Test-Path -LiteralPath (Join-Path $projectRoot $relative) -PathType Leaf)) { throw "正式游戏动画接入缺少资源：$relative" }
}
$destination = if ([IO.Path]::IsPathRooted($OutputDirectory)) { [IO.Path]::GetFullPath($OutputDirectory) } else { [IO.Path]::GetFullPath((Join-Path $projectRoot $OutputDirectory)) }
$exe = Join-Path $destination 'ZeroBoundary.exe'
if (Test-Path -LiteralPath $exe) { throw "不覆盖已有构建：$exe；请指定新的 -OutputDirectory。" }
$workspace = Join-Path $projectRoot ('.tools\game-animation-export\' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '-' + [Guid]::NewGuid().ToString('N').Substring(0,8))
$null = New-Item -ItemType Directory -Path $workspace,$destination -Force
foreach ($name in @('project.godot','icon.svg','scenes','scripts','art','shaders','resources','fonts','audio')) {
    $source = Join-Path $projectRoot $name
    if (Test-Path -LiteralPath $source) { Copy-Item -LiteralPath $source -Destination $workspace -Recurse }
}
$projectFile = Join-Path $workspace 'project.godot'
if ([IO.File]::ReadAllText($projectFile) -notmatch 'run/main_scene="res://scenes/main.tscn"') { throw '正式主入口必须为 main.tscn。' }
$debugTemplate = (Join-Path $TemplateDirectory 'windows_debug_x86_64.exe').Replace('\','/')
$releaseTemplate = (Join-Path $TemplateDirectory 'windows_release_x86_64.exe').Replace('\','/')
$preset = @"
[preset.0]
name="Zero Boundary Game"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter="art/protagonist/animations/manifest.json,resources/animation/original_hand_sockets.json,resources/animation/armor_part_masks.json"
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
Invoke-ExportEngine @('--headless','--path',$workspace,'--export-release','Zero Boundary Game',$exe) 'export.log'
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw "未生成EXE：$exe" }
$startupLog = Join-Path $workspace 'standalone-gpu.log'
$startupOut = Join-Path $workspace 'standalone-stdout.log'
$startupErr = Join-Path $workspace 'standalone-stderr.log'
$process = Start-Process -FilePath $exe -ArgumentList @('--log-file', ('"' + $startupLog + '"'), '--quit-after', '180') -WorkingDirectory $destination -WindowStyle Hidden -PassThru -RedirectStandardOutput $startupOut -RedirectStandardError $startupErr
$null = $process.Handle
if (-not $process.WaitForExit(60000)) { $process.Kill(); throw '本次正式游戏EXE启动验收超时。' }
$startupText = (@($startupLog,$startupOut,$startupErr) | ForEach-Object { if (Test-Path -LiteralPath $_) { [IO.File]::ReadAllText($_) } }) -join "`n"
if ($process.ExitCode -ne 0 -or $startupText -match '(SCRIPT ERROR:|ERROR:|WARNING:)' -or $startupText -notmatch 'OpenGL') { throw "独立EXE GPU验收失败：退出码 $($process.ExitCode)；日志 $startupLog" }
@'
# 正式游戏：主角动画已接入

双击 ZeroBoundary.exe 运行正式 main.tscn 游戏；资源内嵌，无需安装 Godot。
WASD 移动，鼠标瞄准，鼠标左键射击，R 换弹，Space 冲刺，Esc 暂停/恢复。
结算界面可重试或退出。

新像素主角已接入四方向行走/待机、真实射击、换弹、受击、冲刺和倒地；箱体遮挡跟随当前动画帧显示轮廓。枪械、原脚底阴影和正式场景保留。
本次为单人原型；无联网、存档或完整关卡流程。新动画为视觉层，不改变原有移动、碰撞、弹药与伤害规则。动画资源损坏时回退为旧程序绘制。
'@ | Out-File -LiteralPath (Join-Path $destination '快速操作说明.md') -Encoding utf8
$hash = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash
$bytes = (Get-Item -LiteralPath $exe).Length
Write-Host "正式构建及GPU启动验收通过：$exe`n字节：$bytes`nSHA256：$hash`n隔离工程及完整日志：$workspace"
