# 裂隙主武器、真实枪口与单手道具

按 **4** 切换巡行装甲和沙灰装甲。持枪肩甲、袖子和手套跟随当前装备，单手继续使用完整人物帧。详见 [装甲外观与接入说明](ARMOR-APPEARANCES.md)。

更新日期：2026-11-08。已接入正式 `scenes/main.tscn`，源码在 `codex/player-animations` 分支及 [PR #1](https://github.com/x2673769237-lgtm/zero-boundary/pull/1)，尚未合并 `main`。

按 **1** 使用 AR-08「裂隙」未来脉冲步枪；按 **2** 使用 K-9 双手手枪；按 **3** 使用手雷单手持物展示。新主武器直接绑定 `art/weapons/ar08-rift-rifle.png`，枪托、握把、护木与能量槽来自同一张生产贴图，原生枪体24×9像素，以1.0比例显示；K-9保留0.65比例。手枪保持双手，单手留给道具。

![正式PNG与游戏实装是同一张贴图](../reports/muzzle-rifle/gpu/primary-art-and-game.png)

手雷目前仅用于持物外观展示，没有投掷或爆炸功能；左键不会发射子弹，R不会装弹，也不会产生枪声或协议攻击。HUD显示“持物展示”。单手姿势可供后续其他轻型道具复用。

单手道具直接使用原始48×48完整人物帧，保留身体、双臂和脚步像素，只在原画的手上增加当前物品。待机、四帧行走、受击和冲刺分别跟随原帧手位；鼠标转向不改变人物朝向或道具姿态。单手模式不再合成手臂，也不额外补绘手套。死亡使用原倒地动画并隐藏物品。

手位记录在 `resources/animation/original_hand_sockets.json`，覆盖四向待机、行走、受击和冲刺共28帧；每帧坐标取自原图的手套或手腕像素。游戏与导出的EXE使用同一份数据。

![原始全身动作与只添加道具的游戏画面](../reports/original-item/gpu/original-and-item.png)

## 枪口弹道

玩家子弹的物理起点、可见起点和闪光共用实际枪口变换，包含当前贴图比例与本次后坐；不再从人物脚底生成，也不再额外上移8像素。瞄准沿抬高后的枪轴指向鼠标，移动后开火会使用最新人物位置重新对齐。初始尾迹长度为零，随后只覆盖已经飞过的距离。

开火前即时检查人物身体到枪口的阻挡段。枪口跨过薄墙时，在首个阻挡点处理一次命中，不会在墙外直接生成可见子弹。玩家命中反馈使用相同坐标；敌人与直接构造弹丸的旧默认显示行为保留。

![真实枪口起射四向验证](../reports/muzzle-rifle/gpu/muzzle-origin-comparison.png)

## 移动换弹修复

上身装弹与下身步频使用独立时钟：只要实际移动速度非零，下身就继续播放行走帧，不被换弹、射击或受击覆盖。顶墙/停止时下身待机，暂停同时冻结两种时钟；死亡仍使用原完整倒地帧。

![实际主场景移动换弹连续帧](../reports/muzzle-rifle/moving-reload.gif)

换弹副手随真实 `reload_remaining/reload_total` 从腰包到弹匣再回握点；主手持续持枪。下身方向跟移动，上身方向跟瞄准，允许侧移和后退换弹。箱后描边使用实际合成身体 alpha，缓存保持有界。

## 装备与姿势依据

两把枪各自保存弹匣、备弹和冷却。切换装备会取消未完成换弹，有0.12秒准备时间，切回不补弹；协议运行态、在途攻击和充能连续。暂停、死亡或清场后不能通过切装备恢复战斗。

K-9战斗数值保留：12发弹匣、60备弹、每秒4发、18基础伤害、1.1秒换弹、1050像素/秒弹速。AR-08基础数值未改。

美术参考核实于2026-11-07，采用公开资料中的抵肩、前护木支撑和胸前双手前伸外观，简化到48×48像素角色。它是游戏姿势参考，不是动作捕捉或完整实兵训练模拟：

- [U.S. Army Marksmanship Unit公开训练记录](https://www.army.mil/article-amp/71615/usamu_provides_advanced_marksmanship_training_amt)，原文日期2012-01-18：枪托与肩部、支撑手与护木的接触关系。
- [USMC MCRP 3-01B Pistol Marksmanship](https://www.trngcmd.marines.mil/Portals/207/Docs/TBS/MCRP%203-01B%20Pistol%20Marksmanship.pdf)，图4-5：双手在身体前方合握手枪。官方索引内容可检索，当前PDF直读返回403。

原Player/Game/Health、世界碰撞、摄像机、武器节点位置和旧保护基线本轮未改；本轮只调整单手道具的身体显示与物品绘制变换，保留既有枪械姿势和枪口弹道。缺少新上身素材时回退原全身动画。默认装备为每个武器浅复制数值配置，保持PNG引用共享，避免一局调参污染下一局。

## 运行和构建

最新独立程序为 `builds/modular-armor-final/ZeroBoundary.exe`，双击运行，无需Godot。旧构建目录保留。其他操作为WASD移动、鼠标瞄准、按住左键射击、R换弹、Space冲刺、Esc暂停。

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
& '.\tools\verify.ps1' -GodotPath $GodotPath -LogDirectory '.tools\local-reports\original-item-tests'
& '.\tools\audit-resources.ps1' -LogDirectory '.tools\local-reports\original-item-tests'
& '.\tools\build-modular-armor.ps1' -GodotPath $GodotPath -TemplateDirectory $TemplateDirectory -OutputDirectory 'builds\modular-armor-final'
& '.\builds\modular-armor-final\ZeroBoundary.exe'
```

EXE、引擎和日志不进入Git；源码、素材、截图和动图进入仓库。验证器执行27套测试；本轮结果、装甲对照和最终EXE/PCK证据见 [本轮交付报告](../reports/modular-armor/DELIVERY.md)。[裂隙与枪口交付记录](../reports/muzzle-rifle/DELIVERY.md) 和 [分类持握交付记录](../reports/weapon-grips/DELIVERY.md) 保留为历史证据，其中旧单手姿势已被本轮原始动作持物替代。
