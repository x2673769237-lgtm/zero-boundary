# M02 初始功能盘点

2026-11-03，检查现有工程。引擎实际4.7.2.stable.official.ed1daf0bf，主入口res://scenes/main.tscn。旧回归182项通过；新增边界专项继续检查。

| 系统 | 已实现 | 初始是否正常 | 是否需要修复 |
|---|---|---|---|
| 玩家移动 | 是，scripts/actors/player.gd | 原回归通过 | 暂未发现故障，不修改 |
| 鼠标瞄准 | 是，player.gd + combat/weapon.gd | 原回归通过 | 暂未发现方向故障 |
| 射击 | 是，combat/weapon.gd、weapon_state.gd | 默认60Hz通过 | 检查卡顿/同帧重入边界 |
| 弹药及换弹 | 是，weapon_state.gd | 默认30/120与1.4s通过 | HUD配置变更显示错误已复现 |
| 命中检测 | 是，combat/projectile.gd | 原扫掠/挡墙通过 | 检查寿命末段与节点释放 |
| 伤害计算 | 是，core/health.gd | 原测试通过 | 暂未发现重复伤害 |
| 玩家受伤 | 是，player.take_damage -> Health | 原测试通过 | 不重建DamageService |
| 敌人追击 | 是，actors/enemy.gd | 原巡逻/搜索/返回通过 | 新增真实战斗稳定性测试 |
| 敌人攻击 | 是，enemy._fire + has_line_of_sight | 原视线/挡墙通过 | 新增动态遮挡专项 |
| 玩家与敌人死亡 | 是，Health + Game + Actor | 原一次性死亡/结算通过 | 新增多敌死亡和多次重开专项 |
| HUD更新 | 是，ui/hud.gd | 默认值正常 | 换弹条分母固定1.4，非默认换弹配置显示失真 |

已存在反馈：枪口闪光、枪声、玩家与敌人短暂受击颜色；不重复制作。缺少的短时撞击/武器局部后坐反馈按本轮授权补充。没有现有存档系统或DamageService；不能把尚未实现的跨局功能误报为Bug。
