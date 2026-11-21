extends SceneTree
## Deterministic evidence from unchanged real main scene, not a preview stage.
var game: Node
var visual: Node
var pose: Node
var weapon: Node
var actor: Node
var output := ""
var checks := 0
var failures := 0
var crops: Array[Image] = []
var walk_crops: Array[Image] = []

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: ", label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func _aim(direction: Vector2) -> void:
	weapon.aim_at(game.player.global_position + direction * 160.0)
	visual._process(0.0)

func _grips(label: String) -> void:
	var hands: Dictionary = pose.get_hand_positions()
	var grips: Dictionary = weapon.get_grip_points()
	var primary: Vector2 = game.player.to_local(weapon.to_global(grips.primary))
	var support: Vector2 = game.player.to_local(weapon.to_global(grips.support))
	check(pose.is_holding(), label + " real holding pose active")
	check(hands.has("primary") and hands.primary.distance_to(primary) < 0.01, label + " primary hand follows actual recoil grip")
	if weapon.get_grip_profile() == "one_handed":
		check(hands.support.distance_to(support) > 5, label + " free hand away from gun")
	elif not weapon.state.reloading:
		check(hands.support.distance_to(support) < 0.01, label + " support hand attached to actual gun grip")
	print("POSE: ", label, " id=", weapon.get_weapon_id(), " profile=", weapon.get_grip_profile(), " rotation=", weapon.rotation, " recoil=", weapon.recoil, " hands=", hands, " grips=", grips)

func _capture(filename: String, comparison: bool = false, walk: bool = false) -> void:
	await RenderingServer.frame_post_draw
	var frame: Image = root.get_texture().get_image()
	check(frame != null and frame.get_size() == Vector2i(1280, 720), filename + " actual 1280x720 GPU image")
	if frame == null:
		return
	check(frame.save_png(output.path_join(filename)) == OK, "saved " + filename)
	if comparison or walk:
		var camera: Camera2D = game.player.get_node("Camera2D")
		var foot: Vector2 = (game.player.global_position - camera.get_screen_center_position()) * Vector2(1280.0 / 960.0, 720.0 / 540.0) + Vector2(frame.get_size()) / 2.0
		var region := Rect2i(Vector2i(foot.round()) + Vector2i(-56, -78), Vector2i(144, 112))
		var crop := frame.get_region(region)
		crop.resize(576, 448, Image.INTERPOLATE_NEAREST)
		if comparison:
			crops.append(crop)
		else:
			walk_crops.append(crop)
		print("CROP: ", filename, " foot=", foot, " rect=", region, " camera_zoom=", camera.zoom)

func _comparison() -> void:
	check(crops.size() == 3, "three actual main GPU crops available")
	if crops.size() != 3:
		return
	var canvas := SubViewport.new()
	canvas.size = Vector2i(1728, 512)
	canvas.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	canvas.transparent_bg = false
	root.add_child(canvas)
	var labels := ["裂隙主武器 · 正式PNG", "手枪双手 · K-9", "手雷单手 · 已修正"]
	for i in 3:
		var background := ColorRect.new()
		background.color = Color("10202b")
		background.position = Vector2(i * 576, 0)
		background.size = Vector2(576, 64)
		canvas.add_child(background)
		var text := Label.new()
		text.text = labels[i]
		text.position = Vector2(i * 576 + 24, 12)
		text.add_theme_font_size_override("font_size", 28)
		canvas.add_child(text)
		var picture := TextureRect.new()
		picture.texture = ImageTexture.create_from_image(crops[i])
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.position = Vector2(i * 576, 64)
		picture.size = Vector2(576, 448)
		canvas.add_child(picture)
	await _frames(3)
	await RenderingServer.frame_post_draw
	check(canvas.get_texture().get_image().save_png(output.path_join("grip-comparison.png")) == OK, "labeled nearest-neighbor 4x grip comparison")
	canvas.queue_free()

func _check_rifle_draw(label: String) -> void:
	await RenderingServer.frame_post_draw
	var frame: Image = root.get_texture().get_image()
	var camera: Camera2D = game.player.get_node("Camera2D")
	# Silver barrel patch lies outside the body and hands in all four directions.
	var world: Vector2 = weapon.to_global(weapon.get_draw_transform() * Vector2(17.5, -0.5))
	var screen: Vector2 = (world - camera.get_screen_center_position()) * Vector2(1280.0 / 960.0, 720.0 / 540.0) + Vector2(frame.get_size()) / 2.0
	var found := false
	for y in range(-1, 2):
		for x in range(-1, 2):
			var point := Vector2i(screen.round()) + Vector2i(x, y)
			if frame.get_pixelv(point).is_equal_approx(weapon.config.weapon_texture.get_image().get_pixel(25, 6)):
				found = true
	check(found, label + " GPU barrel actually rendered at raised shoulder transform")

func _muzzle_shots(pack_only: bool) -> void:
	check(weapon.equip_weapon("ar08"), "future primary selected for physical muzzle shots")
	game.player.global_position = Vector2(544, 480)
	var muzzle_crops := []
	for i in 4:
		weapon.tick(0.2)
		_aim(Vector2.RIGHT.rotated(i * PI / 2.0))
		check(weapon.try_shoot(), "muzzle shot %d succeeds" % i)
		var bullet: Node2D = get_nodes_in_group("projectiles").back()
		bullet.set_physics_process(false)
		visual._process(0.0)
		var muzzle: Vector2 = weapon.get_muzzle_global_position()
		check(not bullet.consumed and bullet.global_position.distance_to(muzzle) < 0.001, "shot %d physically spawns at actual post-recoil muzzle" % i)
		check(bullet.draw_offset == Vector2.ZERO and bullet.get_visible_trail_length() == 0.0, "shot %d has no foot-height offset or pre-muzzle trail" % i)
		check(muzzle.distance_to(game.player.global_position) > 0.001, "shot %d origin is the drawn muzzle rather than actor foot" % i)
		print("MUZZLE: direction=", i, " actual=", muzzle, " bullet=", bullet.global_position, " feet=", game.player.global_position, " offset=", bullet.draw_offset)
		if not pack_only:
			await _capture("10-muzzle-shot-%d.png" % i)
		bullet._physics_process(1.0 / 90.0)
		check(bullet.global_position.distance_to(muzzle + bullet.direction * 10.0) < 0.001 and is_equal_approx(bullet.get_visible_trail_length(), 10.0), "shot %d trail grows only along distance travelled from muzzle" % i)
		if not pack_only:
			await _capture("11-muzzle-travel-%d.png" % i)
			var frame: Image = root.get_texture().get_image()
			var camera: Camera2D = game.player.get_node("Camera2D")
			var foot: Vector2 = (game.player.global_position - camera.get_screen_center_position()) * Vector2(1280.0 / 960.0, 720.0 / 540.0) + Vector2(frame.get_size()) / 2.0
			var crop := frame.get_region(Rect2i(Vector2i(foot.round()) + Vector2i(-48, -56), Vector2i(96, 72)))
			crop.resize(384, 288, Image.INTERPOLATE_NEAREST)
			muzzle_crops.append(crop)
		bullet.queue_free()
		await _frames(2)
	if not pack_only:
		await _save_grid(muzzle_crops, ["枪口起射 · 向右", "枪口起射 · 向下", "枪口起射 · 向左", "枪口起射 · 向上"], 2, Vector2i(384, 320), "muzzle-origin-comparison.png")

func _save_grid(images: Array, labels: Array, columns: int, cell: Vector2i, filename: String) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(columns * cell.x, ceili(float(images.size()) / columns) * cell.y)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for i in images.size():
		var origin := Vector2((i % columns) * cell.x, floori(float(i) / columns) * cell.y)
		var background := ColorRect.new()
		background.color = Color("10202b")
		background.position = origin
		background.size = Vector2(cell)
		viewport.add_child(background)
		var label := Label.new()
		label.text = labels[i]
		label.position = origin + Vector2(12, 5)
		label.add_theme_font_size_override("font_size", 21)
		viewport.add_child(label)
		var picture := TextureRect.new()
		picture.texture = ImageTexture.create_from_image(images[i])
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.position = origin + Vector2(0, 32)
		picture.size = Vector2(cell.x, cell.y - 32)
		viewport.add_child(picture)
	await _frames(2)
	await RenderingServer.frame_post_draw
	check(viewport.get_texture().get_image().save_png(output.path_join(filename)) == OK, "saved actual texture/pose grid " + filename)
	viewport.queue_free()

func _singlehand_sheet() -> void:
	check(weapon.equip_weapon("grenade"), "one-hand angle evidence selects real grenade")
	weapon.tick(0.2)
	game.player.global_position = Vector2(544, 480)
	visual.set_process(false)
	for moving in [false, true]:
		var images := []
		var labels := []
		for i in 32:
			weapon.rotation = i * TAU / 32.0
			# Refresh the production controller's front/back weapon ordering first.
			visual._process(0.0)
			actor.set_motion(Vector2.RIGHT * 170.0 if moving else Vector2.ZERO)
			actor.advance(0.137)
			pose.update_pose()
			await _frames(2)
			_grips("single-hand %s angle %d" % [moving, i])
			await RenderingServer.frame_post_draw
			var frame: Image = root.get_texture().get_image()
			var camera: Camera2D = game.player.get_node("Camera2D")
			var foot: Vector2 = (game.player.global_position - camera.get_screen_center_position()) * Vector2(1280.0 / 960.0, 720.0 / 540.0) + Vector2(frame.get_size()) / 2.0
			var crop := frame.get_region(Rect2i(Vector2i(foot.round()) + Vector2i(-36, -52), Vector2i(72, 64)))
			crop.resize(288, 256, Image.INTERPOLATE_NEAREST)
			images.append(crop)
			labels.append(("步态 " if moving else "静止 ") + str(snappedf(i * 360.0 / 32.0, 0.1)) + "°")
			if images.size() == 16:
				await _save_grid(images, labels, 4, Vector2i(288, 288), "singlehand-%s-page-%d.png" % ["walk" if moving else "idle", i / 16])
				images.clear()
				labels.clear()
	actor.set_motion(Vector2.ZERO)
	visual.set_process(true)
	visual._process(0.0)

func _primary_art_proof() -> void:
	var texture: Texture2D = load("res://art/weapons/ar08-rift-rifle.png")
	var image := texture.get_image().get_region(Rect2i(4, 4, 24, 9))
	image.resize(576, 216, Image.INTERPOLATE_NEAREST)
	var panel := Image.create(576, 448, false, Image.FORMAT_RGBA8)
	panel.fill(Color("263842"))
	panel.blit_rect(image, Rect2i(0, 0, 576, 216), Vector2i(0, 116))
	await _save_grid([panel, crops[0]], ["正式PNG · 24×9原生像素", "正式游戏 · 使用同一张PNG"], 2, Vector2i(576, 480), "primary-art-and-game.png")

func _moving_reload(pack_only: bool) -> void:
	check(weapon.equip_weapon("ar08", "rifle"), "moving reload selects rifle")
	weapon.tick(0.2)
	game.player.global_position = Vector2(176, 480)
	game.player.velocity = Vector2.ZERO
	game.player.set_physics_process(true)
	weapon.state.ammo = 25
	check(weapon.state.start_reload(), "real rifle starts reload before movement")
	var boot_signatures := {}
	var previous_remaining: float = weapon.state.reload_remaining
	Input.action_press("move_right")
	for i in 6:
		await _frames(8)
		_aim(Vector2.RIGHT)
		check(game.player.get_real_velocity().x > 100, "walk reload %d actual physics movement" % i)
		check(weapon.state.reloading and actor.get_state() == "reload", "walk reload %d upper action remains reload" % i)
		check(weapon.state.reload_remaining < previous_remaining, "walk reload %d authoritative reload clock advances" % i)
		previous_remaining = weapon.state.reload_remaining
		var boots: PackedByteArray = pose.get_composed_image().get_region(Rect2i(0, 34, 48, 14)).get_data()
		boot_signatures[boots.hex_encode()] = true
		print("WALK RELOAD: sample=", i, " position=", game.player.position, " velocity=", game.player.get_real_velocity(), " leg=", actor.get_locomotion_frame(), " reload_remaining=", weapon.state.reload_remaining)
		if not pack_only:
			await _capture("09-walk-reload-%d.png" % i, false, true)
	Input.action_release("move_right")
	await _frames(2)
	check(game.player.get_real_velocity().is_zero_approx() and not actor.is_locomoting(), "stopping during reload stops lower-body cycle")
	check(boot_signatures.size() >= 3, "actual moving reload contains at least three distinct composed boot images")
	var paused_phase: float = actor.get_locomotion_phase()
	var paused_reload: float = weapon.state.reload_remaining
	paused = true
	await _frames(3)
	check(actor.get_locomotion_phase() == paused_phase and weapon.state.reload_remaining == paused_reload, "pause freezes both clocks")
	paused = false
	game.player.set_physics_process(false)
	game.player.velocity = Vector2.ZERO
	weapon.tick(2.0)
	visual._process(0.0)

func _walk_comparison() -> void:
	check(walk_crops.size() == 6, "six actual moving-reload GPU crops available")
	if walk_crops.size() != 6:
		return
	var canvas := SubViewport.new()
	canvas.size = Vector2i(1728, 1024)
	canvas.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(canvas)
	for i in 6:
		var origin := Vector2((i % 3) * 576, (i / 3) * 512)
		var background := ColorRect.new()
		background.color = Color("10202b")
		background.position = origin
		background.size = Vector2(576, 64)
		canvas.add_child(background)
		var label := Label.new()
		label.text = "移动换弹 · 连续第%d帧" % (i + 1)
		label.position = origin + Vector2(24, 12)
		label.add_theme_font_size_override("font_size", 27)
		canvas.add_child(label)
		var picture := TextureRect.new()
		picture.texture = ImageTexture.create_from_image(walk_crops[i])
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.position = origin + Vector2(0, 64)
		picture.size = Vector2(576, 448)
		canvas.add_child(picture)
	await _frames(3)
	await RenderingServer.frame_post_draw
	check(canvas.get_texture().get_image().save_png(output.path_join("moving-reload-comparison.png")) == OK, "saved aligned six-frame moving-reload comparison")
	canvas.queue_free()

func _run() -> void:
	var pack_only := "--verify-pack" in OS.get_cmdline_user_args()
	output = ProjectSettings.globalize_path("res://reports/muzzle-rifle/gpu")
	if not pack_only:
		check(DirAccess.make_dir_recursive_absolute(output) == OK, "evidence directory")
	for path: String in ["res://art/protagonist/holding/torso.png", "res://art/weapons/ar08-rift-rifle.png", "res://resources/weapons/ar08_rift_rifle.tres", "res://art/weapons/k9-pulse-pistol.png", "res://art/weapons/grenade-held.png", "res://resources/weapons/held_grenade.tres"]:
		check(ResourceLoader.exists(path) and load(path) != null, "pack resource " + path)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.gui_disable_input = true
	game.set_process_unhandled_input(false)
	game.player.set_physics_process(false)
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	await _frames(3)
	check(game.scene_file_path == "res://scenes/main.tscn", "actual main.tscn")
	check(get_nodes_in_group("enemies").size() == 6, "six original enemies")
	check(get_nodes_in_group("world").size() == 11, "original eleven world bodies")
	visual = game.player.get_node("VisualController")
	pose = visual.get("hold_pose")
	actor = visual.get("animation")
	weapon = game.player.weapon
	check(pose != null and actor.is_configured(), "actual configured hold and animation components")
	if pose == null:
		quit(1)
		return
	game.player.global_position = Vector2(544, 480)
	await _frames(3)
	var rifle_ammo: int = weapon.state.ammo
	var keys: Array[String] = []
	for mode: Array in [["ar08", "rifle", "01-rifle-right.png"], ["k9", "pistol", "02-pistol-right.png"], ["grenade", "one_handed", "03-grenade-right.png"]]:
		check(weapon.equip_weapon(mode[0], mode[1]), "equip " + mode[1])
		weapon.tick(0.2)
		_aim(Vector2.RIGHT)
		await _frames(3)
		_grips(mode[1])
		keys.append(pose.get_composition_key())
		check(weapon.get_visual_scale() == (0.65 if mode[0] == "k9" else 1.0), "actual selected visual scale " + mode[0])
		if mode[0] == "ar08":
			check(weapon.config.weapon_texture.resource_path == "res://art/weapons/ar08-rift-rifle.png", "actual primary uses delivered future PNG")
		if not pack_only:
			await _capture(mode[2], true)
	check(keys[0] != keys[1] and keys[1] != keys[2], "three distinct real compositions")
	var prop_ammo: int = weapon.state.ammo
	var projectiles := get_nodes_in_group("projectiles").size()
	check(not weapon.try_shoot() and not weapon.state.start_reload() and weapon.state.ammo == prop_ammo and get_nodes_in_group("projectiles").size() == projectiles, "held grenade never fires bullets or reloads")
	check(not weapon.equip_weapon("k9", "one_handed"), "pistol cannot enter single-hand utility profile")
	check(weapon.equip_weapon("ar08", "rifle"), "rifle shoulder direction evidence")
	var rifle_angles := [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
	for i in rifle_angles.size():
		_aim(rifle_angles[i])
		await _frames(2)
		_grips("rifle angle " + str(i))
		var grips: Dictionary = weapon.get_grip_points()
		var offset: Vector2 = weapon.get_visual_offset()
		var actor_offset: Vector2 = offset.rotated(weapon.rotation)
		var stock: Vector2 = game.player.to_local(weapon.to_global(Vector2(-0.5, 0) * weapon.get_visual_scale() + offset - Vector2(weapon.recoil, 0)))
		check(actor_offset.distance_to(Vector2(0, -9)) < 0.01, "rifle actor-space lift stable angle " + str(i))
		check(absf(stock.y + 17) <= 0.51, "rifle stock at shoulder y angle " + str(i))
		print("SHOULDER: direction=", rifle_angles[i], " actor_offset=", actor_offset, " stock_center=", stock, " weapon_node=", weapon.position)
		if not pack_only:
			await _check_rifle_draw("rifle angle " + str(i))
			await _capture("03-rifle-angle-%d.png" % i)
	check(weapon.equip_weapon("k9", "pistol"), "select K9 for firing")
	weapon.tick(0.2)
	_aim(Vector2.RIGHT)
	var pistol_ammo: int = weapon.state.ammo
	check(weapon.try_shoot(), "actual K9 shot")
	visual._process(0.0)
	check(weapon.state.ammo == pistol_ammo - 1 and weapon.recoil > 0, "K9 actual ammo and recoil")
	_grips("K9 recoil")
	if not pack_only:
		await _capture("04-k9-shot.png")
	weapon.tick(0.3)
	check(weapon.state.start_reload(), "actual K9 reload")
	weapon.tick(0.4)
	visual._process(0.0)
	check(weapon.state.reloading and actor.get_state() == "reload", "actual reload animation")
	_grips("K9 reload")
	if not pack_only:
		await _capture("05-k9-reload.png")
	weapon.tick(1.0)
	check(weapon.equip_weapon("ar08", "rifle"), "return to rifle")
	check(weapon.state.ammo == rifle_ammo, "rifle ammo independent from pistol")
	check(weapon.equip_weapon("k9", "pistol"), "return to two-handed K9")
	check(weapon.state.ammo == pistol_ammo and weapon.state.reserve == 59, "K9 ammo survives equipment switching and completed reload")
	check(weapon.equip_weapon("grenade", "one_handed"), "select single-handed utility prop")
	var angles := [Vector2.UP, Vector2.DOWN, Vector2(-1, -1).normalized()]
	for i in angles.size():
		_aim(angles[i])
		await _frames(2)
		_grips("angle " + str(i))
		if not pack_only:
			await _capture("06-angle-%d.png" % i)
	await _muzzle_shots(pack_only)
	await _moving_reload(pack_only)
	if not pack_only:
		await _singlehand_sheet()
		await _primary_art_proof()
	game.player.global_position = Vector2(416, 246)
	load("res://scripts/visual/depth.gd").apply(game.player, 246.0)
	_aim(Vector2.UP)
	await _frames(40)
	check(game.arena.cargo_visuals[0].occlusion_alpha < 0.5 and game.player.get_node("OcclusionOutline").visible, "box occlusion and real pose outline")
	if not pack_only:
		await _capture("07-box-outline.png")
	game.player.global_position = Vector2(544, 480)
	game.player.take_damage(10000.0)
	await _frames(70)
	check(game.status == "dead" and not weapon.visible and not pose.is_holding(), "actual death disables gun and holding pose")
	check(not weapon.equip_weapon("ar08", "rifle"), "death cannot re-equip")
	game.hud.hide()
	if not pack_only:
		await _capture("08-death.png")
	game.hud.show()
	if not pack_only:
		await _comparison()
		await _walk_comparison()
	game.queue_free()
	await _frames(2)
	print("MUZZLE RIFLE GPU: %d checks, %d failures; actual muzzle, texture, and one-hand angles" % [checks, failures])
	quit(0 if failures == 0 else 1)
