[CmdletBinding()]
param(
    [string]$GodotPath = '',
    [string]$TemplateDirectory = '',
    [string]$OutputDirectory = 'builds\original-item-final'
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if (-not $GodotPath) { $GodotPath = Join-Path $projectRoot '.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe' }
if (-not $TemplateDirectory) { $TemplateDirectory = Join-Path $projectRoot '.tools\godot\export_templates\4.7.2.stable' }
foreach ($relative in @('art\protagonist\holding\torso.png','art\weapons\ar08-rift-rifle.png','art\weapons\k9-pulse-pistol.png','art\weapons\grenade-held.png','resources\animation\original_hand_sockets.json','resources\weapons\ar08_rift_rifle.tres','resources\weapons\k9_pulse_pistol.tres','resources\weapons\held_grenade.tres','scripts\animation\player_animation.gd','scripts\animation\player_hold_pose.gd','scripts\animation\weapon_hand_overlay.gd','tools\capture-original-item.gd')) {
    if (-not (Test-Path -LiteralPath (Join-Path $projectRoot $relative) -PathType Leaf)) { throw "三握姿构建缺少资源：$relative" }
}
Add-Type -AssemblyName System.Drawing
foreach ($spec in @(@('art\protagonist\holding\torso.png',192,48), @('art\weapons\ar08-rift-rifle.png',64,24), @('art\weapons\k9-pulse-pistol.png',64,16), @('art\weapons\grenade-held.png',64,16))) {
    $bitmap = [Drawing.Bitmap]::FromFile((Join-Path $projectRoot $spec[0]))
    try { if ($bitmap.Width -ne $spec[1] -or $bitmap.Height -ne $spec[2]) { throw "图片尺寸错误：$($spec[0])" } }
    finally { $bitmap.Dispose() }
}
& (Join-Path $PSScriptRoot 'build-game-animations.ps1') -GodotPath $GodotPath -TemplateDirectory $TemplateDirectory -OutputDirectory $OutputDirectory
$destination = if ([IO.Path]::IsPathRooted($OutputDirectory)) { [IO.Path]::GetFullPath($OutputDirectory) } else { [IO.Path]::GetFullPath((Join-Path $projectRoot $OutputDirectory)) }
$exe = Join-Path $destination 'ZeroBoundary.exe'
$evidence = Join-Path $projectRoot '.tools\original-item'
$null = New-Item -ItemType Directory -Path $evidence -Force
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$packLog = Join-Path $evidence "$stamp-pack-verify.log"
$packOut = Join-Path $evidence "$stamp-pack-stdout.log"
$packErr = Join-Path $evidence "$stamp-pack-stderr.log"
$script = Join-Path $PSScriptRoot 'capture-original-item.gd'
$process = Start-Process -FilePath $GodotPath -ArgumentList @('--headless','--main-pack',('"' + $exe + '"'),'--script',('"' + $script + '"'),'--log-file',('"' + $packLog + '"'),'--','--verify-pack') -WorkingDirectory $destination -WindowStyle Hidden -PassThru -RedirectStandardOutput $packOut -RedirectStandardError $packErr
$null = $process.Handle
if (-not $process.WaitForExit(60000)) { $process.Kill(); throw '内嵌PCK真实场景验证超时。' }
$packText = (@($packLog,$packOut,$packErr) | ForEach-Object { if (Test-Path -LiteralPath $_) { [IO.File]::ReadAllText($_) } }) -join "`n"
if ($process.ExitCode -ne 0 -or $packText -match '(SCRIPT ERROR:|ERROR:|WARNING:)' -or $packText -notmatch 'ORIGINAL ITEM GPU: \d+ checks, 0 failures') { throw "内嵌PCK验证失败：$($process.ExitCode)；$packLog" }
@'
# 原始动作持物版

双击 ZeroBoundary.exe 运行正式 main.tscn；所有资源内嵌，无需安装 Godot。

1：AR-08「裂隙」未来步枪双手抵肩；2：K-9 手枪双手持握；3：手雷单手持物展示。
WASD 移动，鼠标瞄准，按住左键射击，R 换弹，Space 冲刺，Esc 暂停/恢复。

裂隙主武器直接使用新PNG，枪体原生24像素宽，不再用程序方块代替。K-9保留65%显示比例与双手姿势。
单手道具只在原始人物动作的手上增加当前物品，身体/双臂/脚步像素保持原图，不额外拼接或重摆手臂。鼠标转向不改变道具的原始手持姿态，移动时跟随原手逐帧变化。
玩家枪械弹丸与闪光从真实枪口出发，包含本次后坐；身体到枪口若被墙或目标阻挡，则在第一个阻挡点处理，避免跨墙生成。
两把枪各自保存弹匣、备弹与冷却。手雷目前是单手持物展示，没有投掷/爆炸功能，不能射击或换弹。切回枪不补充弹药；切换取消未完成换弹，并有0.12秒准备时间。
移动换弹时，下身步频独立于上身装弹进度，暂停同时冻结，停止时脚步停止。死亡隐藏枪械和持握层。
本次为单人战斗原型，无联网、存档或完整关卡流程。
'@ | Out-File -LiteralPath (Join-Path $destination '快速操作说明.md') -Encoding utf8
$record = [ordered]@{ exe=$exe; bytes=(Get-Item -LiteralPath $exe).Length; sha256=(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash; pack_exit=$process.ExitCode; pack_log=$packLog; checked_at=(Get-Date).ToString('o') }
$record | ConvertTo-Json | Out-File -LiteralPath (Join-Path $evidence "$stamp-build.json") -Encoding utf8
Write-Host ($record | ConvertTo-Json)
