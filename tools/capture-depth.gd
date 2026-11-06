extends SceneTree
## 用真实Godot渲染生成确定性验收图；不模拟或操作用户窗口。
var game: Node
var output_root: String

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	output_root = ProjectSettings.globalize_path("res://reports/")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	game.player.set_physics_process(false)
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	DisplayServer.window_set_title("零界 · 俯视立体效果验收")
	await _capture(Vector2(544, 320), "depth-overview.png")
	await _capture(Vector2(416, 246), "depth-behind.png")
	await _capture(Vector2(416, 436), "depth-front.png")
	game.queue_free()
	await process_frame
	quit()

func _capture(point: Vector2, filename: String) -> void:
	paused = false
	game.player.global_position = point
	load("res://scripts/visual/depth.gd").apply(game.player, point.y)
	game.player.weapon.aim_at(point + Vector2(120, -40))
	for i: int in range(40):
		paused = false
		await process_frame
	await RenderingServer.frame_post_draw
	var frame: Image = root.get_texture().get_image()
	var result: Error = frame.save_png(output_root.path_join(filename))
	if result != OK:
		push_error("验收图保存失败: " + filename)
		quit(1)
	print("CAPTURED: ", filename, " ", frame.get_size())
