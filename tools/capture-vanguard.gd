extends SceneTree
## Every picture is a crop of the production main viewport, never a source-art mockup.
const OUTPUT := "res://reports/vanguard/gpu"
const FACES := ["south", "north", "west", "east"]
const FACE_LABELS := ["向下", "向上", "向左", "向右"]
const DIRECTIONS := [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]
const WEAPONS := ["ar08", "k9", "grenade"]
const WEAPON_LABELS := ["裂隙步枪", "脉冲手枪", "单手手雷"]
var game: Node
var visual: Node
var animation: Node
var pose: Node
var weapon: Node2D
var armor: Node
var checks := 0
var failures := 0
var pack_only := false
var output := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func frames(count: int = 2) -> void:
	for index in count:
		await process_frame

func start_game(id: String) -> bool:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.gui_disable_input = true
	game.set_process(false)
	game.set_process_unhandled_input(false)
	game.player.set_physics_process(false)
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	visual = game.player.get_node("VisualController")
	visual.set_process(false)
	animation = visual.animation
	pose = visual.hold_pose
	weapon = game.player.weapon
	armor = visual.armor_equipment
	game.player.global_position = Vector2(544,480)
	check(armor.list_armor_ids().has("vanguard"), "production inventory includes the trial armor")
	var equipped: bool = armor.equip_armor(id)
	check(equipped and armor.get_armor_id() == id, "production equipment equips " + id)
	check(visual.set_display_scale(1.0), "comparison uses unchanged default body size")
	visual._process(0.0)
	await frames(3)
	return equipped

func release_game() -> void:
	game.queue_free()
	await frames(3)
	check(get_nodes_in_group("player").is_empty() and get_nodes_in_group("projectiles").is_empty(), "release production scene cleanly")

func select(face: int, id: String, moving: bool = false, phase: int = 0) -> void:
	check(weapon.equip_weapon(id), "select " + id)
	weapon.tick(0.2)
	weapon.recoil = 0.0
	weapon.flash = 0.0
	animation.reset_animation()
	animation.set_motion(DIRECTIONS[face] * 170.0)
	if moving:
		animation.advance((float(phase) + 0.25) * 0.125)
	else:
		animation.set_motion(Vector2.ZERO)
	weapon.aim_at(game.player.global_position + DIRECTIONS[face] * 180.0)
	weapon.show_behind_parent = sin(weapon.rotation) < -0.01
	pose.update_pose()
	game.hud._process(0.0)

func reference_image() -> Image:
	var frame: AtlasTexture
	if animation.get_state() in ["hit", "dash", "death"]:
		frame = animation.sprite.sprite_frames.get_frame_texture(animation.sprite.animation, animation.sprite.frame)
	else:
		frame = animation.get_locomotion_texture()
	return frame.atlas.get_image().get_region(Rect2i(frame.region))

func validate_pose(label: String) -> void:
	var hands: Dictionary = pose.get_hand_positions()
	check(pose.is_holding() and hands.has("primary"), label + " has actual held pose")
	if not hands.has("primary"):
		return
	var grips: Dictionary = weapon.get_grip_points()
	check(hands.primary.distance_to(game.player.to_local(weapon.to_global(grips.primary))) < 0.001, label + " actual primary glove meets item grip")
	if weapon.get_grip_profile() == "one_handed":
		check(pose.get_composed_image().get_data() == reference_image().get_data(), label + " prop preserves full equipped source frame")
		check(pose.get_arm_points().is_empty() and pose.hand_overlay.get_overlay_hand_positions().is_empty(), label + " prop adds no rebuilt arm or second hand")
	else:
		check(hands.support.distance_to(game.player.to_local(weapon.to_global(grips.support))) < 0.001, label + " actual support glove meets firearm grip")
		check(pose.hand_overlay.get_overlay_hand_positions().size() == 2, label + " firearm retains both gloves")

func capture(full_filename: String = "") -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.get_size() == Vector2i(1280,720), "actual main viewport is 1280 by 720")
	if not full_filename.is_empty():
		check(image.save_png(output.path_join(full_filename)) == OK, "save full production scene " + full_filename)
	var camera: Camera2D = game.player.get_node("Camera2D")
	var viewport_scale := Vector2(image.get_size()) / Vector2(960,540)
	var foot: Vector2 = (game.player.global_position - camera.get_screen_center_position()) * viewport_scale + Vector2(image.get_size()) * 0.5
	var crop := image.get_region(Rect2i(Vector2i(foot.round()) + Vector2i(-48,-64), Vector2i(96,80)))
	crop.resize(384,320,Image.INTERPOLATE_NEAREST)
	return crop

func save_grid(images: Array[Image], labels: Array[String], filename: String, columns: int = 4) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(columns * 384, ceili(float(images.size()) / columns) * 374 + 36)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var title := Label.new()
	title.text = "正式游戏 1280×720 实拍裁剪 ×4 · 默认体型 100%"
	title.position = Vector2(12,6)
	title.add_theme_font_size_override("font_size",19)
	viewport.add_child(title)
	for index in images.size():
		var origin := Vector2((index % columns) * 384, floori(float(index) / columns) * 374 + 36)
		var background := ColorRect.new()
		background.color = Color("10202b")
		background.position = origin
		background.size = Vector2(384,374)
		viewport.add_child(background)
		var label := Label.new()
		label.text = labels[index]
		label.position = origin + Vector2(10,5)
		label.add_theme_font_size_override("font_size",18)
		viewport.add_child(label)
		var picture := TextureRect.new()
		picture.texture = ImageTexture.create_from_image(images[index])
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.position = origin + Vector2(0,54)
		picture.size = Vector2(384,320)
		viewport.add_child(picture)
	await frames()
	await RenderingServer.frame_post_draw
	check(viewport.get_texture().get_image().save_png(output.path_join(filename)) == OK, "save actual-scene comparison " + filename)
	viewport.queue_free()

func record_actions(id: String) -> void:
	var images: Array[Image] = []
	var labels: Array[String] = []
	var step_frames := {}
	for phase in 4:
		select(3,"grenade",true,phase)
		step_frames[animation.get_locomotion_frame()] = true
		validate_pose(id + " walking phase " + str(phase))
		if not pack_only:
			images.append(await capture())
			labels.append(armor.get_display_name() + " · 向右行走 " + str(phase + 1))
	check(step_frames.size() == 4, id + " walk evidence includes four different actual frames")
	for face in 4:
		select(face,"grenade")
		game.player.take_damage(1.0)
		check(animation.get_state() == "hit", id + " real damage selects hit animation")
		pose.update_pose()
		validate_pose(id + " real hit " + FACES[face])
		if not pack_only:
			images.append(await capture())
			labels.append(armor.get_display_name() + " · 真实受击 " + FACE_LABELS[face])
	select(0,"grenade")
	var worn_frames: SpriteFrames = animation.sprite.sprite_frames
	game.player.take_damage(10000.0)
	check(animation.get_state() == "death" and not pose.is_holding() and not weapon.visible, id + " real death clears held equipment")
	check(animation.sprite.sprite_frames == worn_frames and armor.get_armor_id() == id, id + " death retains equipped animation resources")
	if not pack_only:
		await capture(id + "-death-full.png")
		# The full screenshot above retains the production result UI. Only the
		# following cropped fall sequence hides it so the character can be seen.
		game.hud.visible = false
	for phase in 4:
		animation.seek_normalized((float(phase) + 0.25) / 4.0)
		pose.update_pose()
		check(animation.sprite.frame == phase, id + " death evidence samples actual frame " + str(phase))
		if not pack_only:
			images.append(await capture())
			labels.append(armor.get_display_name() + " · 倒地 " + str(phase + 1) + "\n裁剪隐藏结算面板")
	if not pack_only:
		await save_grid(images,labels,id + "-actions.png")

func record_muzzles(id: String) -> void:
	var images: Array[Image] = []
	var labels: Array[String] = []
	for index in 2:
		for face in 4:
			select(face,WEAPONS[index])
			weapon.refill_energy()
			weapon.state.cooldown = 0.0
			check(weapon.try_shoot(), id + " real firearm fires " + WEAPONS[index] + FACES[face])
			var bullets: Array[Node] = get_nodes_in_group("projectiles")
			check(not bullets.is_empty(), id + " actual shot creates projectile")
			if bullets.is_empty():
				continue
			var bullet: Node2D = bullets.back()
			bullet.set_physics_process(false)
			check(bullet.global_position.distance_to(weapon.get_muzzle_global_position()) < 0.001 and bullet.draw_offset == Vector2.ZERO, id + " projectile starts at actual drawn muzzle")
			bullet._physics_process(0.004)
			pose.update_pose()
			validate_pose(id + " firing " + WEAPONS[index] + FACES[face])
			if not pack_only:
				images.append(await capture())
				labels.append(armor.get_display_name() + " · " + WEAPON_LABELS[index] + " " + FACE_LABELS[face] + "\n真实开火 4ms · 枪口与短曳光")
			bullet.free()
	if not pack_only:
		await save_grid(images,labels,id + "-muzzles.png")

func run() -> void:
	pack_only = "--verify-pack" in OS.get_cmdline_user_args()
	output = ProjectSettings.globalize_path(OUTPUT)
	if not pack_only:
		check(DirAccess.make_dir_recursive_absolute(output) == OK, "create actual-scene screenshot directory")
	var comparison: Array[Image] = []
	var comparison_labels: Array[String] = []
	var bodies: Array[PackedByteArray] = []
	var falls: Array[PackedByteArray] = []
	for id: String in ["scout", "vanguard"]:
		if not await start_game(id):
			await release_game()
			break
		var label: Label = game.hud.find_child("ArmorText",true,false)
		game.hud._process(0.0)
		check(label != null and label.text.contains(armor.get_display_name()), "real HUD names equipped armor " + id)
		var images: Array[Image] = []
		var labels: Array[String] = []
		for index in 3:
			for face in 4:
				select(face,WEAPONS[index])
				validate_pose(id + " " + WEAPONS[index] + " " + FACES[face])
				if index == 0 and face == 0:
					bodies.append(pose.get_composed_image().get_data())
				if not pack_only:
					var picture := await capture(id + "-main.png" if index == 0 and face == 3 else "")
					images.append(picture)
					labels.append(armor.get_display_name() + " · " + WEAPON_LABELS[index] + " " + FACE_LABELS[face])
					if index == 0:
						comparison.append(picture)
						comparison_labels.append(armor.get_display_name() + " · " + FACE_LABELS[face])
		if not pack_only:
			await save_grid(images,labels,id + "-equipment.png")
		await record_muzzles(id)
		await record_actions(id)
		falls.append(reference_image().get_data())
		await release_game()
	check(bodies.size() == 2 and bodies[0] != bodies[1], "trial armor changes actual composed character pixels")
	check(falls.size() == 2 and falls[0] != falls[1], "trial armor changes actual final falling frame")
	if not pack_only and not comparison.is_empty():
		await save_grid(comparison,comparison_labels,"scout-vanguard-comparison.png")
	print("VANGUARD GPU: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
