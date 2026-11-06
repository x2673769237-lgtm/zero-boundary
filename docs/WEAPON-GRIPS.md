# 三分类持握与 K-9 手枪

更新日期：2026-11-07。功能已接入正式 `scenes/main.tscn`，运行游戏即可使用；当前源码在 `codex/player-animations` 分支和 [PR #1](https://github.com/x2673769237-lgtm/zero-boundary/pull/1)，尚未合并 `main`。

按 **1** 使用 AR-08 步枪双手持握，主手握后把、副手握护木；按 **2** 使用 K-9 手枪双手持握，双手在握把附近合拢；按 **3** 使用同一把 K-9 单手持握，副手自然放松并随步频摆动。其余操作：WASD 移动、鼠标瞄准、按住左键射击、R 换弹、Space 冲刺、Esc 暂停。

![正式游戏步枪、双手手枪与单手手枪对照](../reports/weapon-grips/gpu/grip-comparison.png)

## 两把枪，三种姿势

AR-08 和 K-9 分别保存弹匣、备弹与冷却。**2 和 3 共享同一把 K-9 的弹药状态**，切换握姿不会生成新弹匣或补充弹药。切换不同武器有 **0.12 秒**准备时间，取消当前未完成换弹，不返还或复制弹药；换回原武器仍使用它自己的剩余状态。

武器切换不会重新获得或装备协议，不重置协议充能。暂停、死亡或本局清场后，切枪不能恢复战斗。

K-9 是原创虚构脉冲手枪，当前静态配置如下；每秒发数表示射速，与画面帧率无关：

| 配置 | 数值 |
| --- | --- |
| 弹匣容量 / 初始备弹 | 12 / 60 |
| 射速 | 每秒4发 |
| 基础伤害 | 18 |
| 换弹时间 | 1.1秒 |
| 弹速 | 1050像素/秒 |

AR-08 的原基础数值保留。配置来源为 `resources/weapons/k9_pulse_pistol.tres`；运行时与 HUD 展示当前实际武器及单手状态。

## 持握如何跟随实际战斗

四方向无臂头胸随瞄准，腿部沿真实移动方向和步频；双段像素手臂连接肩部与武器的实际握点。主手与双手模式副手会跟随任意瞄准角和真实后坐，不依赖旧全身图里垂在身侧的手。头胸/肩有最多1像素后坐，脚底锚点保持。

换弹副手随真实归一化进度访问腰包、弹匣与返回点，主手持续握枪；单手模式平时的另一只手不接触枪。步枪枪托抬到肩高，人物坐标系的视觉偏移随瞄准换算，左右转向不会上下翻转。枪向上时在身体后，向下时在身体前，武器节点位置和瞄准旋转保留。箱后轮廓取实际身体、双臂和手套的合成 alpha，不将枪计入身体轮廓。

死亡恢复原完整倒地动画并隐藏枪及持握层。暂停冻结；重新部署重建状态与唯一信号绑定。缺少新头胸图时回退上一轮完整人物动画。

## 获取、运行与构建

最新本地可执行文件为 `builds/weapon-grips-final/ZeroBoundary.exe`，内嵌资源，双击即可运行。旧动画构建 `builds/player-integration-final/` 保留作历史版本。Git 仓库不包含 EXE、引擎与导出模板。

朋友首次获取，在 Windows PowerShell 执行：

```powershell
New-Item -ItemType Directory -Path 'C:\Dev' -Force | Out-Null
git clone --branch 'codex/player-animations' 'https://github.com/x2673769237-lgtm/zero-boundary.git' 'C:\Dev\zero-boundary'
if ($LASTEXITCODE -ne 0) { throw '克隆失败，请确认私有仓库权限和 Git 认证。' }
Set-Location -LiteralPath 'C:\Dev\zero-boundary'
```

在 Godot 导入 `C:\Dev\zero-boundary\project.godot` 后按 F5。构建时在同一项目根目录 PowerShell 指定本机匹配的编辑器和模板完整路径：

```powershell
$GodotPath = 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
$TemplateDirectory = 'C:\Tools\Godot\export_templates\4.7.2.stable'
& '.\tools\build-weapon-grips.ps1' -GodotPath $GodotPath -TemplateDirectory $TemplateDirectory -OutputDirectory 'builds\weapon-grips-final'
& '.\builds\weapon-grips-final\ZeroBoundary.exe'
```

此脚本检查新素材，在隔离副本导出并验证内嵌 PCK。`Weapon` 本轮加入库存与切换功能；`Player`、`Game`、`Health` 的原控制继续受保护。

完整验证命令见 [正式动画接入说明](PLAYER-ANIMATIONS-IN-GAME.md)，实际测试、GPU 截图与最终 EXE 记录见 [本轮交付报告](../reports/weapon-grips/DELIVERY.md)。这些是对应环境的运行证据，不等于其他设备已完成验证。
