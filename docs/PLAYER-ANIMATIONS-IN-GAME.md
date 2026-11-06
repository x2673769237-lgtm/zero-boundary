# 主角动画与三分类持握已接入正式游戏

更新日期：2026-11-07。从 `scenes/main.tscn` 启动即使用四方向玩家动画、三分类持握和 K-9 手枪。协议试验场复用同一个玩家场景。独立动画预览继续保留。

## 运行最新版本

最新本地独立构建为 `builds/weapon-grips-final/ZeroBoundary.exe`，双击运行，无需安装 Godot。旧 `builds/player-integration-final/` 为上一轮动画接入历史构建，不包含本轮完整武器切换与持握功能。

源码位于 [PR #1](https://github.com/x2673769237-lgtm/zero-boundary/pull/1) 的 `codex/player-animations` 分支，尚未合并 `main`。朋友获取本轮源码，在 Windows PowerShell 执行：

```powershell
New-Item -ItemType Directory -Path 'C:\Dev' -Force | Out-Null
git clone --branch 'codex/player-animations' 'https://github.com/x2673769237-lgtm/zero-boundary.git' 'C:\Dev\zero-boundary'
if ($LASTEXITCODE -ne 0) { throw '克隆失败，请检查仓库权限和 Git 认证。' }
Set-Location -LiteralPath 'C:\Dev\zero-boundary'
```

已有 clone 时先保存自己的改动，再 fetch 并切换此分支。用 Godot 导入 `C:\Dev\zero-boundary\project.godot`，按 **F5** 运行主游戏。Git 不包含 `builds/`、引擎和导出模板，首次 clone 需要本地导入或构建。

操作：WASD 移动、鼠标瞄准/左键射击、R 换弹、Space 冲刺、Esc 暂停；**1 为 AR-08 双手步枪，2 为 K-9 双手手枪，3 为同一把 K-9 单手持握**。两枪分别保存弹药和冷却，2/3 共享 K-9 弹药，切姿势不补弹。切换不同武器有 0.12 秒准备时间，并取消未完成换弹；取消不会凭空增加弹药。详细规则见 [武器与持握说明](WEAPON-GRIPS.md)。

![正式游戏三种持握](../reports/weapon-grips/gpu/grip-comparison.png)

## 实际状态与视觉约束

- 下身按实际移动选择方向与步频；顶墙时待机，停止保留朝向。四方向无臂头胸按武器瞄准方向选择，不再要求移动与瞄准一致。
- 主手贴真实握把，步枪副手贴护木，手枪副手靠握把；单手模式副手自然垂侧并随步频摆动。独立武器仍旋转，枪械没有烘焙进人物图。
- 只有成功射击触发反馈；手与头胸/肩跟随实际后坐，脚底锚点保持。换弹副手按真实 `reload_total/reload_remaining` 在腰包、弹匣和握点之间移动。
- 真实掉血触发受击；冲刺跟随真实剩余时间。死亡恢复原完整侧倒动画，隐藏枪和持握层；暂停冻结，重新部署创建全新状态。
- 武器保留原位置、瞄准旋转和地面弹道。向上瞄准在身体后，向下在身体前。原脚底影、摄像机、碰撞与玩家移动/生命控制保持。
- 箱体沿用透明与排序逻辑；箱后轮廓取实际合成身体、手臂和手套的 alpha，不包含枪械。箱前和死亡时不显示穿透轮廓。

待机、受击和冲刺使用关键姿势；死亡使用原共享侧倒帧。原44帧动画包继续提供状态和腿部，规格见 [动画包说明](PLAYER-ANIMATIONS.md)。本轮新增四方向头胸片与独立 K-9 PNG。

## 实现与验证

`VisualController` 观察玩家、生命与武器状态；`PlayerAnimation` 保留状态和步频，`PlayerHoldPose` 在 CPU 合成身体与双臂，并复用一张纹理。武器子级手套层确保手套显示在握把表面。轮廓读取该实际合成图，瞄准缓存只保留当前项。缺少新头胸素材时回退原完整动画，缺少原动画清单时回退旧程序绘制；移除组件会恢复其拥有的视觉属性并清理手套层。

本轮 `Weapon` 已加入两把枪的独立库存、切换和持握配置，弹药行为按两枪分别保存、同枪两种握姿共享状态的规则执行。`Player`、`Game`、`Health` 的原控制与碰撞/摄像机继续受保护，原保护基线没有重录。

在项目根目录的 PowerShell 执行验证：

```powershell
Set-Location -LiteralPath 'C:\Dev\zero-boundary'
$GodotPath = 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
& '.\tools\verify.ps1' -GodotPath $GodotPath -LogDirectory '.tools\local-reports\weapon-grip-tests'
& '.\tools\audit-resources.ps1' -LogDirectory '.tools\local-reports\weapon-grip-tests'
```

验证器执行19套测试及场景启动检查。实际运行结果与设备相关，以本次日志为准。构建使用匹配版本的编辑器和 Windows 导出模板，在隔离副本导出：

```powershell
$TemplateDirectory = 'C:\Tools\Godot\export_templates\4.7.2.stable'
& '.\tools\build-weapon-grips.ps1' -GodotPath $GodotPath -TemplateDirectory $TemplateDirectory -OutputDirectory 'builds\weapon-grips-final'
& '.\builds\weapon-grips-final\ZeroBoundary.exe'
```

实际测试、正式 main 场景 GPU 对照和 EXE/PCK 证据见 [本轮交付记录](../reports/weapon-grips/DELIVERY.md)。[上一轮动画接入报告](../reports/player-integration/DELIVERY.md) 保留为历史证据。本项目仍为单机开发原型，没有新增联网、存档或完整关卡。
