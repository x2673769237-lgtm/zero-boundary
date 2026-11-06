# M03 协议设计

日期：2026-11-03。基于现有 M02 源码；主入口 res://scenes/main.tscn，Godot 4.7.2 GDScript。

## 范围与方案
采用静态 ProtocolDefinition Resource + Weapon 子节点 ProtocolRuntime + 每发独立 AttackContext。相比修改 Player/Health 或建立全局伤害服务，此方案只扩展 Weapon/Projectile，不增加全局单例，不改变任何控制与显示基线。用户已要求直接自主完成，内部方案由实现者确定。

静态定义包含 ID、名称、描述、类型、触发条件、配置参数、重复装备标志和小型效果脚本。动能回收配置 charge_limit=3、bonus_damage=10；默认武器伤害仍25。效果脚本负责充能变化，运行态负责所有权、单槽、校验和生命周期。

## 接口与结算
- ProtocolRuntime.acquire(definition)->bool；equip(id)->bool；unequip()->bool；reset()->void；create_attack(origin=0)->RefCounted。
- owned 为本局定义字典，equipped 为定义，charges 为临时层数；重复获得/重复装备返回false，不刷新充能。allow_duplicate_equip 为未来多槽配置保留；本轮单槽永不堆叠。
- AttackContext.attack_id 为进程内单调唯一序号；origin=0直接攻击，origin=1协议二次效果；parent_attack_id 可追溯来源。每个上下文只允许一次 resolve_damage(target,base_damage)。无界历史命中集合不需要存在。
- Weapon.attack_started 表示成功发射；Projectile.impacted 仍只表示碰撞（含墙/无效目标）；AttackContext.valid_damage 仅在真实 Health 数值下降后发出，三者不互相冒充。
- Projectile.configure 原6/7参数兼容，第8参数可选 AttackContext。旧弹丸也创建独立上下文，但没有协议来源。旧 take_damage(amount) 与 Health.damage(amount) 原样保留。
- 结算先认领上下文；检查有限正基础伤害和存活敌人；读取结算前 Health；计算本次加成；只调用一次原 target.take_damage(base+bonus)；确认真实生命下降后提交协议充能及有效伤害事件。不可读取Health的旧目标继续原伤害，但不授权协议效果。
- 0→1→2→3；第四次有效命中合并为35点并清零，本次不再加层。最后一击可以过量伤害，实际生命下降值与请求伤害分开记录。
- 协议二次来源一律不授权协议；直接攻击的加成作为同一次伤害结算，无递归调用伤害入口。
- 上下文仅弱引用运行态；发射捕获装备代次，卸载/换装/重置使旧代次失效。未装备时发射的子弹不追溯加成，重装不让旧弹继承新充能。

## 生命周期与接入
Weapon 创建唯一运行态并利用已有 state.cancelled 在死亡/清场时 reset，reset 清所有权/装备/充能/效果引用并终止本局。退出树再清理。信号只在_ready连接一次。卸载只清装备和充能、保留已获得定义。
新增独立 scenes/protocol_lab.tscn，脚本沿用现有 Game；F6获得、F7装备、F8卸载，现有真实场景/敌人/武器继续运行。只新增顶部简洁调试提示，不修改现有HUD。主场景不自动装备；独立产物通过附带启动脚本传入-- --protocol-lab应用参数。

## 验证与保护
先保存基线与失败测试，然后实现；所有旧358项重新执行，正式verify加入M03专项。测试涵盖资源、状态、第四击、单次Health变更、无效目标、重复攻击、二次来源、飞行弹卸装、重入、死亡/清场/三次真实重载与弱引用释放、实弹扫掠与原版兼容。Camera/视口/移动用原保护测试及全文件SHA256核对。
报告单独 reports/m03；Windows导出 builds/M03/windows；不覆盖M02。GPU截图、WASAPI警告、人工未验收项均独立记录。

## 审查后的边界约定

1. 可观测生命组件必须是现有 Health 脚本或其派生类；旧目标的同名 health 属性若为其他类型，仍正常调用原 take_damage，一律不生成协议有效伤害。
2. 同一目标或同一协议运行态尚在结算时，另一个攻击上下文的同步重入延迟到当前调用栈结束。resolve_damage 当次返回0表示待结算；resolved已认领防止重复排队；完成后读取actual_damage或valid_damage获得最终值。目标只被弱引用，上下文由消息队列临时持有；本局终止后排队协议攻击丢弃。常规逐发物理碰撞仍同步结算。
3. effect_script必须可实例化且原生基类继承RefCounted，获得前验证，装备前再次验证，避免Node效果孤儿；效果必须提供configure、damage_bonus、next_charges。
4. 本机Release模板禁用引擎场景路径覆盖。独立EXE以 `ZeroBoundary.exe -- --protocol-lab` 启动，由Weapon读取应用参数并延迟进入原有Game派生的试验场。默认无此参数路径保持主入口，未改project.godot或main.tscn。附带cmd采用该入口；编辑器仍可直接运行protocol_lab.tscn。

