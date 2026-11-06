[CmdletBinding()]
param(
    [string]$GodotPath = 'C:\Users\Administrator\Documents\ChatGPT\禁区掠夺者：零界\.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe',
    [string]$TemplateDirectory = 'C:\Users\Administrator\Documents\ChatGPT\禁区掠夺者：零界\.tools\godot\export_templates\4.7.2.stable',
    [string]$OutputDirectory = 'builds\weapon-grips-final'
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
foreach ($relative in @('art\protagonist\holding\torso.png','art\weapons\k9-pulse-pistol.png','resources\weapons\k9_pulse_pistol.tres','scripts\animation\player_hold_pose.gd','scripts\animation\weapon_hand_overlay.gd','tools\capture-weapon-grips.gd')) {
    if (-not (Test-Path -LiteralPath (Join-Path $projectRoot $relative) -PathType Leaf)) { throw "三握姿构建缺少资源：$relative" }
}
Add-Type -AssemblyName System.Drawing
foreach ($spec in @(@('art\protagonist\holding\torso.png',192,48), @('art\weapons\k9-pulse-pistol.png',64,16))) {
    $bitmap = [Drawing.Bitmap]::FromFile((Join-Path $projectRoot $spec[0]))
    try { if ($bitmap.Width -ne $spec[1] -or $bitmap.Height -ne $spec[2]) { throw "图片尺寸错误：$($spec[0])" } }
    finally { $bitmap.Dispose() }
}
& (Join-Path $PSScriptRoot 'build-game-animations.ps1') -GodotPath $GodotPath -TemplateDirectory $TemplateDirectory -OutputDirectory $OutputDirectory
$destination = if ([IO.Path]::IsPathRooted($OutputDirectory)) { [IO.Path]::GetFullPath($OutputDirectory) } else { [IO.Path]::GetFullPath((Join-Path $projectRoot $OutputDirectory)) }
$exe = Join-Path $destination 'ZeroBoundary.exe'
$evidence = Join-Path $projectRoot '.tools\weapon-grip-checks'
$null = New-Item -ItemType Directory -Path $evidence -Force
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$packLog = Join-Path $evidence "$stamp-pack-verify.log"
$packOut = Join-Path $evidence "$stamp-pack-stdout.log"
$packErr = Join-Path $evidence "$stamp-pack-stderr.log"
$script = Join-Path $PSScriptRoot 'capture-weapon-grips.gd'
$process = Start-Process -FilePath $GodotPath -ArgumentList @('--headless','--main-pack',('"' + $exe + '"'),'--script',('"' + $script + '"'),'--log-file',('"' + $packLog + '"'),'--','--verify-pack') -WorkingDirectory $destination -WindowStyle Hidden -PassThru -RedirectStandardOutput $packOut -RedirectStandardError $packErr
$null = $process.Handle
if (-not $process.WaitForExit(60000)) { $process.Kill(); throw '内嵌PCK真实场景验证超时。' }
$packText = (@($packLog,$packOut,$packErr) | ForEach-Object { if (Test-Path -LiteralPath $_) { [IO.File]::ReadAllText($_) } }) -join "\n"
if ($process.ExitCode -ne 0 -or $packText -match '(SCRIPT ERROR:|ERROR:|WARNING:)' -or $packText -notmatch 'WEAPON GRIPS GPU: \d+ checks, 0 failures') { throw "内嵌PCK验证失败：$($process.ExitCode)；$packLog" }
@'
# 三种持握与 K-9 手枪正式游戏

双击 ZeroBoundary.exe 运行正式 main.tscn；所有资源内嵌，无需安装 Godot。

1：AR-08 步枪双手抵肩；2：K-9 手枪双手持握；3：K-9 单手持握。
WASD 移动，鼠标瞄准，按住左键射击，R 换弹，Space 冲刺，Esc 暂停/恢复。

两把枪各自保存弹匣、备弹与冷却。2/3 使用同一把 K-9，不补充弹药。换武器取消未完成换弹；切换不同武器有 0.12 秒准备时间。
新四向上身与手臂按真实武器握点合成，随瞄准与后坐更新；单手副手不接触枪。死亡隐藏枪械和持握层。
本次为单人战斗原型，无联网、存档或完整关卡流程。
'@ | Out-File -LiteralPath (Join-Path $destination '快速操作说明.md') -Encoding utf8
$record = [ordered]@{ exe=$exe; bytes=(Get-Item -LiteralPath $exe).Length; sha256=(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash; pack_exit=$process.ExitCode; pack_log=$packLog; checked_at=(Get-Date).ToString('o') }
$record | ConvertTo-Json | Out-File -LiteralPath (Join-Path $evidence "$stamp-build.json") -Encoding utf8
Write-Host ($record | ConvertTo-Json)
