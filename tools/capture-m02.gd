extends SceneTree
## 实际GPU固定帧验收，不修改Camera或视口设置。
class WeaponClock extends Node:
	var weapon: Node
	func _process(delta: float) -> void:
		if is_instance_valid(weapon):
			weapon.tick(delta)

var game: Node
var impact_received: bool = false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	game.player.set_physics_process(false)
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var target: CharacterBody2D = get_nodes_in_group("enemies")[0]
	target.position = Vector2(300, 480)
	load("res://scripts/visual/depth.gd").apply(target, target.global_position.y)
	var clock := WeaponClock.new()
	clock.weapon = game.player.weapon
	clock.process_mode = Node.PROCESS_MODE_PAUSABLE
	game.add_child(clock)
	DisplayServer.window_set_title("零界 M02 · 战斗反馈验收")
	for i: int in range(4):
		paused = false
		await physics_frame
	await _capture("idle.png")
	game.player.weapon.aim_at(target.global_position)
	game.player.weapon.try_shoot()
	var bullet: Node = get_nodes_in_group("projectiles")[0]
	bullet.impacted.connect(func(_point: Vector2, _actor: bool) -> void: impact_received = true)
	paused = false
	await process_frame
	await _capture("muzzle.png")
	for i: int in range(45):
		if impact_received:
			break
		paused = false
		await physics_frame
	await _capture("hit.png")
	print("M02 GPU: impact=", impact_received, " enemy_hp=", target.health.current, " ammo=", game.player.weapon.state.ammo)
	var success: bool = impact_received and target.health.current == 75.0 and game.player.weapon.state.ammo == 29
	game.queue_free()
	await process_frame
	quit(0 if success else 1)

func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var frame: Image = root.get_texture().get_image()
	var result: Error = frame.save_png(ProjectSettings.globalize_path("res://reports/m02/" + filename))
	if result != OK:
		push_error("保存反馈截图失败: " + filename)
	print("CAPTURED M02: ", filename, " ", frame.get_size())
