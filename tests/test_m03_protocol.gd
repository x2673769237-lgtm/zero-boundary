extends SceneTree
## M03 正式专项：真实Actor/Health/Weapon/Projectile，测试夹具仅停AI和输入更新。

const DEFINITION_PATH: String = "res://resources/protocols/kinetic_recovery.tres"
const RUNTIME_PATH: String = "res://scripts/protocols/protocol_runtime.gd"
const ATTACK_PATH: String = "res://scripts/combat/attack_context.gd"
const PROJECTILE_PATH: String = "res://scripts/combat/projectile.gd"
var checks: int = 0
var failures: int = 0
var definition: Resource

class RejectingTarget extends Node:
	var health: Node
	var calls: int = 0
	func _ready() -> void:
		add_to_group("enemies")
		health = load("res://scripts/core/health.gd").new()
		add_child(health)
	func take_damage(_amount: float) -> void:
		calls += 1

class LegacyTarget extends Node:
	var hp: float = 100.0
	var calls: int = 0
	func take_damage(amount: float) -> void:
		calls += 1
		hp -= amount

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	for path: String in [DEFINITION_PATH, RUNTIME_PATH, ATTACK_PATH, "res://scenes/protocol_lab.tscn"]:
		check(ResourceLoader.exists(path), "M03 必要资源存在：" + path)
	if failures > 0:
		_finish()
		return
	definition = load(DEFINITION_PATH)
	_test_resource()
	await _test_states_and_damage()
	await _test_invalid_damage_and_sources()
	await _test_generations_and_frequency()
	await _test_real_projectiles()
	await _test_lifecycle()
	await _test_restarts()
	check(get_nodes_in_group("player").is_empty() and get_nodes_in_group("enemies").is_empty(), "所有真实测试场景角色释放")
	check(get_nodes_in_group("projectiles").is_empty() and get_nodes_in_group("combat_feedback").is_empty(), "所有测试弹丸和反馈释放")
	_finish()

func _finish() -> void:
	print("M03 PROTOCOL: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _spawn_game(path: String = "res://scenes/main.tscn") -> Node:
	var game: Node = load(path).instantiate()
	root.add_child(game)
	current_scene = game
	_freeze(game)
	return game

func _freeze(game: Node) -> void:
	game.player.set_physics_process(false)
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)

func _enemy(index: int = 0, hp: float = 100000.0) -> Node:
	var target: Node = get_nodes_in_group("enemies")[index]
	target.health.max_health = hp
	target.health.reset()
	return target

func _equip(runtime: Node) -> void:
	check(runtime.acquire(definition), "本局获得动能回收")
	check(runtime.equip(&"kinetic_recovery"), "本局装备动能回收")

func _hit(runtime: Node, target: Node, damage: float = 25.0, origin: int = 0) -> float:
	var context: RefCounted = runtime.create_attack(origin)
	return float(context.resolve_damage(target, damage))

func _dispose(game: Node) -> void:
	game.queue_free()
	await process_frame
	await process_frame
	current_scene = null

func _wait_physics(frames: int) -> void:
	for i: int in range(frames):
		await physics_frame

func _test_resource() -> void:
	check(definition != null and definition.is_valid(), "静态 Resource 可加载且配置有效")
	check(definition.id == &"kinetic_recovery" and definition.display_name == "动能回收", "静态ID和显示名称符合定义")
	check(not String(definition.description).is_empty(), "静态描述存在")
	check(definition.protocol_type == &"hit_charge" and definition.trigger == &"valid_direct_damage", "协议类型与触发条件可配置")
	check(definition.parameters.charge_limit == 3 and definition.parameters.bonus_damage == 10.0, "动能回收3层和10点加成来自Resource")
	check(not definition.allow_duplicate_equip, "默认禁止重复装备")
	check(definition.get("charges") == null and definition.get("equipped") == null, "定义Resource不保存运行态充能或装备")
	var effect: RefCounted = definition.effect_script.new()
	check(effect.configure({"charge_limit": 2, "bonus_damage": 7.0}), "小型效果支持非默认Resource参数")
	check(effect.damage_bonus(1) == 0.0 and effect.damage_bonus(2) == 7.0 and effect.next_charges(2) == 0, "效果读取2层7点配置且正确消耗")
	for invalid: Dictionary in [{"charge_limit": 0}, {"charge_limit": -1}, {"charge_limit": 1.5}, {"bonus_damage": NAN}, {"bonus_damage": INF}, {"bonus_damage": -1.0}]:
		check(not effect.configure(invalid), "拒绝无效协议参数：" + str(invalid))

func _test_states_and_damage() -> void:
	var game: Node = _spawn_game()
	var runtime: Node = game.player.weapon.protocols
	var target: Node = _enemy()
	var parameters_before: Dictionary = definition.parameters.duplicate(true)
	var config_before: float = game.player.weapon.config.damage
	check(runtime.owned.is_empty() and runtime.equipped == null and runtime.charges == 0, "新局空所有权、空槽和0层")
	check(not runtime.equip(&"kinetic_recovery"), "未获得时不能装备")
	check(not runtime.acquire(null), "空定义不能获得")
	var invalid: Resource = load("res://scripts/protocols/protocol_definition.gd").new()
	check(not runtime.acquire(invalid), "无ID无效果的定义不能获得")
	check(_hit(runtime, target) == 25.0 and runtime.charges == 0, "未装备原版25点伤害且不充能")
	check(runtime.acquire(definition), "获得协议返回成功")
	check(not runtime.acquire(definition) and runtime.owned.size() == 1, "重复获得不产生多个实例")
	check(_hit(runtime, target) == 25.0 and runtime.charges == 0, "仅获得未装备不改变伤害")
	check(runtime.equip(&"kinetic_recovery") and runtime.charges == 0, "装备从0层开始")
	var changed_count: Array[int] = [0]
	var events: Array[int] = [0]
	target.health.changed.connect(func(_current: float, _maximum: float) -> void: changed_count[0] += 1)
	for index: int in range(4):
		var context: RefCounted = runtime.create_attack()
		var signal_data: Array[Variant] = []
		context.valid_damage.connect(func(id: int, target_id: int, amount: float, origin: int) -> void:
			events[0] += 1
			signal_data.assign([id, target_id, amount, origin]))
		var expected: float = 35.0 if index == 3 else 25.0
		var health_before: float = target.health.current
		check(context.resolve_damage(target, 25.0) == expected, "第%d次有效命中伤害为%d" % [index + 1, int(expected)])
		check(target.health.current == health_before - expected and changed_count[0] == index + 1, "第%d击仅调用一次Health结算" % [index + 1])
		check(runtime.charges == ((index + 1) % 4), "有效命中后充能为%d" % ((index + 1) % 4))
		check(signal_data == [context.attack_id, target.get_instance_id(), expected, 0], "有效伤害事件包含唯一攻击ID、目标、实际伤害和来源")
		check(context.resolved and context.requested_damage == expected and context.actual_damage == expected, "上下文保存单次请求伤害和实际伤害")
		check(context.resolve_damage(target, 25.0) == 0.0 and changed_count[0] == index + 1 and events[0] == index + 1, "相同攻击事件重放不重复伤害/充能/事件")
		if index < 3:
			var epoch: int = runtime.generation
			check(not runtime.equip(&"kinetic_recovery") and runtime.generation == epoch and runtime.charges == index + 1, "重复装备不刷新代次或充能")
	check(runtime.charges == 0, "强化命中清空全部层数且本击不重复充能")
	check(definition.parameters == parameters_before and game.player.weapon.config.damage == config_before, "命中过程不修改Protocol/Weapon静态配置")
	var shared_context: RefCounted = runtime.create_attack()
	var reentrant: Array[float] = []
	var on_health: Callable = func(_current: float, _maximum: float) -> void:
		reentrant.append(float(shared_context.resolve_damage(target, 25.0)))
	target.health.changed.connect(on_health)
	check(shared_context.resolve_damage(target, 25.0) == 25.0 and reentrant == [0.0], "Health信号重入相同攻击仍只有一次伤害")
	target.health.changed.disconnect(on_health)
	check(runtime.charges == 1, "重入不重复获得充能")
	check(runtime.unequip() and runtime.charges == 0 and runtime.equipped == null, "未满层卸载立即清理装备和充能")
	check(not runtime.unequip() and runtime.charges == 0, "重复卸载幂等")
	check(runtime.owned.size() == 1 and _hit(runtime, target) == 25.0 and runtime.charges == 0, "卸载保留获得记录并恢复普通伤害")
	check(runtime.equip(&"kinetic_recovery"), "卸载后允许重新装备")
	for i: int in range(3):
		_hit(runtime, target)
	check(runtime.charges == 3, "再次装备后可以正常蓄满3层")
	check(runtime.unequip() and runtime.charges == 0, "满充能卸载立即清空层数")
	check(_hit(runtime, target) == 25.0 and runtime.charges == 0, "满层卸载后下一击无加成泄漏")
	await _dispose(game)

func _test_invalid_damage_and_sources() -> void:
	var game: Node = _spawn_game()
	var runtime: Node = game.player.weapon.protocols
	var target: Node = _enemy()
	_equip(runtime)
	for value: float in [0.0, -1.0, NAN, INF]:
		check(_hit(runtime, target, value) == 0.0 and runtime.charges == 0, "无效伤害不会充能：" + str(value))
	var wall := Node.new()
	game.add_child(wall)
	check(_hit(runtime, wall) == 0.0 and runtime.charges == 0, "不支持伤害接口的墙体不充能")
	var legacy := LegacyTarget.new()
	game.add_child(legacy)
	check(_hit(runtime, legacy) == 0.0 and legacy.hp == 75.0 and legacy.calls == 1 and runtime.charges == 0, "旧无Health目标继续原伤害接口但不授权协议")
	var reject := RejectingTarget.new()
	game.add_child(reject)
	check(_hit(runtime, reject) == 0.0 and reject.calls == 1 and runtime.charges == 0, "有碰撞接口但未造成真实伤害时不充能")
	for i: int in range(3):
		_hit(runtime, target)
	check(runtime.charges == 3, "拒绝伤害前满充能")
	check(_hit(runtime, reject) == 0.0 and runtime.charges == 3, "满层无效伤害不消耗已有充能")
	var secondary: RefCounted = runtime.create_attack(1)
	secondary.parent_attack_id = runtime.create_attack().attack_id
	check(secondary.resolve_damage(target, 25.0) == 25.0 and runtime.charges == 3, "协议二次来源既不加成也不充能/消耗")
	check(secondary.origin == 1 and secondary.parent_attack_id > 0, "二次效果保留来源及父攻击标识")
	check(_hit(runtime, target) == 35.0 and runtime.charges == 0, "禁止二次触发后下一次直接命中正确强化")
	var player_health: float = game.player.health.current
	check(_hit(runtime, game.player) == 25.0 and game.player.health.current == player_health - 25.0 and runtime.charges == 0, "非敌方Actor不会激活命中蓄能协议")
	var dead: Node = _enemy(1, 10.0)
	dead.take_damage(10.0)
	check(_hit(runtime, dead) == 0.0 and runtime.charges == 0, "死亡目标不能产生有效伤害或充能")
	var lethal: Node = _enemy(2, 5.0)
	var lethal_context: RefCounted = runtime.create_attack()
	check(lethal_context.resolve_damage(lethal, 25.0) == 5.0 and lethal_context.requested_damage == 25.0, "致死实际伤害与过量请求伤害明确区分")
	check(runtime.charges == 1, "非最后敌人的致死有效命中正常加一层")
	await _dispose(game)

func _test_generations_and_frequency() -> void:
	var game: Node = _spawn_game()
	var runtime: Node = game.player.weapon.protocols
	var first: Node = _enemy(0, 1000000.0)
	var second: Node = _enemy(1, 1000000.0)
	var unarmed_context: RefCounted = runtime.create_attack()
	_equip(runtime)
	check(unarmed_context.resolve_damage(first, 25.0) == 25.0 and runtime.charges == 0, "未装备时发出的攻击不会追溯获得新协议")
	for i: int in range(3):
		_hit(runtime, first)
	var old_context: RefCounted = runtime.create_attack()
	var old_epoch: int = runtime.generation
	runtime.unequip()
	runtime.equip(&"kinetic_recovery")
	check(runtime.generation > old_epoch and old_context.resolve_damage(first, 25.0) == 25.0 and runtime.charges == 0, "卸载重装后旧攻击不继承新装备状态")
	var ids: Dictionary = {}
	var total: float = 0.0
	var all_exact: bool = true
	for i: int in range(1000):
		var context: RefCounted = runtime.create_attack()
		var expected: float = 35.0 if i % 4 == 3 else 25.0
		var target: Node = first if i % 2 == 0 else second
		var amount: float = context.resolve_damage(target, 25.0)
		all_exact = all_exact and amount == expected and runtime.charges == (i + 1) % 4
		total += amount
		ids[context.attack_id] = true
	check(ids.size() == 1000, "高频1000次跨多敌攻击标识全部唯一")
	check(all_exact and total == 27500.0 and runtime.charges == 0, "1000次多敌连续结算精确循环25/25/25/35且无残留")
	check(definition.parameters == {"charge_limit": 3, "bonus_damage": 10.0}, "高频命中不写回定义资源")
	var pending: RefCounted = runtime.create_attack()
	var ref: WeakRef = weakref(runtime)
	await _dispose(game)
	check(ref.get_ref() == null, "持有未结算上下文不会阻止旧运行态释放")
	var new_game: Node = _spawn_game()
	var fresh_target: Node = _enemy()
	check(pending.resolve_damage(fresh_target, 25.0) == 25.0, "旧运行态已释放的上下文安全回退普通伤害")
	check(new_game.player.weapon.protocols.charges == 0 and new_game.player.weapon.protocols.owned.is_empty(), "旧攻击不会污染另一局运行态")
	await _dispose(new_game)

func _test_real_projectiles() -> void:
	var game: Node = _spawn_game()
	var player: Node = game.player
	var weapon: Node = player.weapon
	var runtime: Node = weapon.protocols
	var target: Node = _enemy(0, 1000.0)
	target.position = Vector2(300, 480)
	_equip(runtime)
	await _wait_physics(2)
	var camera: Camera2D = player.get_node("Camera2D")
	var transform_before: Transform2D = camera.transform
	var camera_position: Vector2 = camera.global_position
	var player_position: Vector2 = player.global_position
	var attacks: Array[RefCounted] = []
	var collision_events: Array[int] = [0]
	var valid_events: Array[int] = [0]
	var changed_events: Array[int] = [0]
	weapon.attack_started.connect(func(context: RefCounted) -> void:
		attacks.append(context)
		context.valid_damage.connect(func(_id: int, _target_id: int, _amount: float, _origin: int) -> void: valid_events[0] += 1))
	target.health.changed.connect(func(_current: float, _maximum: float) -> void: changed_events[0] += 1)
	for i: int in range(4):
		weapon.tick(0.2)
		weapon.aim_at(target.global_position)
		var before: float = target.health.current
		check(weapon.try_shoot(), "真实Weapon第%d发成功生成弹丸" % (i + 1))
		var shots: Array[Node] = get_nodes_in_group("projectiles")
		check(shots.size() == 1 and shots[0].attack == attacks.back(), "真实弹丸携带本次唯一攻击上下文")
		shots[0].impacted.connect(func(_point: Vector2, actor: bool) -> void:
			if actor:
				collision_events[0] += 1)
		await _wait_physics(14)
		var expected: float = 35.0 if i == 3 else 25.0
		check(target.health.current == before - expected and runtime.charges == (i + 1) % 4, "真实扫掠第%d击伤害和充能正确" % (i + 1))
	check(weapon.state.ammo == 26 and attacks.size() == 4, "四次真实开火仅消耗四发弹药并生成四个攻击事件")
	check(collision_events[0] == 4 and valid_events[0] == 4 and changed_events[0] == 4, "四次攻击、碰撞、有效伤害各对应一次Health结算")
	check(camera.transform == transform_before and camera.global_position == camera_position and player.global_position == player_position, "真实协议射击不改变Camera和Player变换")
	check(camera.zoom == Vector2.ONE and camera.offset == Vector2.ZERO and not camera.position_smoothing_enabled, "协议触发保持Camera缩放、偏移和无平滑基线")
	check(ProjectSettings.get_setting("display/window/size/viewport_width") == 960 and ProjectSettings.get_setting("display/window/size/viewport_height") == 540, "协议场景保持960×540逻辑视口")
	check(player.move_speed == 170.0 and player.dash_speed == 460.0 and player.dash_duration == 0.14, "协议系统保持原移动冲刺配置")
	weapon.tick(0.2)
	weapon.aim_at(target.global_position)
	check(weapon.try_shoot() and runtime.charges == 0, "攻击发射事件本身不会产生充能")
	runtime.unequip()
	var target_before: float = target.health.current
	await _wait_physics(14)
	check(target.health.current == target_before - 25.0 and runtime.charges == 0, "真实飞行弹在卸载后命中没有额外伤害泄漏")
	runtime.equip(&"kinetic_recovery")
	weapon.tick(0.2)
	weapon.aim_at(Vector2(0, 480))
	weapon.try_shoot()
	var wall_collision: Array[int] = [0]
	get_nodes_in_group("projectiles")[0].impacted.connect(func(_point: Vector2, actor: bool) -> void:
		if not actor:
			wall_collision[0] += 1)
	var valid_before: int = valid_events[0]
	await _wait_physics(16)
	check(wall_collision[0] == 1 and runtime.charges == 0 and valid_events[0] == valid_before, "真实撞墙只产生碰撞事件且不充能")
	var bullet: Node = load(PROJECTILE_PATH).new()
	var miss_context: RefCounted = runtime.create_attack()
	bullet.configure(Vector2(176, 480), Vector2.UP, 25.0, 1.0, 5, [player.get_rid()] as Array[RID], null, miss_context)
	bullet.lifetime = 0.001
	game.add_child(bullet)
	await _wait_physics(3)
	check(runtime.charges == 0 and not miss_context.resolved and get_nodes_in_group("projectiles").is_empty(), "真实未命中弹丸过期回收且不产生有效伤害")
	await _dispose(game)

func _test_lifecycle() -> void:
	var game: Node = _spawn_game()
	var runtime: Node = game.player.weapon.protocols
	var target: Node = _enemy()
	_equip(runtime)
	_hit(runtime, target)
	_hit(runtime, target)
	var pending: RefCounted = runtime.create_attack()
	var effect_ref: WeakRef = weakref(runtime.get("_effect"))
	var cancel_connections: int = game.player.weapon.state.get_signal_connection_list("cancelled").size()
	game.player.take_damage(1000.0)
	check(game.status == "dead" and not runtime.active and runtime.owned.is_empty(), "真实玩家死亡同步终止并清理本局协议所有权")
	check(runtime.equipped == null and runtime.charges == 0 and runtime.get("_effect") == null, "真实死亡清空装备、临时充能和效果引用")
	check(effect_ref.get_ref() == null, "死亡及时释放小型效果对象")
	check(not runtime.acquire(definition) and not runtime.equip(&"kinetic_recovery"), "死亡终态不能通过调试接口重新装备")
	check(pending.resolve_damage(target, 25.0) == 25.0 and runtime.charges == 0, "死亡后旧攻击不能恢复充能")
	game.player.weapon.state.cancel()
	game.player.weapon.state.cancel()
	check(cancel_connections == 1 and game.player.weapon.state.get_signal_connection_list("cancelled").size() == 1, "重复取消不新增生产信号连接")
	check(not game.player.weapon.try_shoot(), "真实死亡后Weapon不能继续攻击")
	await _dispose(game)
	game = _spawn_game()
	runtime = game.player.weapon.protocols
	target = _enemy()
	_equip(runtime)
	for i: int in range(3):
		_hit(runtime, target)
	var enemies: Array[Node] = get_nodes_in_group("enemies")
	for enemy: Node in enemies:
		enemy.take_damage(10000000.0)
	check(game.status == "cleared" and not runtime.active and runtime.charges == 0, "真实清场终止满充能协议并清零")
	check(runtime.equipped == null and runtime.owned.is_empty() and not game.player.weapon.try_shoot(), "清场后装备引用/所有权释放且不能继续攻击")
	await _dispose(game)
	game = _spawn_game()
	runtime = game.player.weapon.protocols
	_equip(runtime)
	enemies = get_nodes_in_group("enemies")
	for i: int in range(1, enemies.size()):
		enemies[i].take_damage(1000.0)
	var final_target: Node = enemies[0]
	final_target.health.current = 10.0
	check(_hit(runtime, final_target) == 10.0 and game.status == "cleared", "最后一敌的有效伤害在原Game流程中触发清场")
	check(runtime.charges == 0 and runtime.equipped == null and not runtime.active, "结算中同步清场不会在返回后恢复临时状态")
	await _dispose(game)

func _test_restarts() -> void:
	var game: Node = _spawn_game("res://scenes/protocol_lab.tscn")
	var old_refs: Array[WeakRef] = []
	for cycle: int in range(3):
		var runtime: Node = game.player.weapon.protocols
		var target: Node = _enemy()
		_equip(runtime)
		for i: int in range(3):
			_hit(runtime, target)
		check(runtime.charges == 3, "第%d次重开前具有真实满充能状态" % (cycle + 1))
		old_refs.append(weakref(game.player))
		old_refs.append(weakref(runtime))
		old_refs.append(weakref(runtime.get("_effect")))
		var pending: RefCounted = runtime.create_attack()
		game.restart()
		game.restart()
		await process_frame
		await process_frame
		await _wait_physics(2)
		game = current_scene
		_freeze(game)
		var fresh: Node = game.player.weapon.protocols
		check(game.status == "active" and game.remaining == 6 and get_nodes_in_group("player").size() == 1, "第%d次真实reload恢复唯一玩家与六敌" % (cycle + 1))
		check(fresh.active and fresh.owned.is_empty() and fresh.equipped == null and fresh.charges == 0, "第%d次重开协议所有权/装备/充能全部干净" % (cycle + 1))
		check(fresh.changed.get_connections().size() == 1 and game.player.weapon.state.cancelled.get_connections().size() == 1, "第%d次重开调试状态与生产取消信号各仅一个连接" % (cycle + 1))
		var new_target: Node = _enemy()
		check(pending.resolve_damage(new_target, 25.0) == 25.0 and fresh.charges == 0, "第%d次重开旧上下文不能影响新局协议" % (cycle + 1))
	var released: bool = true
	for ref: WeakRef in old_refs:
		released = released and ref.get_ref() == null
	check(released, "连续三次重开释放旧Player、运行态和效果引用")
	await _dispose(game)
