# 主角动画已经接入正式游戏

更新日期：2026-11-07。现在从 `scenes/main.tscn` 启动游戏会直接使用新像素主角，不再需要进入独立动画预览。协议试验场复用同一个玩家场景，同样获得新动画。

## 运行最新版本

本地独立构建位于 `builds/player-integration-final/ZeroBoundary.exe`，双击运行，无需Godot。原M02/M03构建及独立动画预览均保留。

GitHub改动位于 [PR #1](https://github.com/x2673769237-lgtm/zero-boundary/pull/1) 的 `codex/player-animations` 分支；合并前默认main分支仍是旧版本。朋友首次获取本轮源码，在Windows PowerShell执行：

```powershell
New-Item -ItemType Directory -Path 'C:\Dev' -Force | Out-Null
git clone --branch 'codex/player-animations' 'https://github.com/x2673769237-lgtm/zero-boundary.git' 'C:\Dev\zero-boundary'
Set-Location -LiteralPath 'C:\Dev\zero-boundary'
```

已有clone时先保存自己的改动，再fetch并切换此分支。用Godot导入 `C:\Dev\zero-boundary\project.godot`，按F5运行主游戏。操作仍为WASD移动、鼠标瞄准/左键射击、R换弹、Space冲刺、Esc暂停，结算后可重新部署。

## 已绑定的实际状态

- 四方向行走按实际移动速度选择，向上使用背面。顶住墙不动时回到待机，停下保留朝向。
- 只有成功发射触发射击反馈，空弹或冷却拒绝不触发；换弹/冲刺结束同帧的第一发也能显示。
- 换弹按真实 `reload_total/reload_remaining` 映射，两秒或四秒等配置不被动画固定时长提前结束。
- 只有真实掉血触发受击，治疗、零伤害和非法伤害不触发。冲刺跟随真实冲刺状态。
- 死亡后隐藏枪械，父玩家停止物理处理时倒地仍播放到最后帧；暂停冻结，重开创建全新状态。
- 枪械保留原位置、独立旋转和弹道。向上瞄准时在身体后，向下时在身体前。原脚底影、摄像机、碰撞、输入、伤害和弹药规则不变。
- 箱体沿用原透明/排序逻辑，箱后轮廓改为当前动画帧的像素边缘；箱前和死亡时不显示穿透轮廓。

待机、受击和冲刺使用关键姿势；倒地使用共享侧倒过程。素材规格与帧图见 [动画包说明](PLAYER-ANIMATIONS.md)。

## 实现与验证

`player.tscn` 新增 `VisualController` 子节点。它只观察原玩家/生命/武器状态，用 `self_modulate` 隐藏旧根绘制，保留子级贴图、枪和阴影。图集或清单加载失败时保留旧程序美术，让原游戏继续运行。移除此组件会恢复其拥有的视觉属性。

旧玩家、武器、生命、游戏流程和碰撞/摄像机源码未改。旧保护基线没有重录；玩家场景的唯一视觉子节点变化通过可逆剥离后与旧SHA256比较，其他13份受保护文件继续逐字节检查。

在项目根目录PowerShell执行全量验证：

```powershell
Set-Location -LiteralPath 'C:\Dev\zero-boundary'
$GodotPath = 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
& '.\tools\verify.ps1' -GodotPath $GodotPath -LogDirectory '.tools\local-reports\game-animation-tests'
& '.\tools\audit-resources.ps1' -LogDirectory '.tools\local-reports\game-animation-tests'
```

构建正式游戏使用同版本编辑器和Windows导出模板，在隔离副本导出，不改变主入口或覆盖旧EXE：

```powershell
& '.\tools\build-game-animations.ps1' -GodotPath $GodotPath -TemplateDirectory 'C:\Tools\Godot\export_templates\4.7.2.stable' -OutputDirectory 'builds\my-game-animations'
```

实际测试计数、真实main场景GPU截图及最终EXE哈希见 [本轮交付记录](../reports/player-integration/DELIVERY.md)。这是单机开发原型，本轮没有增加联网、存档或完整关卡。
