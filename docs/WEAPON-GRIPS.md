# 武器比例、双手持枪与单手道具

更新日期：2026-11-07。已接入正式 `scenes/main.tscn`，源码在 `codex/player-animations` 分支及 [PR #1](https://github.com/x2673769237-lgtm/zero-boundary/pull/1)，尚未合并 `main`。

按 **1** 使用 AR-08 双手抵肩；按 **2** 使用 K-9 双手手枪；按 **3** 使用手雷单手持物展示。玩家两把枪缩至上一版显示尺寸的 **65%**，手与枪口闪光共用缩放；敌人和地面弹道保持。手枪不再允许单手握姿。

![实际游戏比例与三种装备持握](../reports/stance-refinement/gpu/grip-comparison.png)

手雷目前仅用于持物外观展示，没有投掷或爆炸功能；左键不会发射子弹，R不会装弹，也不会产生枪声或协议攻击。HUD显示“持物展示”。单手姿势可供后续其他轻型道具复用。

## 移动换弹修复

上身装弹与下身步频使用独立时钟：只要实际移动速度非零，下身就继续播放行走帧，不被换弹、射击或受击覆盖。顶墙/停止时下身待机，暂停同时冻结两种时钟；死亡仍使用原完整倒地帧。

![实际主场景移动换弹连续帧](../reports/stance-refinement/moving-reload.gif)

换弹副手随真实 `reload_remaining/reload_total` 从腰包到弹匣再回握点；主手持续持枪。下身方向跟移动，上身方向跟瞄准，允许侧移和后退换弹。箱后描边使用实际合成身体 alpha，缓存保持有界。

## 装备与姿势依据

两把枪各自保存弹匣、备弹和冷却。切换装备会取消未完成换弹，有0.12秒准备时间，切回不补弹；协议运行态、在途攻击和充能连续。暂停、死亡或清场后不能通过切装备恢复战斗。

K-9战斗数值保留：12发弹匣、60备弹、每秒4发、18基础伤害、1.1秒换弹、1050像素/秒弹速。AR-08基础数值未改。

美术参考核实于2026-11-07，采用公开资料中的抵肩、前护木支撑和胸前双手前伸外观，简化到48×48像素角色。它是游戏姿势参考，不是动作捕捉或完整实兵训练模拟：

- [U.S. Army Marksmanship Unit公开训练记录](https://www.army.mil/article-amp/71615/usamu_provides_advanced_marksmanship_training_amt)，原文日期2012-01-18：枪托与肩部、支撑手与护木的接触关系。
- [USMC MCRP 3-01B Pistol Marksmanship](https://www.trngcmd.marines.mil/Portals/207/Docs/TBS/MCRP%203-01B%20Pistol%20Marksmanship.pdf)，图4-5：双手在身体前方合握手枪。官方索引内容可检索，当前PDF直读返回403。

原Player/Game/Health、碰撞、摄像机、瞄准旋转、武器节点和旧保护基线本轮未改。缺少新上身素材时回退原全身动画。

## 运行和构建

最新独立程序为 `builds/stance-refinement-final/ZeroBoundary.exe`，双击运行，无需Godot。旧构建目录保留。其他操作为WASD移动、鼠标瞄准、按住左键射击、R换弹、Space冲刺、Esc暂停。

朋友首次获取源码，在Windows PowerShell执行：

```powershell
New-Item -ItemType Directory -Path 'C:\Dev' -Force | Out-Null
git clone --branch 'codex/player-animations' 'https://github.com/x2673769237-lgtm/zero-boundary.git' 'C:\Dev\zero-boundary'
if ($LASTEXITCODE -ne 0) { throw '克隆失败，请检查私有仓库权限和Git认证。' }
Set-Location -LiteralPath 'C:\Dev\zero-boundary'
```

用Godot导入 `C:\Dev\zero-boundary\project.godot` 后按F5。构建和验证在同一项目根目录的PowerShell执行，替换为本机匹配版本的完整路径：

```powershell
$GodotPath = 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
$TemplateDirectory = 'C:\Tools\Godot\export_templates\4.7.2.stable'
& '.\tools\verify.ps1' -GodotPath $GodotPath -LogDirectory '.tools\local-reports\stance-tests'
& '.\tools\audit-resources.ps1' -LogDirectory '.tools\local-reports\stance-tests'
& '.\tools\build-stance-refinement.ps1' -GodotPath $GodotPath -TemplateDirectory $TemplateDirectory -OutputDirectory 'builds\stance-refinement-final'
& '.\builds\stance-refinement-final\ZeroBoundary.exe'
```

EXE、引擎和日志不进入Git；源码、素材、截图和动图进入仓库。实际21套测试和最终EXE/PCK证据见 [本轮交付报告](../reports/stance-refinement/DELIVERY.md)。上一版 [分类持握交付记录](../reports/weapon-grips/DELIVERY.md) 保留为历史证据。
