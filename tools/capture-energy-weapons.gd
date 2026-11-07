extends SceneTree

const COLORS := ["蓝色 · 可开火", "橙色 · 自动补能", "红色 · 能量耗尽", "蓝色 · 补给完成"]
var game: Node
var weapon: Node2D
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func capture() -> Image:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var camera: Camera2D = game.player.get_node("Camera2D")
	var scale_factor := Vector2(frame.get_size()) / Vector2(960,540)
	var foot: Vector2 = (game.player.global_position - camera.get_screen_center_position()) * scale_factor + Vector2(frame.get_size()) * 0.5
	var picture := frame.get_region(Rect2i(Vector2i(foot.round()) + Vector2i(-30,-48),Vector2i(80,64)))
	picture.resize(320,256,Image.INTERPOLATE_NEAREST)
	return picture

func clean_shot() -> void:
	for bullet in get_nodes_in_group("projectiles"):
		bullet.set_physics_process(false)
		bullet.queue_free()
	weapon.flash = 0
	weapon.recoil = 0
	weapon.queue_redraw()
	game.player.get_node("VisualController").hold_pose.update_pose()

func save_board(pictures: Array[Image], directory: String) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280,576)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for index in pictures.size():
		var origin := Vector2((index % 4) * 320, floori(float(index) / 4) * 288)
		var backdrop := ColorRect.new()
		backdrop.position = origin
		backdrop.size = Vector2(320,288)
		backdrop.color = Color("10202b")
		viewport.add_child(backdrop)
		var label := Label.new()
		label.text = ("裂隙步枪" if index < 4 else "脉冲手枪") + " / " + COLORS[index % 4]
		label.position = origin + Vector2(10,4)
		label.add_theme_font_size_override("font_size",19)
		viewport.add_child(label)
		var picture := TextureRect.new()
		picture.texture = ImageTexture.create_from_image(pictures[index])
		picture.position = origin + Vector2(0,32)
		viewport.add_child(picture)
	await RenderingServer.frame_post_draw
	check(viewport.get_texture().get_image().save_png(directory.path_join("energy-colors.png")) == OK, "save in-game color comparison")
	viewport.queue_free()

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.player.set_physics_process(false)
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var visual: Node = game.player.get_node("VisualController")
	visual.set_process(false)
	weapon = game.player.weapon
	var supply: Node2D = game.get_node_or_null("EnergySupply")
	check(supply != null, "production main has supply point")
	if supply == null:
		quit(1)
		return
	var pack_only := "--verify-pack" in OS.get_cmdline_user_args()
	var directory := ProjectSettings.globalize_path("res://reports/energy-weapons/gpu")
	if not pack_only:
		check(DirAccess.make_dir_recursive_absolute(directory) == OK, "create screenshot directory")
	var display_position := Vector2(544,480)
	game.player.global_position = display_position
	await process_frame
	await process_frame
	var pictures: Array[Image] = []
	for id in ["ar08","k9"]:
		check(weapon.equip_weapon(id), "equip " + id)
		weapon.tick(0.2)
		weapon.aim_at(game.player.global_position + Vector2(200,-9))
		weapon.show_behind_parent = false
		visual.hold_pose.update_pose()
		var ready: Texture2D = weapon.get_draw_texture()
		check(weapon.state.get_energy_status() == "ready" and ready != null, id + " ready texture")
		if not pack_only:
			pictures.append(await capture())
		weapon.state.ammo = 1
		check(weapon.try_shoot(), id + " spends final charge")
		clean_shot()
		var charging: Texture2D = weapon.get_draw_texture()
		check(weapon.state.get_energy_status() == "charging" and charging != ready, id + " charging texture")
		if not pack_only:
			pictures.append(await capture())
		weapon.tick(weapon.config.reload_duration)
		check(weapon.get_draw_texture() == ready, id + " automatic charge restores blue")
		weapon.state.ammo = 1
		weapon.state.reserve = 0
		check(weapon.try_shoot(), id + " spends final available energy")
		clean_shot()
		var empty: Texture2D = weapon.get_draw_texture()
		check(weapon.state.get_energy_status() == "empty" and empty != ready and empty != charging, id + " exhausted texture")
		check_glow_region(id, ready.get_image(), charging.get_image(), empty.get_image())
		if not pack_only:
			pictures.append(await capture())
		game.player.global_position = supply.global_position
		check(supply.try_resupply() and weapon.get_draw_texture() == ready, id + " real supply restores blue")
		game.player.global_position = display_position
		if not pack_only:
			pictures.append(await capture())
	if not pack_only:
		await save_board(pictures,directory)
		game.player.global_position = supply.global_position + Vector2(27,9)
		await process_frame
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(directory.path_join("energy-supply.png")) == OK, "save production supply point and HUD")
	game.queue_free()
	await process_frame
	print("ENERGY WEAPONS GPU: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func check_glow_region(id: String, ready: Image, charging: Image, empty: Image) -> void:
	var region: Rect2i = weapon.config.energy_glow_region
	var source: Image = weapon.config.weapon_texture.get_image()
	var unchanged := true
	var changed := 0
	var valid_hues := false
	for y in source.get_height():
		for x in source.get_width():
			var point := Vector2i(x,y)
			var original := source.get_pixelv(point)
			var blue := ready.get_pixelv(point)
			var orange := charging.get_pixelv(point)
			var red := empty.get_pixelv(point)
			if not region.has_point(point) or original.a == 0:
				unchanged = unchanged and blue == original and orange == original and red == original
			elif blue != orange and orange != red:
				changed += 1
				valid_hues = valid_hues or (blue.b > blue.r and orange.r > orange.g and orange.g > orange.b and red.r > red.g * 2.0 and orange.g > red.g)
			unchanged = unchanged and blue.a == original.a and orange.a == original.a and red.a == original.a
	check(unchanged and changed > 0, id + " only the original light region changes, with identical alpha")
	check(valid_hues, id + " light region has blue, orange and red hues")
