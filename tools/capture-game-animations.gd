extends SceneTree
## GPU evidence from the actual game. Only real gameplay APIs drive animation.
var game: Node
var visual: Node
var actor: Node
var checks := 0
var failures := 0
var output := ""

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _frames(count: int) -> void:
	for i in count:
		paused = false
		await physics_frame
		await process_frame

func _release() -> void:
	for action: String in ["move_up", "move_down", "move_left", "move_right", "shoot", "reload", "dash"]:
		Input.action_release(action)

func _aim(direction: Vector2) -> void:
	root.warp_mouse(game.player.get_global_transform_with_canvas() * (direction * 160.0))

func _run() -> void:
	output = ProjectSettings.globalize_path("res://reports/player-integration/gpu")
	check(DirAccess.make_dir_recursive_absolute(output) == OK, "GPU evidence directory")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.gui_disable_input = true
	game.set_process_unhandled_input(false)
	await _frames(3)
	check(game.scene_file_path == "res://scenes/main.tscn", "actual main.tscn")
	check(get_nodes_in_group("enemies").size() == 6, "six original enemies present")
	check(get_nodes_in_group("world").size() == 11, "original world collision bodies present")
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	visual = game.player.get_node_or_null("VisualController")
	check(visual != null, "real player VisualController")
	if visual == null:
		quit(1)
		return
	actor = visual.get("animation")
	check(actor != null and actor.is_configured(), "manifest and atlases configured in real game")
	if actor == null or not actor.is_configured():
		quit(1)
		return
	game.player.global_position = Vector2(544, 480)
	_aim(Vector2.DOWN)
	await _frames(4)
	check(game.player.self_modulate.a == 0.0 and actor.sprite.is_visible_in_tree(), "old root art hidden; new atlas visible")
	await _capture("01-idle.png", "idle")
	for action: String in ["move_left", "move_right", "move_up", "move_down"]:
		var expected: String = {"move_left":"west", "move_right":"east", "move_up":"north", "move_down":"south"}[action]
		_aim(Vector2.UP if action == "move_up" else Vector2.DOWN)
		Input.action_press(action)
		await _frames(10)
		check(actor.get_state() == "walk" and actor.get_facing() == expected, "real physics walk " + expected)
		if action == "move_up":
			check(game.player.weapon.show_behind_parent, "upward weapon behind body")
			await _capture("02-walk-up-weapon-behind.png", "walk")
		elif action == "move_down":
			check(not game.player.weapon.show_behind_parent, "downward weapon before body")
			await _capture("03-walk-down-weapon-front.png", "walk")
		Input.action_release(action)
		await _frames(3)
	var ammo_before: int = game.player.weapon.state.ammo
	check(game.player.weapon.try_shoot(), "actual weapon shot accepted")
	await _frames(2)
	check(game.player.weapon.state.ammo == ammo_before - 1, "shot consumed real ammunition")
	await _capture("04-shoot.png", "shoot")
	await _frames(16)
	check(game.player.weapon.state.start_reload(), "actual weapon reload accepted")
	await _frames(30)
	check(game.player.weapon.state.reloading, "real reload still running")
	await _capture("05-reload.png", "reload")
	await _frames(120)
	Input.action_press("move_right")
	Input.action_press("dash")
	await _frames(2)
	check(game.player.dash_remaining > 0.0, "actual dash timer active")
	await _capture("06-dash.png", "dash")
	_release()
	await _frames(30)
	game.player.take_damage(10.0)
	await _frames(2)
	await _capture("07-hit.png", "hit")
	await _frames(30)
	game.player.set_physics_process(false)
	game.player.velocity = Vector2.ZERO
	game.player.global_position = Vector2(416, 246)
	load("res://scripts/visual/depth.gd").apply(game.player, 246.0)
	game.player.weapon.aim_at(game.player.global_position + Vector2.UP * 100)
	await _frames(40)
	check(game.arena.cargo_visuals[0].occlusion_alpha < 0.5 and game.player.get_node("OcclusionOutline").visible, "north of box: transparency and frame outline active")
	await _capture("08-box-behind.png", "idle")
	game.player.global_position = Vector2(416, 436)
	load("res://scripts/visual/depth.gd").apply(game.player, 436.0)
	game.player.weapon.aim_at(game.player.global_position + Vector2.DOWN * 100)
	await _frames(40)
	check(game.arena.cargo_visuals[0].occlusion_alpha == 1.0 and not game.player.get_node("OcclusionOutline").visible, "south of box: opaque and actor in front")
	await _capture("09-box-front.png", "idle")
	game.player.set_physics_process(true)
	game.player.global_position = Vector2(544, 480)
	await _frames(3)
	game.player.take_damage(10000.0)
	await _frames(70)
	check(game.status == "dead" and not game.player.is_physics_processing(), "real death stopped parent physics")
	check(not game.player.weapon.visible, "death hid actual weapon")
	check(actor.sprite.frame == actor.sprite.sprite_frames.get_frame_count(actor.sprite.animation) - 1, "death completed despite stopped player physics")
	# The original settlement modal covers the player. Hide only this game's HUD
	# for one frame to expose the real corpse, then restore it immediately.
	game.hud.hide()
	await _capture("10-death-complete.png", "death")
	game.hud.show()
	check(game.hud.visible, "original settlement HUD restored after corpse capture")
	_release()
	paused = false
	game.queue_free()
	await process_frame
	await process_frame
	check(get_nodes_in_group("player").is_empty() and get_nodes_in_group("enemies").is_empty(), "capture cleanup removed original scene nodes")
	print("GAME ANIMATION GPU: %d checks, %d failures; 10 actual-game screenshots" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _capture(filename: String, expected_state: String) -> void:
	check(actor.get_state() == expected_state, filename + " actual state " + actor.get_state())
	await RenderingServer.frame_post_draw
	var frame: Image = root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), filename + " 1280x720 GPU viewport")
	if frame != null:
		check(frame.save_png(output.path_join(filename)) == OK, "saved " + filename)
	print("FRAME: ", filename, " state=", actor.get_state(), " face=", actor.get_facing(), " frame=", actor.sprite.frame, " feet=", game.player.global_position)
