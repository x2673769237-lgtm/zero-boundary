extends SceneTree
## Evidence from the production main scene and its actual equipment components.
const FACES := ["south", "north", "west", "east"]
const FACE_LABELS := ["向下", "向上", "向左", "向右"]
const DIRECTIONS := [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]
const WEAPONS := ["ar08", "k9", "grenade"]
const WEAPON_LABELS := ["裂隙步枪", "双手手枪", "原动作持物"]
var game: Node
var visual: Node
var animation: Node
var pose: Node
var weapon: Node
var armor: Node
var checks := 0
var failures := 0
var output := ""
var pack_only := false

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)
	else:
		print("PASS: " + label)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func _start_game() -> bool:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	root.gui_disable_input = true
	game.set_process_unhandled_input(false)
	game.player.set_physics_process(false)
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	visual = game.player.get_node("VisualController")
	visual.set_process(false)
	animation = visual.animation
	pose = visual.hold_pose
	weapon = game.player.weapon
	armor = visual.get("armor_equipment")
	game.player.global_position = Vector2(544,480)
	await _frames(3)
	check(get_nodes_in_group("enemies").size() == 6 and get_nodes_in_group("world").size() == 11,"actual main retains six enemies and eleven world bodies")
	check(is_instance_valid(armor),"production visual owns armor equipment")
	return is_instance_valid(armor)

func _release_game() -> void:
	game.queue_free()
	await _frames(3)
	check(get_nodes_in_group("player").is_empty() and get_nodes_in_group("projectiles").is_empty(),"released actual scene has no player/projectile leftovers")

func _select(face: int, id: String, moving: bool = false) -> void:
	weapon.state.cancel_reload()
	check(weapon.equip_weapon(id),"equip " + id)
	weapon.tick(0.2)
	weapon.recoil = 0.0
	weapon.flash = 0.0
	animation.reset_animation()
	animation.set_motion(DIRECTIONS[face] * 170)
	if moving:
		animation.advance(0.125)
	else:
		animation.set_motion(Vector2.ZERO)
	weapon.aim_at(game.player.global_position + DIRECTIONS[face] * 180)
	# Match production depth ownership while leaving frame sampling deterministic.
	weapon.show_behind_parent = sin(weapon.rotation) < -0.01
	pose.update_pose()

func _reference_image() -> Image:
	var frame: AtlasTexture
	if animation.get_state() in ["hit","dash","death"]:
		frame = animation.sprite.sprite_frames.get_frame_texture(animation.sprite.animation,animation.sprite.frame)
	else:
		frame = animation.get_locomotion_texture()
	return frame.atlas.get_image().get_region(Rect2i(frame.region))

func _validate_pose(label: String) -> void:
	var hands: Dictionary = pose.get_hand_positions()
	check(pose.is_holding() and hands.has("primary"),label + " current pose has a primary hand")
	if not hands.has("primary"):
		return
	var points: Dictionary = weapon.get_grip_points()
	var primary: Vector2 = game.player.to_local(weapon.to_global(points.primary))
	check(primary.distance_to(hands.primary) < 0.001,label + " primary stays on weapon/item grip")
	if weapon.get_grip_profile() == "one_handed":
		check(pose.get_composed_image().get_data() == _reference_image().get_data(),label + " full original animation uses current armor atlas without rebuilding arms")
		check(pose.hand_overlay.get_overlay_hand_positions().is_empty(),label + " original item adds no gloves")
		var before: Transform2D = weapon.global_transform * weapon.get_draw_transform()
		weapon.rotation += 1.3
		pose.update_pose()
		check((weapon.global_transform * weapon.get_draw_transform()).is_equal_approx(before),label + " mouse aim cannot orbit original item")
	elif not weapon.state.reloading:
		var support: Vector2 = game.player.to_local(weapon.to_global(points.support))
		check(support.distance_to(hands.support) < 0.001,label + " firearm support stays on configured grip")
		check(pose.hand_overlay.get_overlay_hand_positions().size() == 2,label + " two-hand firearm overlay remains")

func _capture(full_filename: String = "") -> Image:
	await RenderingServer.frame_post_draw
	var frame: Image = root.get_texture().get_image()
	check(frame.get_size() == Vector2i(1280,720),"capture uses actual 1280x720 main viewport")
	if not full_filename.is_empty():
		check(frame.save_png(output.path_join(full_filename)) == OK,"saved full scene " + full_filename)
	var camera: Camera2D = game.player.get_node("Camera2D")
	var foot: Vector2 = (game.player.global_position - camera.get_screen_center_position()) * Vector2(1280.0/960.0,720.0/540.0) + Vector2(frame.get_size()) / 2.0
	var crop := frame.get_region(Rect2i(Vector2i(foot.round())+Vector2i(-36,-52),Vector2i(72,64)))
	crop.resize(288,256,Image.INTERPOLATE_NEAREST)
	return crop

func _save_grid(images: Array, labels: Array, columns: int, filename: String) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(columns*288,ceili(float(images.size())/columns)*288)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for i in images.size():
		var origin := Vector2((i%columns)*288,floori(float(i)/columns)*288)
		var background := ColorRect.new()
		background.color = Color("10202b")
		background.position = origin
		background.size = Vector2(288,288)
		viewport.add_child(background)
		var label := Label.new()
		label.text = labels[i]
		label.position = origin+Vector2(10,6)
		label.add_theme_font_size_override("font_size",18)
		viewport.add_child(label)
		var picture := TextureRect.new()
		picture.texture = ImageTexture.create_from_image(images[i])
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.position = origin+Vector2(0,32)
		picture.size = Vector2(288,256)
		viewport.add_child(picture)
	await _frames(2)
	await RenderingServer.frame_post_draw
	check(viewport.get_texture().get_image().save_png(output.path_join(filename)) == OK,"saved " + filename)
	viewport.queue_free()

func _hud_has_armor_name() -> bool:
	var pending: Array[Node] = [game]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		if node is Label and node.text.contains(armor.get_display_name()):
			return true
		for child in node.get_children():
			pending.append(child)
	return false

func _reload_evidence(id: String) -> void:
	_select(3,"ar08",true)
	weapon.state.ammo = 0
	check(weapon.state.start_reload(),id + " production rifle starts reload")
	animation.play_action("reload","east",true)
	var images := []
	var labels := []
	var steps := {}
	for index in 8:
		var progress := float(index)/7.0
		weapon.state.reload_remaining = weapon.state.reload_total*(1.0-progress)
		animation.set_motion(Vector2.RIGHT*170)
		animation.advance(0.125)
		animation.seek_normalized(progress)
		pose.update_pose()
		steps[animation.get_locomotion_frame()] = true
		_validate_pose(id + " moving reload " + str(index))
		check(armor.get_armor_id() == id,id + " moving reload preserves equipment")
		if not pack_only:
			images.append(await _capture())
			labels.append(armor.get_display_name()+" · 装弹 "+str(index+1))
	check(steps.size() == 4,id + " reload keeps all four walk frames")
	weapon.state.cancel_reload()
	if not pack_only:
		await _save_grid(images,labels,4,id+"-moving-reload.png")

func _run() -> void:
	pack_only = "--verify-pack" in OS.get_cmdline_user_args()
	output = ProjectSettings.globalize_path("res://reports/modular-armor/gpu")
	if not pack_only:
		check(DirAccess.make_dir_recursive_absolute(output) == OK,"GPU output directory")
	for path in ["res://resources/armor/scout_armor.tres","res://resources/armor/urban_armor.tres"]:
		check(ResourceLoader.exists(path),"armor resource exists in project/PCK " + path)
	check(FileAccess.file_exists("res://resources/animation/original_hand_sockets.json"),"original item sockets remain packed")
	var armor_samples := []
	var death_pixels := []
	var death_samples := []
	var death_labels := []
	for id in ["scout","urban"]:
		if not await _start_game():
			await _release_game()
			break
		check(armor.equip_armor(id),"equip " + id + " from production resource")
		check(armor.get_armor_id() == id and armor.get_appearance().is_valid(),"equipped appearance is valid " + id)
		await _frames(2)
		check(_hud_has_armor_name(),"actual HUD displays " + armor.get_display_name())
		var images := []
		var labels := []
		for index in 3:
			for face in 4:
				_select(face,WEAPONS[index])
				_validate_pose(id + " " + WEAPONS[index] + " " + FACES[face])
				if index == 0 and face == 0:
					armor_samples.append(pose.get_composed_image().get_data())
				if not pack_only:
					images.append(await _capture(id+"-main.png" if index == 0 and face == 0 else ""))
					labels.append(armor.get_display_name()+" · "+WEAPON_LABELS[index]+" "+FACE_LABELS[face])
		if not pack_only:
			await _save_grid(images,labels,4,id+"-equipment.png")
		await _reload_evidence(id)
		# Full original hit/dash poses must use the same equipped atlas as walking.
		_select(0,"grenade")
		for action in ["hit","dash"]:
			animation.reset_animation()
			animation.play_action(action,"south",true)
			pose.update_pose()
			_validate_pose(id + " original " + action)
		check(not weapon.try_shoot() and not weapon.state.start_reload(),id + " held prop remains noncombat")
		_select(3,"ar08")
		weapon.tick(2.0)
		weapon.state.ammo = 1
		check(weapon.try_shoot(),id + " rifle still fires")
		var bullet: Node2D = get_nodes_in_group("projectiles").back()
		bullet.set_physics_process(false)
		check(bullet.global_position.distance_to(weapon.get_muzzle_global_position()) < 0.001,id + " bullet still starts at true muzzle")
		bullet.queue_free()
		_select(0,"grenade")
		var worn_frames: SpriteFrames = animation.sprite.sprite_frames
		game.player.take_damage(10000)
		check(not pose.is_holding() and not weapon.visible,id + " death hides held objects")
		check(animation.sprite.sprite_frames == worn_frames and armor.get_armor_id() == id,id + " death retains current armor atlas")
		check(not armor.equip_armor("urban" if id == "scout" else "scout"),id + " dead actor cannot switch armor")
		animation.seek_normalized(0.75)
		pose.update_pose()
		death_pixels.append(_reference_image().get_data())
		# Hide only the result UI in this evidence harness so the authored fall is
		# visible; production death, cancellation and HUD behavior stay unchanged.
		if not pack_only:
			game.hud.visible = false
			death_samples.append(await _capture())
			death_labels.append(armor.get_display_name()+" · 倒地保持装甲")
		await _release_game()
	check(armor_samples.size() == 2 and armor_samples[0] != armor_samples[1],"two equipment resources produce distinct actual body pixels")
	check(death_pixels.size() == 2 and death_pixels[0] != death_pixels[1],"two armors retain distinct equipped colors in the original fall frame")
	if not pack_only and not death_samples.is_empty():
		await _save_grid(death_samples,death_labels,2,"armor-death.png")
	print("MODULAR ARMOR GPU: %d checks, %d failures"%[checks,failures])
	quit(0 if failures == 0 else 1)
