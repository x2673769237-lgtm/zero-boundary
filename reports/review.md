# P0 独立代码审查

日期：2026-11-03。审查对象为从空仓库新建的 Godot 4.7.2 GDScript 项目；无 HEAD，采用完整源码阅读及独立定向运行复现。

结论：发现 1 项 P1、2 项 P2，均已由实现者修复，并以审查者原始复现独立确认。当前审查范围内没有仍待修复的 P0/P1/P2；该结论不等同于商业成品、所有硬件兼容或穷尽所有输入序列。

## 范围与方法

已阅读设计与实施计划、project.godot、scripts 下全部 GDScript、scenes 下全部场景、tests 下全部测试、tools/verify.ps1、export_presets.cfg。重点检查死亡与清场当帧、弹丸扫掠及消费、暂停输入链路、真实场景重载、敌人寻路/视线/返回、HUD 状态、资源预加载及导出过滤。

未修改生产源码与现有测试。独立复现脚本只创建在 .tools/review/；所有运行使用项目自带 Godot_v4.7.2-stable_win64_console.exe。已有完整测试不重复冒充独立全套复测。

## 已发现并复验关闭的问题

### P1：清场后同一物理帧的敌弹仍可扣血并覆盖胜利结算

根因：原 scripts/game.gd 的 _stop_combat() 仅对弹丸 queue_free()。释放发生在帧末，同帧后续排队弹丸仍会执行 _physics_process；一颗玩家弹击杀最后哨兵后，后续敌弹可把 status 从 cleared 改为 dead。

复现：.tools/review/end_frame.gd 先把玩家生命降至 9，保留最后哨兵，以同一物理帧先处理玩家致命弹、再处理敌方 9 伤害弹。修复前真实物理帧输出：status=dead、hp=0，事件顺序为 last eliminated: cleared、player died: dead。

修复位置：scripts/game.gd:70-74、88-92。终局状态只接受 active 转换；在 queue_free() 前同步消费弹丸并关闭物理处理。

独立复验：原脚本输出 status=cleared、hp=9，仅有 last eliminated: cleared；退出码 0。后续敌弹未继续扣血。

### P2：默认第六名哨兵永久对角往返，巡逻无法推进

根因：原 scripts/actors/enemy.gd 的 _follow_path() 每 0.35 秒重建相同目标的路线并重置 _path_index=0。巡逻速度每周期前进约 17.7 像素，尚未跨过对角格边界即被拉回当前格心。

复现一：.tools/review/diagonal_patrol.gd 使用路线 [(592,240),(560,272),(528,304)]。修复前 6 秒内有 172 帧反向，patrol_index 始终为 1。

复现二：.tools/review/all_patrol.gd 使用地图默认六个出生点，玩家放到视距外，连续运行 120 秒真正引擎物理帧。修复前第六名哨兵在第 10 至 110 秒均保持 patrol_index=1，在约 (546~553,823~830) 往返；其他五名正常推进。

修复位置：scripts/actors/enemy.gd:152-166。静止目标保留路径进度，目标变化后再重规划。

独立复验：未修改的两份原脚本均退出码 0；纯对角 reverse_frames=0，并完成该巡逻段；默认第六名在第 110 秒 patrol_index=45，持续巡逻。

### P2：回到出生点附近后永久停留在 return 状态

根因：AStar 路线终点为格心，角色停止还有 10 像素 waypoint 容差，而 return 原先仅接受距真实 _home 小于 22 像素。格心偏移叠加容差后可相距约 30 像素，路径已走完却无法进入 patrol。

复现：.tools/review/return_home.gd 使用第一名默认出生点 _home=(608,224)，让其从南侧 (608,384) 返回。修复前停在 (623.994,249.536)、距 home 30.13，_path_index=6/6，从第 3 至第 11 秒始终 return。

修复位置：scripts/actors/enemy.gd:124-132。除精确距离外，也接受非空路径全部走完；空路径不会误判已经到达。

独立复验：原脚本第 3 秒已进入 patrol，之后继续多个巡逻段；退出码 0。

## 其他定向检查

.tools/review/pause_input.gd 通过 root.push_input() 走真实主场景 UI 与 _unhandled_input 链路：第一次 Esc 暂停且继续按钮获取焦点；第二次 Esc 恢复且焦点释放；再次暂停后 Enter 可通过继续按钮恢复。调用 game.restart() 后确认 current_scene 已更换、paused=false、生命恢复 100；退出码 0。

静态检查确认 Health 拒绝非有限/非正伤害，死亡只发送一次；WeaponState.cancel() 同步禁止射击和换弹；Projectile 扫掠整段位移、最近交点命中即消费且 hit_from_inside=true；敌人开火瞬间重新验证视线，死亡后关闭物理处理。运行资源引用均指向 scripts/scenes 与根目录 icon，export_presets.cfg 的排除目录没有切断这些运行依赖。

HUD 的状态文字、按钮信号和暂停处理模式与 Game 接口一致；本次审查未发现新的 HUD 数据或布局缺陷。中文文字使用系统字体回退，未包含字体文件。

## 交付边界与现存环境事项

- 本报告完成的是源码审查及上述定向 headless 复验；主执行者的全套测试、图形界面验收、Windows EXE 导出与导出后实机启动应分别列出证据，不能由本报告代替。
- 主执行者报告当前图形运行存在 WASAPI 12 声道设备 warning。定向 headless 复验没有出现该 warning；本次未更改系统声道、默认设备或音频驱动，也未通过静音隐藏问题。该机器的最终可听声音验证应单独标明实际结果。
- 仅在当前机器核验了中文系统字体回退，不据此保证每台 Windows 的字体环境一致。Windows 发行产物的资源完整性应以实际导出和启动结果为准。

## 独立复验命令

在项目根目录的 PowerShell 运行：

```powershell
& '.tools/godot/editor/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script 'res://.tools/review/end_frame.gd'
& '.tools/godot/editor/Godot_v4.7.2-stable_win64_console.exe' --headless --fixed-fps 60 --path . --script 'res://.tools/review/all_patrol.gd'
& '.tools/godot/editor/Godot_v4.7.2-stable_win64_console.exe' --headless --fixed-fps 60 --path . --script 'res://.tools/review/diagonal_patrol.gd'
& '.tools/godot/editor/Godot_v4.7.2-stable_win64_console.exe' --headless --fixed-fps 60 --path . --script 'res://.tools/review/return_home.gd'
& '.tools/godot/editor/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script 'res://.tools/review/pause_input.gd'
```
