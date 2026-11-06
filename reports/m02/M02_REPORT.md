# M02 战斗系统完善交付报告

日期：2026-11-03。结论：沿用现有工程完成局部战斗修复与反馈补充；摄像机、视角、显示、角色和移动基线未修改。358项主回归检查通过，独立审查无待修复P0/P1/P2。

工程：`C:\Users\Administrator\Documents\ChatGPT\禁区掠夺者：道徒`。实际引擎 `4.7.2.stable.official.ed1daf0bf`，主入口仍为 `res://scenes/main.tscn`。

## A. 实际检查结果

初始Git状态为master无提交，项目源码均为未提交文件。没有重置、清理、自动提交或重建工程；使用 `reports/m02/backup-path.txt` 记录的时间戳备份（`.tools/backups/m02-20261103-020715`）保护源码，并保存初始哈希。旧Windows EXE未覆盖，M02另行输出。

| 系统 | 已实现 | 当前是否正常 | 实际处理 |
|---|---|---|---|
| 玩家移动 | 是，scripts/actors/player.gd | 回归通过 | 控制器与移动源码未改 |
| 鼠标瞄准 | 是，player.gd + combat/weapon.gd | 通过 | 保留地面瞄准、枪械高度和准星偏移 |
| 射击 | 是，combat/weapon_state.gd、weapon.gd | 修复后通过 | 修复卡顿后负冷却的同帧重入边界 |
| 弹药及换弹 | 是，weapon_state.gd | 通过 | 弹药守恒；捕获本次换弹总时长 |
| 命中检测 | 是，combat/projectile.gd | 修复后通过 | 保留扫掠，补齐寿命末段检测 |
| 伤害计算 | 是，core/health.gd | 通过 | 共享Health原封不动，无新增DamageService |
| 玩家受伤 | 是，player.take_damage | 通过 | 原受击变色和生命处理沿用 |
| 敌人追击 | 是，actors/enemy.gd | 通过 | 原巡逻/发现/追击/搜索/返回保持，未改状态机 |
| 敌人攻击 | 是，enemy._fire及视线射线 | 通过 | 动态遮挡/恢复、多敌交火通过，未改机制 |
| 玩家与敌人死亡 | 是，Health/Actor/Game | 通过 | 一次性事件、停控停攻、释放与重开通过 |
| HUD更新 | 是，ui/hud.gd | 修复后通过 | 仅修正换弹进度的数据分母，布局未改 |

已复现并修复3项原有边界缺陷，均为P2；未发现阻断运行的P0/P1：

1. **卡顿后负冷却允许同帧多次开火。** 原WeaponState在0.5s时间步后可连续成功try_fire，间隔接近临界值也可突破门限。修复整间隔冷却债务和重入下限，保留正常帧余量。30/60/144Hz两秒均16发；默认玩家每物理帧一次调用的路径继续沿用，不把这一边界描述为默认射速一直失常。
2. **寿命最后一个物理步漏检。** 原弹丸先扣寿命并退出，剩余12ms内的目标可能不受伤。现按min(delta,剩余寿命)扫掠，检查命中后才过期；剩余12ms以内目标受伤一次，范围外目标不被超程命中。
3. **HUD换弹条固定除以1.4。** 实际Resource换弹2.8s/0.7s时进度错误。WeaponState新增reload_total捕获本次总时长，HUD读取该状态，进行中修改Resource不会让进度漂移；旧测试接口缺字段时兼容回退。

新增音频接口在独立审查中另发现并修复1项P2生命周期缺陷：循环fire_sound可能在死亡/清场后一直播放。WeaponState现在一次性通知cancelled，Weapon同步停音并清反馈；单次枪声最长2s。该问题来自本次新增接口，未冒充为旧版本原有缺陷。

原有枪口闪光、合成枪声与短暂受击颜色均保留。新增反馈只包括默认2像素的武器局部后坐、0.12秒像素撞击火花、可选声音；没有复杂粒子、摄像机震动、协议、背包、经济、撤离、导演、新敌种、Boss、多人或Steam功能。

## B. 文件改动

以下路径相对于上述工程根目录：

| 文件 | 修改原因与影响范围 |
|---|---|
| scripts/combat/weapon_state.gd | 冷却边界修复；本次换弹reload_total；幂等cancelled通知。原弹药数值与状态机结构保留 |
| scripts/combat/projectile.gd | 寿命末段扫掠、一次性命中反馈；可选第7个Resource参数，原6参数调用（含敌人）继续兼容 |
| scripts/combat/weapon_config.gd | 沿用Resource，新增寿命、音频/音量、后坐参数；原伤害/射速/容量/换弹/速度默认值未改 |
| scripts/combat/weapon.gd | 传递配置、局部绘制后坐、音频资源与有限时长；结算停止声音/闪光/后坐，节点变换与瞄准计算不变 |
| scripts/combat/impact_effect.gd（新增） | 独立轻量视觉/可选音频，不执行伤害；最多24个反馈对象，视觉0.12s，音频最长2s，随场景释放 |
| scripts/ui/hud.gd | 仅_refresh换弹数据读取；函数之外与备份逐字符一致，未重设计HUD |
| tests/test_m02_combat.gd（新增） | 冷却、真实按住射击、空弹、寿命末段、音频接入、节点数量与释放 |
| tests/test_m02_audio.gd（新增） | 循环声音、死亡/清场、重复取消与反馈清理 |
| tests/test_m02_ai.gd（新增） | 动态视线、真实受伤、多敌与连续三次重开，不修改生产AI |
| tests/test_m02_hud.gd（新增） | 真实配置/状态、非默认换弹、进行中改配置、死亡与重开 |
| tests/test_m02_protection.gd（新增） | 14份保护文件哈希、23项Camera2D属性、7项显示设置 |
| tools/verify.ps1 | 加入M02测试，可指定独立日志目录，任何Error/Warning仍会失败 |
| tools/build-windows.ps1 | 可指定独立产物与日志目录，避免覆盖正在运行的旧版 |
| tools/capture-m02.gd（新增） | 用真实GPU帧捕获枪口与命中反馈，不修改Camera/视口设置，不随游戏打包 |
| README.md、docs/superpowers/*m02*、reports/m02/* | 运行说明、计划/范围、初审、基线、原始失败与最终日志、独立审查及交付报告 |

所有既有测试文件均保留，未通过删测试或过滤错误获得通过。Godot生成的新`.gd.uid`为脚本标识，不替换任何原资源路径。

参数说明：默认fire_rate=8对应0.125s间隔，damage=25，magazine_size=30，starting_reserve=120，reload_duration=1.4，projectile_speed=900，projectile_lifetime=1.8。fire_sound为空继续原合成声；hit_sound/wall_hit_sound为空则不新增命中声音。recoil_pixels=0可关闭局部后坐；没有绑定Camera。

## C. 测试结果

主命令在工程根目录PowerShell执行：

```powershell
& '.\tools\verify.ps1' -LogDirectory 'reports\m02\final'
& '.\tools\audit-resources.ps1'
& '.\tools\build-windows.ps1' -OutputDirectory 'builds\M02\windows' -LogDirectory 'reports\m02'
```

| 实际执行项 | 结果 |
|---|---|
| 原核心/场景 | 49/49 |
| 原敌人专项 | 28/28 |
| 原HUD | 81/81 |
| 原2.5D纵深 | 24/24 |
| M02战斗 | 30/30 |
| M02声音生命周期 | 6/6 |
| M02 AI | 30/30 |
| M02 HUD | 65/65 |
| M02保护基线 | 45/45 |
| **合计** | **358项断言，0失败** |
| 编辑器扫描/导入 | 退出0，最终日志无Error/Warning |
| 主场景启动 | 固定60Hz、1800帧（30秒模拟），退出0，无Error/Warning |
| 资源引用 | 28份源文件、77条引用、缺失0 |
| Windows Release导出 | 退出0、导出日志无Error/Warning |
| 最终EXE无界面启动 | 固定60Hz、1800帧，退出0，无Error/Warning |
| 独立审查定向复验 | 28项通过，无未解决P0/P1/P2；见REVIEW.md，不重复计入358 |

新故障均保留先失败后通过的证据：combat-red.log、combat-features-red.log、hud-baseline.log、audio-red.log及对应绿色结果。AI首轮有一项测试场景传送后未等待物理同步导致的设置失败，已修正测试等待并保留诊断；连续复跑均30/30，没有将其误报成生产AI Bug。

图形验证实际执行：

- GPU使用NVIDIA RTX3080 / OpenGL Compatibility，在工程原显示设置下生成idle.png、muzzle.png、hit.png，逐图检查。
- 一发后弹药30→29，真实敌人生命100→75，显示受击颜色与短时火花。GPU日志明确impact=true、enemy_hp=75、ammo=29。
- 最终M02 EXE窗口实际打开，鼠标左键射击产生弹丸并显示29发，R键触发换弹且HUD显示倒计时/进度；保留release-shot.jpg。暂停面板也已实际显示。
- 持续开火两秒、空弹停止、死亡停控、清场、重复信号和多次重开由真实SceneTree/physics自动化覆盖；不把固定帧图形测试等同完整人工通关。

边界：声音听感、音量平衡、长时间人工手感、不同硬件/DPI矩阵及内存分析器长时采样未验收。本机原有WASAPI“Unsupported number of channels: 12”警告仍在GPU/最终窗口日志中；未修改声卡设置或静音隐瞒。声音接口与停止/回收行为通过自动化，不能据此声称人耳听感已通过。

## D. 摄像机保护确认

**没有修改Camera2D、project.godot、视口、拉伸、像素渲染、Player控制器/移动/绘制、世界布局、主场景及原资源路径。**

- 14份受保护文件与本轮初始SHA256相同，包括完整Player、project.godot、3场景、Game、Enemy、Health、world与visual、准星。
- 实际Camera2D的position=(0,0)、zoom=(1,1)、offset=(0,0)、limits=(0,0,1536,960)、平滑/drag等23项属性逐项一致。
- 逻辑视口960×540、默认窗口1280×720、canvas_items拉伸、最近邻与像素对齐等7项设置逐项一致。
- 后坐仅使用Weapon._draw局部变换；Camera节点、Player节点和Weapon节点本身的Transform不受该反馈影响。
- camera-baseline.json由受保护文件全部哈希一致的前提下显式记录；日常测试只比较，不自动覆盖基线。

证据：protected-baseline.json、source-before.json、camera-baseline.json、final/tests-m02-protection.log。既有可运行版 `builds/windows/ZeroBoundary.exe` 保留，用户已有存档/配置未删除或改格式；本工程目前没有跨局存档系统。

## E. M02验收情况

| 验收项 | 状态 | 依据 |
|---|---|---|
| 连续射击/配置射速与弹药 | 通过 | 30/60/144Hz；真实玩家按住120物理帧消耗16发 |
| 空弹不能继续有效射击 | 通过 | 连续50次状态尝试及真实玩家余2发持续射击 |
| 换弹与开火互斥、备弹守恒 | 通过 | 原回归与M02 HUD/战斗状态测试 |
| 方向/生成点/撞墙 | 通过 | 原地面瞄准与中心扫掠不变；薄墙与箱体回归通过 |
| 一次命中一次伤害 | 通过 | 真实目标伤害25，命中反馈事件只一次 |
| 寿命/范围及节点释放 | 通过 | 末段/超程测试，弹丸与反馈回收，瞬间100次反馈有界 |
| 敌人发现/追击/视线攻击 | 通过 | 原AI与新增动态遮挡/恢复；没有替换状态机 |
| 玩家死亡停控停攻 | 通过 | 主场景死亡后物理帧不再移动或发弹 |
| 敌人死亡、多人同时交火 | 通过 | 6敌交火/部分死亡隔离、一次性信号、残骸释放 |
| 多次重开无错误状态 | 通过 | 连续3次实际reload，单玩家/六敌、引用释放、信号数量正常 |
| HUD生命/弹药/备弹/换弹 | 通过 | 默认及非默认配置，进行中改资源与rebind保护 |
| 摄像机/视角/显示保护 | 通过 | 14文件SHA256及实际Camera/显示属性 |
| 图形反馈 | 已实测 | GPU实际帧与最终EXE射击/R换弹；未重设计HUD或角色 |
| 音频接口与停音/回收 | 通过 | 实际AudioStreamPlayer使用配置，循环资源上限与结算停止 |
| 音效听感/长时手感/跨设备 | **未测试或未完成人工验收** | 需要人工与其他设备，当前声道警告保留 |

没有剩余已确认的P0/P1/P2代码缺陷。此前遮挡边缘提前数像素淡化的P3保持原样，本轮未获授权调整视觉基线，也未将其扩成M02任务。

## F. 下一阶段：M03协议掠夺基础

已有可复用基础：Resource武器参数、独立WeaponState、统一Health伤害入口、Projectile一次性命中事件、现有死亡事件与稳定重开边界。具备开始一个最小协议原型的条件，**不等于完整M03已经实现**。

建议顺序：

1. 先定义一个Protocol Resource的静态数据及单局运行态，明确获得/装备/触发/卸载的状态边界。
2. 先接入单个可验证协议，例如明确受限的命中触发；通过一次攻击只触发一次、死亡和重开清理的测试再扩展。
3. 在新增连锁/范围效果前定义伤害来源、攻击标识及可重复触发规则，避免Projectile事件和Health事件双算。
4. 当协议会修改弹匣/射速等Resource时，定义本次动作快照和运行时参数范围。reload_total已经处理本次换弹时长快照，但不是所有未来属性的通用协议系统。
5. 战利品、存档、基地、警戒导演和撤离另定里程碑；当前不自动创建这些系统。

## 交付产物

- `builds/M02/windows/ZeroBoundary.exe`：109,401,024字节，内嵌PCK，无需安装Godot。
- SHA256：`5BD25D740FA5E112C1F9C6A7543B2D3A964ACF77D293E1EC99287E08DC8C213F`。
- 完整分发包：`builds/ZeroBoundary-M02-Windows-x64.zip`。
- `reports/m02/validation-summary.json`：从实际最终日志提取的358项统计。
- `reports/m02/REVIEW.md` 与 `review-package.patch`：独立审查及完整最小差异。

工程应用名称和project.godot中的0.2.0版本字段保持受保护基线，M02通过独立产物目录与报告标识，不为改版本号而改动该配置文件。未推送、未发布、未自动提交。
