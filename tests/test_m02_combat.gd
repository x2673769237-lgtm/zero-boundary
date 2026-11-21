extends SceneTree

class Target extends StaticBody2D:
	var health: float = 100.0
	var hits: int = 0
	func take_damage(amount: float) -> void:
		hits += 1
		health -= amount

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
	_test_cadence()
	await _test_lifetime()
	if not "--bugs-only" in OS.get_cmdline_user_args():
		await _test_held_fire()
		await _test_feedback()
	print("M02 COMBAT: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _test_cadence() -> void:
	var config: Resource = load("res://scripts/combat/weapon_config.gd").new()
	var state: RefCounted = load("res://scripts/combat/weapon_state.gd").new(config)
	state.try_fire()
	state.tick(0.5)
	check(state.try_fire(), "卡顿后允许下一发")
	check(not state.try_fire(), "卡顿后同帧再次开火仍被冷却拒绝")
	state = load("res://scripts/combat/weapon_state.gd").new(config)
	state.try_fire()
	state.tick(0.249999)
	state.try_fire()
	check(not state.try_fire(), "冷却余量接近一整间隔时不能重入")
	for hz: int in [30, 60, 144]:
		state = load("res://scripts/combat/weapon_state.gd").new(config)
		var count: int = 0
		for frame: int in range(hz * 2):
			state.tick(1.0 / hz)
			if state.try_fire():
				count += 1
		check(count == 16, "%dHz两秒仍为16发" % hz)
	state.ammo = 0
	var reserve: int = state.reserve
	var empty_rejected: bool = true
	for i: int in range(50):
		state.tick(0.2)
		if state.try_fire():
			empty_rejected = false
	check(empty_rejected, "空弹匣连续50次尝试都不产生有效射击")
	check(state.reserve == reserve and state.ammo == 0, "空弹射击不动备弹且弹匣不变负")

func _make_target(stage: Node, point: Vector2) -> Target:
	var target := Target.new()
	target.position = point
	target.collision_layer = 4
	target.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(4, 40)
	shape.shape = rect
	target.add_child(shape)
	stage.add_child(target)
	return target

func _test_lifetime() -> void:
	var stage := Node2D.new()
	root.add_child(stage)
	current_scene = stage
	var near: Target = _make_target(stage, Vector2(150, 200))
	var far: Target = _make_target(stage, Vector2(160, 300))
	await physics_frame
	await physics_frame
	for y: int in [200, 300]:
		var bullet: Node2D = load("res://scripts/combat/projectile.gd").new()
		bullet.configure(Vector2(140, y), Vector2.RIGHT, 25.0, 1000.0, 5, [] as Array[RID])
		bullet.lifetime = 0.012
		stage.add_child(bullet)
	await physics_frame
	await physics_frame
	check(near.hits == 1 and near.health == 75.0, "弹丸寿命末段仍正确扫掠并伤害一次")
	check(far.hits == 0, "末段只前进剩余寿命，不超出射程")
	check(get_nodes_in_group("projectiles").is_empty(), "过期弹丸均已释放")
	stage.queue_free()
	await process_frame

func _test_feedback() -> void:
	var config: Resource = load("res://scripts/combat/weapon_config.gd").new()
	var has_lifetime: bool = config.get("projectile_lifetime") != null
	check(has_lifetime, "Resource提供弹丸存在时间")
	check(ResourceLoader.exists("res://scripts/combat/impact_effect.gd"), "提供短时撞击反馈")
	if not has_lifetime or not ResourceLoader.exists("res://scripts/combat/impact_effect.gd"):
		return
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.player.set_physics_process(false)
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var weapon: Node2D = game.player.weapon
	weapon.config.projectile_lifetime = 0.075
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 22050
	sample.data = PackedByteArray([0, 0, 0, 0])
	weapon.config.fire_sound = sample
	weapon.aim_at(game.player.global_position + Vector2.RIGHT * 200)
	var ammo_before: int = weapon.state.ammo
	var camera: Camera2D = game.player.get_node("Camera2D")
	var before_transform: Transform2D = camera.transform
	check(weapon.try_shoot() and weapon.state.ammo == ammo_before - 1, "武器实际生成一颗弹丸并扣一发")
	check(weapon.sound.stream == sample, "可配置射击音频实际接入播放器")
	check(weapon.recoil > 0.0 and weapon.recoil <= 4.0, "后坐只在武器显示上轻微生效")
	check(camera.transform == before_transform, "开火不修改Camera变换")
	var shots: Array[Node] = get_nodes_in_group("projectiles")
	check(shots.size() == 1 and is_equal_approx(shots[0].lifetime, 0.075), "武器传递配置寿命至真实弹丸")
	check(not weapon.try_shoot() and get_nodes_in_group("projectiles").size() == 1, "同帧再射击不产生额外节点")
	weapon.tick(0.3)
	check(weapon.recoil == 0.0, "武器后坐能够自然恢复")
	await create_timer(0.15).timeout
	check(get_nodes_in_group("projectiles").is_empty(), "短寿命配置实际回收弹丸")
	var target: Target = _make_target(game, Vector2(250, 300))
	await physics_frame
	await physics_frame
	var bullet: Node2D = load("res://scripts/combat/projectile.gd").new()
	config.hit_sound = sample
	bullet.configure(Vector2(230, 300), Vector2.RIGHT, 25.0, 1000.0, 5, [] as Array[RID], config)
	var impacts: Array[int] = [0]
	bullet.impacted.connect(func(_point: Vector2, _actor: bool) -> void: impacts[0] += 1)
	game.add_child(bullet)
	await physics_frame
	await physics_frame
	check(target.hits == 1 and impacts[0] == 1, "一次命中仅一次伤害与一次反馈事件")
	check(not get_nodes_in_group("combat_feedback").is_empty(), "真实命中生成轻量撞击效果")
	var effect: Node = get_nodes_in_group("combat_feedback")[0]
	var audio: AudioStreamPlayer2D = effect.get_node_or_null("ImpactAudio")
	check(audio != null and audio.stream == sample, "配置命中音频实际传至撞击播放器")
	await create_timer(0.4).timeout
	check(get_nodes_in_group("combat_feedback").is_empty(), "撞击与音频节点限时回收")
	var impact_script: Script = load("res://scripts/combat/impact_effect.gd")
	for i: int in range(100):
		impact_script.spawn(game, Vector2(200, 200), Vector2.LEFT, false, null, -18.0)
	check(get_nodes_in_group("combat_feedback").size() <= 32, "瞬间大量撞击反馈保持节点数量有界")
	game.queue_free()
	await process_frame
	check(get_nodes_in_group("projectiles").is_empty() and get_nodes_in_group("combat_feedback").is_empty(), "场景释放不残留战斗反馈")

func _test_held_fire() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	await physics_frame
	await physics_frame
	Input.action_press("shoot")
	for i: int in range(120):
		await physics_frame
	Input.action_release("shoot")
	check(game.player.weapon.state.ammo == 14, "实际玩家按住射击120物理帧消耗16发")
	check(get_nodes_in_group("projectiles").size() <= 16, "连续射击活动弹丸数量有界")
	game.player.weapon.state.ammo = 2
	game.player.weapon.state.cooldown = 0.0
	Input.action_press("shoot")
	for i: int in range(60):
		await physics_frame
		if game.player.weapon.state.get_energy_status() == "charging":
			break
	Input.action_release("shoot")
	check(game.player.weapon.state.ammo == 0 and game.player.weapon.state.reserve == 120 and game.player.weapon.state.get_energy_status() == "charging" and not game.player.weapon.state.reloading, "实际持续射击耗空后自动充能，完成前不提前转移储能")
	game.queue_free()
	await process_frame
