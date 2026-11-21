extends SceneTree

var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func _run() -> void:
	for path: String in ["res://scripts/core/health.gd", "res://scripts/combat/weapon_state.gd", "res://scripts/combat/weapon_config.gd"]:
		check(ResourceLoader.exists(path), "核心实现存在: " + path)
	if failures > 0:
		_finish()
		return
	await _test_health()
	_test_weapon()
	_test_input_map()
	if ResourceLoader.exists("res://scenes/main.tscn") and not "--unit-only" in OS.get_cmdline_user_args():
		await _test_scene()
		await _test_end_frame()
		await _test_player_physics()
		await _test_restart()
	_finish()

func _test_health() -> void:
	var health: Node = load("res://scripts/core/health.gd").new()
	root.add_child(health)
	var deaths: Array[int] = [0]
	health.died.connect(func() -> void: deaths[0] += 1)
	check(health.current == 100.0, "生命初始100")
	check(not health.damage(-5.0), "拒绝负伤害")
	check(not health.damage(NAN), "拒绝非有限伤害")
	check(health.damage(25.0) and health.current == 75.0, "统一入口扣血")
	health.damage(1000.0)
	health.damage(10.0)
	check(health.current == 0.0 and health.dead and deaths[0] == 1, "死亡仅一次并钳制生命")
	health.reset()
	check(health.current == 100.0 and not health.dead, "重置生命")
	health.queue_free()
	await process_frame

func _test_weapon() -> void:
	var config: Resource = load("res://scripts/combat/weapon_config.gd").new()
	var state: RefCounted = load("res://scripts/combat/weapon_state.gd").new(config)
	check(state.ammo == 30 and state.reserve == 120, "初始弹药30/120")
	check(state.try_fire() and state.ammo == 29, "开火仅消耗一发")
	check(not state.try_fire() and state.ammo == 29, "冷却内拒绝重复开火")
	state.tick(0.125)
	check(state.try_fire(), "8发每秒冷却")
	check(state.start_reload() and not state.start_reload(), "换弹不能重入")
	check(not state.try_fire(), "换弹中禁止射击")
	state.tick(1.39)
	check(state.ammo == 28, "换弹结束前不加弹")
	state.tick(0.02)
	check(state.ammo == 30 and state.reserve == 118 and not state.reloading, "换弹守恒")
	check(not state.start_reload(), "满弹匣不换弹")
	state.ammo = 0
	state.reserve = 3
	state.start_reload()
	state.tick(2.0)
	check(state.ammo == 3 and state.reserve == 0, "备弹不足只装剩余弹药")
	state.cancel()
	check(not state.try_fire() and not state.start_reload(), "死亡取消武器操作")
	var continuous: RefCounted = load("res://scripts/combat/weapon_state.gd").new(config)
	var fired: int = 0
	for frame: int in range(120):
		continuous.tick(1.0 / 60.0)
		if continuous.try_fire():
			fired += 1
	check(fired == 16, "60Hz连续射击2秒精确16发")

func _test_input_map() -> void:
	var bindings: Dictionary = {"move_up": KEY_W, "move_down": KEY_S, "move_left": KEY_A, "move_right": KEY_D, "reload": KEY_R, "dash": KEY_SPACE, "pause": KEY_ESCAPE}
	for action: String in bindings:
		var event := InputEventKey.new()
		event.keycode = bindings[action]
		event.pressed = true
		# 实际Windows自动化事件的逻辑码正确，扫描码可能缺失或不同。
		event.physical_keycode = 4194313 if action == "pause" else 0
		check(event.is_action_pressed(action), "逻辑键码兼容: " + action)

func _test_scene() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await physics_frame
	await physics_frame
	check(get_nodes_in_group("player").size() == 1, "主场景仅一名玩家")
	check(game.remaining == 6, "六名同类型机械敌人")
	check(game.arena.find_path(Vector2(160, 160), Vector2(1300, 800)).size() > 1, "厂房可寻路")
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var player: CharacterBody2D = game.player
	player.global_position = Vector2(100, 300)
	Input.action_press("move_right")
	Input.action_press("move_up")
	await physics_frame
	await physics_frame
	check(player.velocity.length() <= player.move_speed + 0.01, "斜向移动无加速")
	Input.action_release("move_right")
	Input.action_release("move_up")
	var target: CharacterBody2D = get_nodes_in_group("enemies")[0]
	target.global_position = Vector2(220, 300)
	player.global_position = Vector2(100, 300)
	var before: float = target.health.current
	var wall := StaticBody2D.new()
	wall.position = Vector2(160, 300)
	wall.collision_layer = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(12, 70)
	shape.shape = rect
	wall.add_child(shape)
	game.add_child(wall)
	await physics_frame
	_fire_test_bullet(game, Vector2(100, 300))
	await physics_frame
	await physics_frame
	check(target.health.current == before, "高速弹丸被墙阻挡")
	wall.queue_free()
	await physics_frame
	_fire_test_bullet(game, Vector2(100, 300))
	for i: int in range(5):
		await physics_frame
	check(target.health.current == before - 25.0, "单颗高速弹仅伤害一次")
	game.toggle_pause()
	var time_before: float = game.elapsed
	await create_timer(0.06, true).timeout
	check(paused and game.elapsed == time_before, "暂停冻结本局计时")
	game.toggle_pause()
	player.health.damage(1000.0)
	Input.action_press("move_right")
	Input.action_press("shoot")
	await physics_frame
	await physics_frame
	check(player.velocity == Vector2.ZERO and not player.is_alive(), "死亡停止玩家控制")
	check(not player.weapon.state.try_fire() and game.status == "dead", "死亡停止射击并切换结算")
	Input.action_release("move_right")
	Input.action_release("shoot")
	game.queue_free()
	await process_frame
	var fresh: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(fresh)
	current_scene = fresh
	await physics_frame
	check(fresh.status == "active" and fresh.remaining == 6 and fresh.player.health.current == 100.0 and fresh.player.weapon.state.ammo == 30, "新局恢复生命弹药敌人与状态")
	fresh.queue_free()
	await process_frame
	check(get_nodes_in_group("player").is_empty() and get_nodes_in_group("enemies").is_empty(), "场景释放清除角色引用")

func _fire_test_bullet(game: Node, origin: Vector2) -> void:
	var bullet: Node2D = load("res://scripts/combat/projectile.gd").new()
	bullet.configure(origin, Vector2.RIGHT, 25.0, 10000.0, 5, [] as Array[RID])
	game.add_child(bullet)

func _test_end_frame() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.player.set_physics_process(false)
	var enemies: Array[Node] = get_nodes_in_group("enemies")
	for enemy: Node in enemies:
		enemy.set_physics_process(false)
	for i: int in range(5):
		enemies[i].take_damage(1000.0)
	var last: CharacterBody2D = enemies[5]
	last.position = Vector2(220, 480)
	game.player.position = Vector2(100, 480)
	game.player.health.damage(91.0)
	await physics_frame
	await physics_frame
	var winning: Node2D = load("res://scripts/combat/projectile.gd").new()
	winning.configure(Vector2(200, 480), Vector2.RIGHT, 1000.0, 900.0, 5, [game.player.get_rid()] as Array[RID])
	game.add_child(winning)
	var incoming: Node2D = load("res://scripts/combat/projectile.gd").new()
	incoming.configure(Vector2(120, 480), Vector2.LEFT, 9.0, 900.0, 3, [last.get_rid()] as Array[RID])
	game.add_child(incoming)
	await physics_frame
	await physics_frame
	check(game.status == "cleared" and game.player.health.current == 9.0, "清场当帧取消后续弹丸，结算不被改写")
	game.queue_free()
	await process_frame

func _finish() -> void:
	print("TEST RESULT: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _test_player_physics() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var player: CharacterBody2D = game.player
	player.position = Vector2(100, 480)
	Input.action_press("move_right")
	await physics_frame
	await physics_frame
	check(is_equal_approx(player.velocity.length(), player.move_speed), "水平移动使用配置速度")
	var start_x: float = player.position.x
	Input.action_press("dash")
	await physics_frame
	await physics_frame
	check(player.velocity.length() == player.dash_speed and player.dash_cooldown_remaining > 0.0, "冲刺速度与冷却生效")
	Input.action_release("dash")
	Input.action_release("move_right")
	for i: int in range(12):
		await physics_frame
	check(player.position.x - start_x > 55.0 and player.dash_remaining == 0.0, "冲刺完成后恢复普通控制")
	player.position = Vector2(42, 480)
	player.dash_cooldown_remaining = 0.0
	Input.action_press("move_left")
	Input.action_press("dash")
	for i: int in range(12):
		await physics_frame
	check(player.position.x >= 40.9, "冲刺被厂房墙体挡住")
	Input.action_release("move_left")
	Input.action_release("dash")
	player.weapon.aim_at(player.global_position + Vector2(0, -100))
	check(is_equal_approx(player.weapon.rotation, -PI / 2.0), "枪管朝向世界瞄准点")
	player.weapon.state.ammo = 29
	var key := InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	Input.parse_input_event(key)
	await physics_frame
	await physics_frame
	check(player.weapon.config.uses_energy and not player.weapon.state.reloading and player.weapon.state.ammo == 29 and player.weapon.state.get_energy_status() == "ready", "正式能量枪忽略R，不换弹或重置现有能量")
	key.pressed = false
	Input.parse_input_event(key)
	player.set_physics_process(false)
	player.weapon.tick(0.2)
	player.weapon.state.ammo = 1
	check(player.weapon.try_shoot() and player.weapon.state.ammo == 0 and player.weapon.state.get_energy_status() == "charging" and not player.weapon.state.reloading, "最后一发自动开始充能且不进入换弹")
	var reserve_before: int = player.weapon.state.reserve
	player.weapon.tick(player.weapon.state.charge_remaining)
	check(player.weapon.state.ammo == 30 and player.weapon.state.reserve == reserve_before-30 and player.weapon.state.get_energy_status() == "ready", "自动充能完成后转移储能并恢复就绪")
	game.queue_free()
	await process_frame

func _test_restart() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.player.weapon.state.ammo = 3
	game.player.health.damage(40.0)
	game.toggle_pause()
	game.restart()
	await process_frame
	await process_frame
	await physics_frame
	var fresh: Node = current_scene
	check(not is_instance_valid(game) and fresh.status == "active" and not paused, "暂停中实际重载场景成功")
	check(fresh.remaining == 6 and fresh.player.weapon.state.ammo == 30 and fresh.player.health.current == 100.0, "重试清除所有旧局状态")
	check(get_nodes_in_group("player").size() == 1 and get_nodes_in_group("enemies").size() == 6, "实际重试无角色节点残留")
	fresh.queue_free()
	await process_frame
