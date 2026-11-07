# 主角动画与三分类持握已接入正式游戏

按 **4** 切换巡行装甲和沙灰装甲。持枪肩甲、袖子和手套跟随当前装备，单手继续使用完整人物帧。详见 [装甲外观与接入说明](ARMOR-APPEARANCES.md)。

更新日期：2026-11-08。从 `scenes/main.tscn` 启动即使用四方向玩家动画、三分类持握和 K-9 手枪。协议试验场复用同一个玩家场景。独立动画预览继续保留。

## 运行最新版本

最新本地独立构建为 `builds/energy-weapons-final/ZeroBoundary.exe`，双击运行，无需安装 Godot。旧 `builds/muzzle-rifle-final/`、`builds/weapon-grips-final/` 和 `builds/player-integration-final/` 保留为历史版本。

源码位于 [PR #1](https://github.com/x2673769237-lgtm/zero-boundary/pull/1) 的 `codex/player-animations` 分支，尚未合并 `main`。朋友获取本轮源码，在 Windows PowerShell 执行：

```powershell
New-Item -ItemType Directory -Path 'C:\Dev' -Force | Out-Null
git clone --branch 'codex/player-animations' 'https://github.com/x2673769237-lgtm/zero-boundary.git' 'C:\Dev\zero-boundary'
if ($LASTEXITCODE -ne 0) { throw '克隆失败，请检查仓库权限和 Git 认证。' }
Set-Location -LiteralPath 'C:\Dev\zero-boundary'
```

已有 clone 时先保存自己的改动，再 fetch 并切换此分支。用 Godot 导入 `C:\Dev\zero-boundary\project.godot`，按 **F5** 运行主游戏。Git 不包含 `builds/`、引擎和导出模板，首次 clone 需要本地导入或构建。

操作：WASD移动、鼠标瞄准/左键射击、Space冲刺、Esc暂停；**1为AR-08「裂隙」未来步枪，2为K-9双手手枪，3为手雷单手持物展示**。两枪使用能量，耗空后自动充能（AR-08 1.4秒、K-9 1.1秒），不播放换弹，R无效；蓝/橙/红分别表示就绪/充能中/耗尽。靠近出生点左上方补给点按 **E** 可重复补满两枪。切枪保留各自储能、冷却和充能进度，有0.12秒准备时间。手雷仍无投掷/爆炸。详细规则见 [武器说明](WEAPON-GRIPS.md)。

![原始人物动作与单手持物的正式游戏对照](../reports/original-item/gpu/original-and-item.png)

[主武器与枪口起射对照](../reports/muzzle-rifle/gpu/muzzle-origin-comparison.png)

[旧手动武器移动换弹记录](../reports/muzzle-rifle/moving-reload.gif)：此为历史行为；当前两枪自动充能，不播放装填动作。

## 实际状态与视觉约束

- 枪械模式下，下身按实际移动选择方向与独立步频，射击/充能/受击不重置步频；顶墙或停止时待机。四方向头胸按瞄准选择，充能期间继续维持持枪动作。
- 枪械主手贴真实握把，步枪副手贴护木，手枪副手靠握把。枪械随瞄准旋转，没有烘焙进人物图。
- 单手道具使用原始人物完整帧，身体与双臂像素保持原图，只将当前物品放到该帧的原手位。待机、行走、受击和冲刺都沿用原动作；人物朝向和道具姿态不受鼠标转向影响，不额外合成手臂或手套。
- 只有成功射击触发反馈；持枪的手与头胸/肩跟随实际后坐，脚底锚点保持。旧手动换弹手部路径继续供显式非能量配置使用，两把正式能量枪不触发该路径。
- 真实掉血触发受击；冲刺跟随真实剩余时间。死亡恢复原完整侧倒动画，隐藏枪和持握层；暂停冻结，重新部署创建全新状态。
- 武器节点保留原位置；枪械按瞄准方向前后排序，道具按原人物朝向排序并跟随原手位。Weapon从抬高枪轴瞄准，玩家子弹与闪光从真实枪口起射，包含后坐和贴墙前缀检查。原脚底影、摄像机、碰撞与玩家移动/生命控制保持。
- 箱体沿用透明与排序逻辑；箱后轮廓取实际身体 alpha，枪械模式使用合成身体，单手模式使用原始全身帧，不包含武器或道具。箱前和死亡时不显示穿透轮廓。

原44帧动画包规格见 [动画包说明](PLAYER-ANIMATIONS.md)。枪械模式保留四向头胸与独立腿部步频；单手模式直接显示完整原帧，四向待机、行走、受击和冲刺共28帧各有原手位记录。死亡使用原共享侧倒帧并隐藏装备。

## 实现与验证

`VisualController` 观察玩家、生命与武器状态；`PlayerAnimation` 保留状态和步频。`PlayerHoldPose` 在枪械模式合成身体与双臂，手套层覆盖握把；单手模式则复制完整原始RGBA帧并关闭手套层，使用 `resources/animation/original_hand_sockets.json` 中的原手位放置物品。两种模式复用一张纹理，轮廓读取实际显示的身体，缓存只保留当前项。

缺少新头胸素材时回退原完整动画，缺少原动画清单时回退旧程序绘制；移除组件会恢复其拥有的视觉属性并清理手套层。Windows导出显式包含原手位JSON，保证独立EXE与编辑器使用同一份数据。

`Weapon` 管理两把枪和一个非战斗持物槽；可用能量、储能与充能进度按两枪分别保存。手枪只允许双手持握，单手配置用于手雷等道具。`Game`仅增加补给点接入；原Player/Health、碰撞与摄像机保持，原保护基线没有重录。

在项目根目录的 PowerShell 执行验证：

```powershell
Set-Location -LiteralPath 'C:\Dev\zero-boundary'
$GodotPath = 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
& '.\tools\verify.ps1' -GodotPath $GodotPath -LogDirectory '.tools\local-reports\original-item-tests'
& '.\tools\audit-resources.ps1' -LogDirectory '.tools\local-reports\original-item-tests'
```

验证器执行28套测试及场景启动检查，包含原始全身帧与单手物品锚点。实际运行结果与设备相关，以本次日志为准。构建使用匹配版本的编辑器和 Windows 导出模板，在隔离副本导出：

```powershell
$TemplateDirectory = 'C:\Tools\Godot\export_templates\4.7.2.stable'
& '.\tools\build-energy-weapons.ps1' -GodotPath $GodotPath -TemplateDirectory $TemplateDirectory -OutputDirectory 'builds\energy-weapons-final'
& '.\builds\energy-weapons-final\ZeroBoundary.exe'
```

实际测试、正式 main 场景 GPU 对照和 EXE/PCK 证据见 [本轮交付记录](../reports/energy-weapons/DELIVERY.md)。[枪口弹道报告](../reports/muzzle-rifle/DELIVERY.md) 和 [动画接入报告](../reports/player-integration/DELIVERY.md) 保留为历史证据。本项目仍为单机开发原型，没有新增联网、存档或完整关卡。
