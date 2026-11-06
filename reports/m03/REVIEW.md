# M03 独立审查

日期：2026-11-03。审查对象为本工作目录当前 M03 生产脚本，对照 `.tools/backups/m03-20261103-075756`。审查者未修改生产代码，只新增独立探针 `tests/test_m03_review.gd` 和本报告。

结论：首轮实际复现 3 项 P2，已由实现者修复并复验关闭；本审查范围内未发现尚未关闭的 P0/P1/P2。独立最终探针 **50 项检查、0 失败**，Godot 退出码 0，日志无 Script Error / Error / Warning。另实际运行应用参数入口 180 帧，退出码 0，仅进入一次协议试验场，无循环切场景。

## 缺陷与关闭证据

| 优先级 | 首轮真实复现 | 根因及最小修复 | 复验 |
| --- | --- | --- | --- |
| P2 | 旧 `take_damage` 目标的 `health` 属性为无关 RefCounted 对象时，`float(null)` 抛脚本错误，原伤害入口未执行 | `_health_of` 把任意 Object 当作 Health。现仅认可现有 Health 脚本及派生类，未知旧目标继续原伤害，但不授权协议或生成不可证实的有效伤害 | 兼容目标恰好接收一次 25；`actual_damage=0`，无错误 |
| P2 | Health.changed 同步重入另一直接攻击：总扣血 50，外层却记录 50、内层记录 25，且只加 1 层 | 外层生命差包含内层伤害，运行态全局 `_settling` 同时丢失内层合法充能。现按目标/运行态短期结算锁延迟另一上下文，避免嵌套生命差；同上下文仍先认领，不能重复排队 | 外层同步 25、内层延迟返回 0，随后各记 25、各调用原 Health 一次、共 2 层；延迟第四击仍单次 35 并清零 |
| P2 | 配置 `extends Node` 的效果脚本可通过获得验证，装备时强赋 RefCounted 报错，且已创建 Node 成为孤儿 | 定义验证原生基类必须继承 RefCounted，并在装备前重验；实例化前拒绝 Node | Node 效果未实例化，无孤儿；另一 Resource 派生效果可合法装备，实际产生 25/30 而无需改 Weapon/Projectile |

首轮证据：`reports/m03/red/review.log`，**22 项检查、4 失败**。其中伤害归因问题同时触发归因和充能两条断言，故失败断言数为 4、独立缺陷数为 3。修复后的新增延迟契约已记录到 `docs/M03-PROTOCOL-DESIGN.md`，未通过删除失败断言掩盖缺陷。

## 独立运行覆盖

- 0→1→2→3→0，前三击 25、第四击请求及实际 35；单次原 Health 入口，重复上下文不重复伤害。
- 真实伤害被目标拒绝不充能；二次来源仍执行基础伤害但不充能；卸装重装使已发射上下文代次失效。
- 相同上下文在 Health.changed 内重入不重复结算；不同上下文等待外层结算后各自归因与充能；排队期间再次 resolve 不增加伤害调用。
- 临时上下文只有局部引用时，消息队列保活至延迟执行；完成后 WeakRef 失效。目标只被弱引用，提前释放不保活、不额外充能。
- 实际协议试验场的玩家死亡、最后敌人清场均清空所有权/装备/层数；连续三次真实 `reload_current_scene` 后，旧运行态在保留攻击上下文的情况下仍释放。
- 三次重开中，取消信号、调试状态信号和攻击信号各保持一个监听；第三次替换场景退出后运行态及角色均释放。
- 应用参数 `-- --protocol-lab` 从默认主场景延迟进入试验场一次。试验场路径与默认主场景不同，路径守卫阻止二次切换。

独立最终日志：`reports/m03/review-green.log`。入口日志：`reports/m03/review-lab-routing.log`。中间修复验证 `review-after-fix-first.log` 为 36/0，最终数量以 50/0 为准，不重复累加。

## 改动与保护核对

已重新计算 `reports/m03/source-before.json` 的全部 120 个既有文件 SHA256。仅 4 个既有文件发生变化：`scripts/combat/weapon.gd`、`scripts/combat/projectile.gd`、`tools/audit-resources.ps1`、`tools/verify.ps1`。其余 116 个基线文件一致，无缺失。

另逐项对照备份，Player、Enemy、Health、Game、main/player/enemy 场景及 project.godot 共 8 个保护文件全部字节一致；Camera2D 继续由原 player.gd 创建，未修改其配置。Weapon 差异集中于创建协议运行态、创建并传递攻击上下文、发射事件、取消重置，以及 Release 可用的独立试验入口参数路由。Projectile 保持原扫掠与碰撞流程，只新增可选第 8 参数和独立上下文结算，原 6/7 参数调用保留。

## 可复验命令

在 PowerShell 的工程根目录运行：

```powershell
Set-Location -LiteralPath 'C:\Users\Administrator\Documents\ChatGPT\禁区掠夺者：零界'
& '.\.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script 'res://tests/test_m03_review.gd'
& '.\.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe' --headless --path . --fixed-fps 60 --quit-after 180 -- --protocol-lab
```

## 验证边界

本报告的 50 项是独立 headless 探针数量；旧测试、159 项协议专项、17 项实验场输入、GPU 截图和 Windows 导出由各自执行者记录，不计入本报告运行数量。独立审查未声称亲自执行 GPU、人耳音质、长时间操作手感或其他声卡设备验收。最终交付需要以修复后的源码重新导出，并对导出产物复验；早期直接传入场景路径的 Release 启动失败日志不能作为当前应用参数入口的通过证据。

扩展效果仍须遵守 `configure(Dictionary)->bool`、`damage_bonus(int)->float`、`next_charges(int)->int` 的作者契约；本轮验证合法的独立效果和错误原生基类，并未宣称能执行任意签名或恶意脚本。延迟重入当次返回 0 表示尚未结算，调用者应读取后续 `actual_damage` 或 `valid_damage`；普通物理帧逐发命中维持同步结算。
