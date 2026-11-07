[CmdletBinding()]
param(
    [string]$GodotPath = '',
    [string]$TemplateDirectory = '',
    [string]$OutputDirectory = 'builds\energy-weapons-final'
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if (-not $GodotPath) { $GodotPath = Join-Path $projectRoot '.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe' }
if (-not $TemplateDirectory) { $TemplateDirectory = Join-Path $projectRoot '.tools\godot\export_templates\4.7.2.stable' }
foreach ($relative in @('art\protagonist\holding\torso.png','art\weapons\ar08-rift-rifle.png','art\weapons\k9-pulse-pistol.png','art\weapons\grenade-held.png','resources\animation\original_hand_sockets.json','resources\armor\scout_armor.tres','resources\armor\urban_armor.tres','scripts\equipment\armor_appearance.gd','scripts\equipment\player_armor.gd','scripts\world\energy_supply.gd','scripts\combat\weapon_state.gd','resources\weapons\ar08_rift_rifle.tres','resources\weapons\k9_pulse_pistol.tres','resources\weapons\held_grenade.tres','scripts\animation\player_animation.gd','scripts\animation\player_hold_pose.gd','scripts\animation\weapon_hand_overlay.gd','tools\capture-energy-weapons.gd')) {
    if (-not (Test-Path -LiteralPath (Join-Path $projectRoot $relative) -PathType Leaf)) { throw "能量武器构建缺少资源：$relative" }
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
$evidence = Join-Path $projectRoot '.tools\energy-weapons'
$null = New-Item -ItemType Directory -Path $evidence -Force
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$packLog = Join-Path $evidence "$stamp-pack-verify.log"
$packOut = Join-Path $evidence "$stamp-pack-stdout.log"
$packErr = Join-Path $evidence "$stamp-pack-stderr.log"
$script = Join-Path $PSScriptRoot 'capture-energy-weapons.gd'
$process = Start-Process -FilePath $GodotPath -ArgumentList @('--headless','--main-pack',('"' + $exe + '"'),'--script',('"' + $script + '"'),'--log-file',('"' + $packLog + '"'),'--','--verify-pack') -WorkingDirectory $destination -WindowStyle Hidden -PassThru -RedirectStandardOutput $packOut -RedirectStandardError $packErr
$null = $process.Handle
if (-not $process.WaitForExit(60000)) { $process.Kill(); throw '内嵌PCK真实场景验证超时。' }
$packText = (@($packLog,$packOut,$packErr) | ForEach-Object { if (Test-Path -LiteralPath $_) { [IO.File]::ReadAllText($_) } }) -join "`n"
if ($process.ExitCode -ne 0 -or $packText -match '(SCRIPT ERROR:|ERROR:|WARNING:)' -or $packText -notmatch 'ENERGY WEAPONS GPU: \d+ checks, 0 failures') { throw "内嵌PCK验证失败：$($process.ExitCode)；$packLog" }
@'
# 能量武器与补能点版

双击 ZeroBoundary.exe 运行正式 main.tscn；所有资源内嵌，无需安装 Godot。

1：AR-08「裂隙」未来步枪双手抵肩；2：K-9 手枪双手持握；3：手雷单手持物展示；4：切换巡行/沙灰装甲外观。
WASD 移动，鼠标瞄准，按住左键射击，E 靠近能源补给点补能，Space 冲刺，Esc 暂停/恢复。

枪械手臂按上臂、肘部、前臂和肩甲分层显示；肩甲使用当前装甲贴图，持枪时不再被袖子覆盖。按4切换当前两套装甲外观，左上角显示装备名称。切装不重置动作、步频、充能进度或储能；暂停、死亡与清场时禁用换装。装甲目前只改变外观，不新增减伤、掉落或背包规则。
单手道具只在原始人物动作的手上增加当前物品，身体/双臂/脚步姿势保持原图，颜色使用当前装甲，不额外拼接或重摆手臂。鼠标转向不改变道具的原始手持姿态，移动时跟随原手逐帧变化。
玩家枪械弹丸与闪光从真实枪口出发，包含本次后坐；身体到枪口若被墙或目标阻挡，则在第一个阻挡点处理，避免跨墙生成。
两把枪使用能量：蓝色为就绪，橙色为充能中，红色为能量耗尽。可用能量耗空后自动消耗储能补充，裂隙需1.4秒、K-9需1.1秒；R无效，不播放换弹动作。收起的枪继续充能，两枪分别保存储能和冷却，切换有0.12秒准备时间。手雷仍只展示持物，不包含投掷/爆炸。
出生点左上方有能源补给点，靠近后按E可重复补满两把枪的可用能量和储能；离开范围、暂停、死亡或清场时不能补能。自动充能不打断移动和持枪，暂停冻结进度，死亡隐藏枪械和持握层。
本次为单人战斗原型，无联网、存档或完整关卡流程。
'@ | Out-File -LiteralPath (Join-Path $destination '快速操作说明.md') -Encoding utf8
$record = [ordered]@{ exe=$exe; bytes=(Get-Item -LiteralPath $exe).Length; sha256=(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash; pack_exit=$process.ExitCode; pack_log=$packLog; checked_at=(Get-Date).ToString('o') }
$record | ConvertTo-Json | Out-File -LiteralPath (Join-Path $evidence "$stamp-build.json") -Encoding utf8
Write-Host ($record | ConvertTo-Json)
