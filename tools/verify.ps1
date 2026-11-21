param(
    [string]$GodotPath = (Join-Path $PSScriptRoot '..\.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe'),
    [string]$LogDirectory = 'reports'
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path -LiteralPath $GodotPath)) { throw "Godot不存在：$GodotPath。先运行 tools\provision-engine.ps1 或用 -GodotPath 指定编辑器。" }
$logDir = if ([IO.Path]::IsPathRooted($LogDirectory)) { $LogDirectory } else { Join-Path $projectRoot $LogDirectory }
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
function Invoke-Check([string]$Name, [string[]]$Arguments) {
    $output = & $GodotPath @Arguments 2>&1
    $code = $LASTEXITCODE
    $logPath = Join-Path $logDir "$Name.log"
    $output | Set-Content -LiteralPath $logPath -Encoding utf8
    $output | Select-Object -Last 7 | Write-Host
    if ($code -ne 0 -or ($output -match '(?m)(SCRIPT ERROR:|ERROR:|WARNING:)')) { throw "$Name 验证失败，退出码 $code；参阅 $logPath" }
}
Invoke-Check 'import' @('--headless','--path',$projectRoot,'--editor','--quit-after','120')
Invoke-Check 'tests-core-integration' @('--headless','--path',$projectRoot,'--script','res://tests/run_tests.gd')
Invoke-Check 'tests-enemy' @('--headless','--path',$projectRoot,'--script','res://tests/test_enemy.gd')
Invoke-Check 'tests-hud' @('--headless','--path',$projectRoot,'--script','res://tests/test_hud.gd')
Invoke-Check 'tests-depth' @('--headless','--path',$projectRoot,'--script','res://tests/test_depth.gd')
Invoke-Check 'tests-m02-combat' @('--headless','--path',$projectRoot,'--script','res://tests/test_m02_combat.gd')
Invoke-Check 'tests-m02-audio' @('--headless','--path',$projectRoot,'--script','res://tests/test_m02_audio.gd')
Invoke-Check 'tests-m02-ai' @('--headless','--path',$projectRoot,'--script','res://tests/test_m02_ai.gd')
Invoke-Check 'tests-m02-hud' @('--headless','--path',$projectRoot,'--script','res://tests/test_m02_hud.gd')
Invoke-Check 'tests-m02-protection' @('--headless','--path',$projectRoot,'--script','res://tests/test_m02_protection.gd')
Invoke-Check 'tests-m03-resource' @('--headless','--path',$projectRoot,'--script','res://tests/test_m03_resource.gd')
Invoke-Check 'tests-m03-protocol' @('--headless','--path',$projectRoot,'--script','res://tests/test_m03_protocol.gd')
Invoke-Check 'tests-m03-lab' @('--headless','--path',$projectRoot,'--script','res://tests/test_m03_lab.gd')
Invoke-Check 'tests-m03-review' @('--headless','--path',$projectRoot,'--script','res://tests/test_m03_review.gd')
Invoke-Check 'tests-player-animation' @('--headless','--path',$projectRoot,'--script','res://tests/test_player_animation.gd')
Invoke-Check 'tests-player-visual-protection' @('--headless','--path',$projectRoot,'--script','res://tests/test_player_visual_protection.gd')
Invoke-Check 'tests-player-animation-integration' @('--headless','--path',$projectRoot,'--script','res://tests/test_player_animation_integration.gd')
Invoke-Check 'tests-weapon-inventory' @('--headless','--path',$projectRoot,'--script','res://tests/test_weapon_inventory.gd')
Invoke-Check 'tests-weapon-grips' @('--headless','--path',$projectRoot,'--script','res://tests/test_weapon_grips.gd')
Invoke-Check 'tests-player-locomotion' @('--headless','--path',$projectRoot,'--script','res://tests/test_player_locomotion.gd')
Invoke-Check 'tests-equipment-visuals' @('--headless','--path',$projectRoot,'--script','res://tests/test_equipment_visuals.gd')
Invoke-Check 'tests-singlehand-angles' @('--headless','--path',$projectRoot,'--script','res://tests/test_singlehand_angles.gd')
Invoke-Check 'tests-original-item-pose' @('--headless','--path',$projectRoot,'--script','res://tests/test_original_item_pose.gd')
Invoke-Check 'tests-armored-pose' @('--headless','--path',$projectRoot,'--script','res://tests/test_armored_pose.gd')
Invoke-Check 'tests-armor-equipment' @('--headless','--path',$projectRoot,'--script','res://tests/test_armor_equipment.gd')
Invoke-Check 'tests-energy-weapons' @('--headless','--path',$projectRoot,'--script','res://tests/test_energy_weapons.gd')
Invoke-Check 'tests-armor-parts' @('--headless','--path',$projectRoot,'--script','res://tests/test_armor_parts.gd')
Invoke-Check 'tests-player-visual-scale' @('--headless','--path',$projectRoot,'--script','res://tests/test_player_visual_scale.gd')
Invoke-Check 'tests-vanguard-appearance' @('--headless','--path',$projectRoot,'--script','res://tests/test_vanguard_appearance.gd')
Invoke-Check 'tests-character-detail' @('--headless','--path',$projectRoot,'--script','res://tests/test_character_detail.gd')
Invoke-Check 'tests-weapon-detail' @('--headless','--path',$projectRoot,'--script','res://tests/test_weapon_detail.gd')
Invoke-Check 'tests-weapon-orientation' @('--headless','--path',$projectRoot,'--script','res://tests/test_weapon_orientation.gd')
Invoke-Check 'tests-grip-silhouette' @('--headless','--path',$projectRoot,'--script','res://tests/test_grip_silhouette.gd')
Invoke-Check 'tests-muzzle-ballistics' @('--headless','--path',$projectRoot,'--script','res://tests/test_muzzle_ballistics.gd')
Invoke-Check 'tests-future-primary' @('--headless','--path',$projectRoot,'--script','res://tests/test_future_primary.gd')
Invoke-Check 'tests-m04-art' @('--headless','--path',$projectRoot,'--script','res://tests/test_m04_art.gd')
Invoke-Check 'protocol-lab-smoke' @('--headless','--path',$projectRoot,'res://scenes/protocol_lab.tscn','--fixed-fps','60','--quit-after','180')
Invoke-Check 'protocol-launch-smoke' @('--headless','--path',$projectRoot,'--fixed-fps','60','--quit-after','180','--','--protocol-lab')
Invoke-Check 'main-smoke' @('--headless','--path',$projectRoot,'--fixed-fps','60','--quit-after','1800')
Write-Host '全部命令完成，且无 Error/Warning。'
