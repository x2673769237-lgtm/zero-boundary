# M03 协议掠夺基础系统交付

日期：2026-11-03。结论：M03完成；原M02战斗保留，动能回收已在真实战斗中运行。最终正式验证 **585项断言，0失败、0错误、0警告**；另GPU专项23项通过。独立审查复现的3项P2均已修复关闭，未发现尚未关闭的P0/P1/P2。

工程：`C:\Users\Administrator\Documents\ChatGPT\禁区掠夺者：零界`。实际引擎 `4.7.2.stable.official.ed1daf0bf`。主入口仍为 `res://scenes/main.tscn`。M02报告中工程名称有笔误，本轮按实际工作目录执行，未修改旧报告。

## 可运行交付与操作

- `builds/M03/windows/ZeroBoundary.exe`：Windows x64独立EXE、内嵌PCK，无需安装Godot。默认启动原主场景，不自动获得或装备协议。
- 双击同目录 `启动M03协议试验.cmd`：进入协议试验。F6获得、F7装备、左键射击、F8卸载；顶部显示充能。原WASD、鼠标瞄准、R换弹、空格冲刺和ESC暂停继续沿用。原HUD按钮重新开始。
- 完整分发包：`builds/ZeroBoundary-M03-Windows-x64.zip`。
- EXE大小：109471208字节；SHA256：`53561A567F2DA357F9FCA2645CD887639A35A11590428B368DDC91DEA4B28D09`。机器统计以 `validation-summary.json` 为准。

在EXE目录的PowerShell中也可运行：

```powershell
& '.\ZeroBoundary.exe' -- --protocol-lab
```

Release模板禁止引擎级命令行场景路径覆盖。早期直接传入 `res://scenes/protocol_lab.tscn` 的尝试失败，原日志保存在 `exported-lab-smoke.log`；最终改为应用自定义参数，修复后导出入口启动退出0。不能把早期失败当成通过。

## 实现及接口

静态定义Resource包含唯一ID、名称、描述、协议类型、触发条件、参数、重复装备配置与效果脚本。动能回收的3层上限和10点加成来自tres，未硬编码进Player或Weapon。静态WeaponConfig及ProtocolDefinition不保存临时状态。

Weapon唯一子组件ProtocolRuntime保存本局所有权、单槽装备、充能及装备代次。获得、装备、卸载、重置均有明确接口。重复获得或装备返回false，不刷新层数；单槽不堆叠，重复装备标志预留给未来多槽规则，本轮即使设true也不叠加。卸装保留获得记录并清层数；死亡、清场和退出树清空所有状态并终止本局运行态，重开新建组件。

每发AttackContext有进程内单调唯一ID、来源和可追溯父ID。发射事件、碰撞反馈、真实有效伤害事件分开。上下文先认领再调用外部接口，同一上下文只能结算一次。第四次命中把25+10合并为一次take_damage(35)，Health原入口及Actor接口原样保留，没有第二次伤害调用。实际扣血与请求伤害分开；敌人只剩25血时第四击请求35、实际最多扣25。

协议只接受直接来源、当前装备代次、存活敌人、有限正基础伤害和实际Health下降。墙体、落空、死亡目标、零/负/非有限伤害、拒绝伤害目标均不充能。二次来源可执行其基础伤害，但禁止再次授权协议。旧目标没有可认可的Health时保留原take_damage行为，不伪造有效伤害事件。

Health同步信号中另一上下文重入时，延迟到当前结算栈结束，避免重复归因；当次返回0表示待结算，以之后actual_damage/valid_damage读取结果。同上下文重复调用不会重复排队。消息队列临时保活上下文，目标与运行态只被弱引用；本局终止后待处理协议上下文丢弃。常规物理帧逐发命中保持同步。该规则有独立失败/修复回归证据。

新增第二种同类协议只需新定义Resource和实现configure/damage_bonus/next_charges的小型效果脚本。独立探针已用另一Resource派生效果验证25/30伤害，而无需复制Weapon/Projectile。效果作者仍须遵守接口；本轮不承诺运行任意签名或恶意脚本。

已有接口仅作以下兼容扩展：

- Weapon新增protocols组件和attack_started(context)信号；利用原state.cancelled清理，不新增取消监听。
- Projectile.configure保留原6/7参数，第8个context为可选；敌人原6参数和旧武器调用均通过回归。
- Health.damage、Player.take_damage、Enemy.take_damage、WeaponConfig、WeaponState及HUD均未改。
- 资源审计工具新增可选日志目录并覆盖resources目录；verify加入四个M03测试及两种入口启动检查，错误/警告仍导致失败。

## 文件范围与工程保护

既有源码仅修改 **scripts/combat/weapon.gd、scripts/combat/projectile.gd**；既有工具仅修改 **tools/verify.ps1、tools/audit-resources.ps1**。其他基线文件116/120字节一致，无删除。

新增生产文件：

- scripts/protocols/protocol_definition.gd
- scripts/protocols/protocol_runtime.gd
- scripts/protocols/kinetic_recovery.gd
- scripts/protocols/protocol_lab.gd
- scripts/combat/attack_context.gd
- resources/protocols/kinetic_recovery.tres
- scenes/protocol_lab.tscn

新增测试与工具：tests/test_m03_resource.gd、test_m03_protocol.gd、test_m03_lab.gd、test_m03_review.gd；tools/capture-m03.gd、tools/build-m03.ps1。Godot生成对应脚本uid。文档包含docs/M03-PROTOCOL-DESIGN.md、ART-DIRECTION-V1.md、M03-使用说明.md及M03实施计划。完整逐文件SHA256及补丁见changed-files.json、source-changes.patch。

未修改Camera2D及任何属性、Player移动/瞄准/绘制、Enemy/Health/Game、主场景及世界布局、三份旧场景、project.godot、分辨率/视口/拉伸/像素配置、旧资源路径、旧EXE或用户配置。14文件保护哈希、Camera23属性和显示7项继续由原M02保护测试核对；本轮120文件清单另行复核。20个旧构建文件哈希全部相同。

源码备份：`.tools/backups/m03-20261103-075756`；原始120文件SHA256与20个旧产物SHA256见source-before.json，最终对比见protection-final.json。没有自动提交、推送、重置或清理未跟踪文件。

## 真实验证结果

| 正式测试 | 通过/总数 |
| --- | --- |
| 原核心场景 | 49/49 |
| 原敌人 | 28/28 |
| 原HUD | 81/81 |
| 原纵深 | 24/24 |
| M02战斗 | 30/30 |
| M02音频生命周期 | 6/6 |
| M02 AI | 30/30 |
| M02 HUD | 65/65 |
| M02保护 | 45/45 |
| M03资源先失败契约 | 1/1 |
| M03协议专项 | 159/159 |
| M03真实视口输入 | 17/17 |
| M03独立审查探针 | 50/50 |
| **合计** | **585/585，0失败** |

原358项在开发前baseline及最终final均重新运行。新增227项全部进入正式verify；独立50项已在合计内，不把独立重复执行再累计。1000次多敌高频命中合计27500请求/实际伤害；四发真实Weapon弹丸25/25/25/35且Health.changed恰好4次。卸载未满/满层、重复装备/卸载、未装备命中、飞行弹代次、死亡、最后敌人清场、连续三次真实重开、弱引用释放与信号单监听均覆盖。

其他执行证据：

- 编辑器导入、原主场景1800帧、独立试验场180帧、应用参数入口180帧：退出0，final目录17份日志无Error/Warning。
- 资源审计：39源文件、34脚本、4场景、105引用，缺失0；日志resource-audit.json。
- Windows Release导出：退出0，无Error/Warning；export.log。
- 最终EXE原主场景1800帧与应用参数试验入口180帧：退出0，无Error/Warning；exported-main-smoke.log、exported-lab-fixed-smoke.log。
- 修复后GPU23/23：原Weapon/Projectile/Enemy/Health，测试夹具仅停止AI及把目标生命设500，实际四发后390、卸载后365，充能1/2/3/0/0，玩家真实死亡清理。equipped/charged/enhanced/unequipped/death.png逐图检查，原透视、纵深和HUD保持。
- 最终EXE实际窗口：F6/F7/F8获得装备卸载，左键弹药30→29，R出现装填倒计时和进度；release-equipped.jpg、release-unequipped.jpg、release-reload.jpg。窗口由工具实际操作，不把源码GPU验证冒充EXE全流程通关。

先失败证据：red/resource.log为1项1失败；red/review.log为22项4失败、对应3个P2。red/protocol.log实际上为较早1/0绿色，未计作失败证据。修复后独立50/0，详情REVIEW.md。所有旧断言保留，未关闭诊断过滤或为了通过删除检查。

## 已知问题、限制与M04

本机GPU与EXE窗口各再次产生1条 **WASAPI Unsupported number of channels: 12** 警告，M02已存在，来源为Godot音频输出设备初始化。M03未改project.godot、音频驱动或设备设置；因此判断为既有环境兼容性问题，非新增协议逻辑错误。原日志完整保留，未静音隐藏。headless/导出正式日志没有该警告。

原M02报告的P3遮挡边缘提前数像素淡化现象未调整，保持视觉基线。本轮没有其新增修复或严重性升级的证据。没有剩余已确认P0/P1/P2代码缺陷。

**仍需人工验收/未验证**：人耳声音与音量平衡、长时手感和完整人工通关、不同GPU/声卡/DPI设备矩阵、长时间内存分析器采样。节点/引用释放自动化不等于长时内存曲线已经采样。

M04从ART-DIRECTION-V1.md中的原位美术垂直切片开始：在960×540逻辑视口、1280×720默认窗口、32格地图、既有角色包络与Camera1倍基线上替换一小片地面、玩家、现有哨兵、枪械与一个箱体；补动能回收图标/小型强化反馈。保持脚底锚点、碰撞、排序和遮挡，复跑585项与图形验证后再扩展。正式战利品、背包、地图、敌种和技能树均未加入本轮。

## 复现命令

在工程根目录PowerShell执行：

```powershell
Set-Location -LiteralPath 'C:\Users\Administrator\Documents\ChatGPT\禁区掠夺者：零界'
& '.\tools\verify.ps1' -LogDirectory 'reports\m03\recheck'
& '.\tools\audit-resources.ps1' -LogDirectory 'reports\m03\recheck'
& '.\tools\build-m03.ps1'
& '.\.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe' --path . --script 'res://tools/capture-m03.gd'
& '.\builds\M03\windows\ZeroBoundary.exe' -- --protocol-lab
```

recheck保留本次final证据；构建脚本只输出M03目录。完整原始测试日志位于baseline/、final/及本目录审查/图形日志；validation-summary.json从实际final日志生成。reports/m03/generate-summary.py可重新核对数量、源码补丁与EXE哈希。
