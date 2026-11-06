extends SceneTree
## GPU真实武器/弹丸/敌人结算。仅固定测试夹具，不修改任何生产基线。
var game: Node
var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)
	else:
		print("PASS: " + label)

func _run() -> void:
	game = load("res://scenes/protocol_lab.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	game.player.set_physics_process(false)
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var target: Node2D = get_nodes_in_group("enemies")[0]
	target.position = Vector2(300, 480)
	load("res://scripts/visual/depth.gd").apply(target, target.global_position.y)
	target.health.max_health = 500.0
	target.health.current = 500.0
	DisplayServer.window_set_title("零界 M03 · 协议真实战斗验收")
	for frame: int in range(4):
		paused = false
		await physics_frame
	var runtime: Node = game.player.weapon.protocols
	check(runtime.acquire(load("res://resources/protocols/kinetic_recovery.tres")), "获得真实协议Resource")
	check(runtime.equip(&"kinetic_recovery"), "装备动能回收")
	await capture("equipped.png")
	for index: int in range(4):
		await fire_at(target)
		check(target.health.current == 500.0 - 25.0 * (index + 1) - (10.0 if index == 3 else 0.0), "第%d发真实弹丸伤害" % (index + 1))
		check(runtime.charges == (index + 1 if index < 3 else 0), "第%d发充能状态" % (index + 1))
		if index == 2:
			await capture("charged.png")
		if index == 3:
			await capture("enhanced.png")
	check(runtime.unequip(), "卸载动能回收")
	await fire_at(target)
	check(target.health.current == 365.0 and runtime.charges == 0, "卸载后恢复25普通伤害且零充能")
	await capture("unequipped.png")
	game.player.take_damage(1000.0)
	check(not runtime.active and runtime.owned.is_empty() and runtime.equipped == null, "真实玩家死亡清理协议")
	await capture("death.png")
	print("M03 GPU: %d checks, %d failures" % [checks, failures])
	game.queue_free()
	await create_timer(0.2).timeout
	quit(0 if failures == 0 else 1)

func fire_at(target: Node2D) -> void:
	game.player.weapon.tick(0.2)
	game.player.weapon.aim_at(target.global_position)
	check(game.player.weapon.try_shoot(), "真实Weapon成功发弹")
	for frame: int in range(30):
		paused = false
		await physics_frame
		if get_nodes_in_group("projectiles").is_empty():
			break

func capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var result: Error = root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://reports/m03/" + filename))
	check(result == OK, "GPU截图保存 " + filename)
