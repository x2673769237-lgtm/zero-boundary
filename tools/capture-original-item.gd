extends SceneTree
var game: Node
var visual: Node
var animation: Node
var pose: Node
var weapon: Node
var checks := 0
var failures := 0
var output := ""
const FACES := ["south", "north", "west", "east"]
const DIRECTIONS := [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]

func _initialize() -> void:
	call_deferred("_run")
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: " + label)
	else:
		print("PASS: " + label)
func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame
func _reference_frame() -> AtlasTexture:
	if animation.get_state() in ["hit", "dash"]:
		return animation.sprite.sprite_frames.get_frame_texture(animation.sprite.animation, animation.sprite.frame)
	return animation.get_locomotion_texture()
func _reference_image() -> Image:
	var frame := _reference_frame()
	return frame.atlas.get_image().get_region(Rect2i(frame.region))
func _select_frame(face: int, state: String, index: int = 0) -> void:
	animation.reset_animation()
	animation.set_motion(DIRECTIONS[face] * 170)
	if state == "walk":
		animation.advance(index / 8.0)
	else:
		animation.set_motion(Vector2.ZERO)
		if state in ["hit", "dash"]:
			animation.play_action(state, FACES[face], true)
	pose.update_pose()
func _assert_original(label: String) -> void:
	var original := _reference_image()
	var actual: Image = pose.get_composed_image()
	check(actual != null and actual.get_data() == original.get_data(), label + " body is pixel-identical to original full frame")
	var hands: Dictionary = pose.get_hand_positions()
	check(hands.has("primary"), label + " original hand socket available")
	if not hands.has("primary"):
		return
	var socket := Vector2i(hands.primary - animation.sprite.offset)
	check(Rect2i(0,0,48,48).has_point(socket) and original.get_pixelv(socket).a > 0.1, label + " socket lies on original glove pixels")
	var item_grip: Vector2 = game.player.to_local(weapon.to_global(weapon.get_draw_transform() * weapon.config.primary_grip))
	check(item_grip.distance_to(hands.primary) < 0.001, label + " current item attaches to original hand")
	var relative: Transform2D = game.player.global_transform.affine_inverse() * weapon.global_transform * weapon.get_draw_transform()
	check(relative.x.distance_to(Vector2.RIGHT) < 0.001 and relative.y.distance_to(Vector2.DOWN) < 0.001, label + " item stays upright in actor space")
	check(pose.hand_overlay.get_overlay_hand_positions().is_empty(), label + " adds no procedural hand overlay")
func _capture() -> Image:
	await RenderingServer.frame_post_draw
	var frame: Image = root.get_texture().get_image()
	var camera: Camera2D = game.player.get_node("Camera2D")
	var foot: Vector2 = (game.player.global_position - camera.get_screen_center_position()) * Vector2(1280.0/960.0,720.0/540.0) + Vector2(frame.get_size())/2.0
	var crop := frame.get_region(Rect2i(Vector2i(foot.round())+Vector2i(-36,-52),Vector2i(72,64)))
	crop.resize(288,256,Image.INTERPOLATE_NEAREST)
	return crop
func _original_panel() -> Image:
	var image := _reference_image()
	# Match the main viewport's 1280/960 scale and the capture's 4x zoom.
	image.resize(256,256,Image.INTERPOLATE_NEAREST)
	var panel := Image.create(288,256,false,Image.FORMAT_RGBA8)
	panel.fill(Color("263842"))
	panel.blend_rect(image,Rect2i(0,0,256,240),Vector2i(16,16))
	return panel
func _save_grid(images: Array, labels: Array, columns: int, filename: String) -> void:
	var viewport := SubViewport.new()
	viewport.size=Vector2i(columns*288,ceili(float(images.size())/columns)*288)
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for i in images.size():
		var origin := Vector2((i%columns)*288,floori(float(i)/columns)*288)
		var background := ColorRect.new()
		background.color=Color("10202b")
		background.position=origin
		background.size=Vector2(288,288)
		viewport.add_child(background)
		var label := Label.new()
		label.text=labels[i]
		label.position=origin+Vector2(12,4)
		label.add_theme_font_size_override("font_size",21)
		viewport.add_child(label)
		var picture := TextureRect.new()
		picture.texture=ImageTexture.create_from_image(images[i])
		picture.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		picture.position=origin+Vector2(0,32)
		picture.size=Vector2(288,256)
		viewport.add_child(picture)
	await _frames(2)
	await RenderingServer.frame_post_draw
	check(viewport.get_texture().get_image().save_png(output.path_join(filename))==OK,"saved "+filename)
	viewport.queue_free()
func _run() -> void:
	var pack_only := "--verify-pack" in OS.get_cmdline_user_args()
	output=ProjectSettings.globalize_path("res://reports/original-item/gpu")
	if not pack_only:
		check(DirAccess.make_dir_recursive_absolute(output)==OK,"GPU output directory")
	check(FileAccess.file_exists("res://resources/animation/original_hand_sockets.json"),"original hand metadata exists in project/PCK")
	game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	root.gui_disable_input=true
	game.set_process_unhandled_input(false)
	game.player.set_physics_process(false)
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	visual=game.player.get_node("VisualController")
	visual.set_process(false)
	animation=visual.animation
	pose=visual.hold_pose
	weapon=game.player.weapon
	game.player.global_position=Vector2(544,480)
	await _frames(3)
	check(get_nodes_in_group("enemies").size()==6 and get_nodes_in_group("world").size()==11,"actual main retains enemies and world")
	check(weapon.equip_weapon("grenade"),"current single-hand item selected")
	weapon.tick(0.2)
	var idle_images := []
	var idle_labels := []
	for face in 4:
		_select_frame(face,"idle")
		_assert_original("idle "+FACES[face])
		var before: PackedByteArray=pose.get_composed_image().get_data()
		var before_item: Transform2D=weapon.global_transform*weapon.get_draw_transform()
		for aim in 8:
			weapon.aim_at(game.player.global_position+Vector2.RIGHT.rotated(aim*TAU/8.0)*200)
			pose.update_pose()
			check(pose.get_composed_image().get_data()==before,"mouse angle preserves original "+FACES[face])
			check((weapon.global_transform*weapon.get_draw_transform()).is_equal_approx(before_item),"mouse angle cannot orbit the held item")
		if not pack_only:
			idle_images.append(_original_panel())
			idle_labels.append("原始动作 · "+FACES[face])
			idle_images.append(await _capture())
			idle_labels.append("只加道具 · "+FACES[face])
		var walk_original := []
		var walk_held := []
		for index in 4:
			_select_frame(face,"walk",index)
			_assert_original("walk %s frame %d"%[FACES[face],index])
			if not pack_only:
				walk_original.append(_original_panel())
				walk_held.append(await _capture())
		for action in ["hit","dash"]:
			_select_frame(face,action)
			_assert_original(action+" "+FACES[face])
		if not pack_only:
			await _save_grid(walk_original+walk_held,["原始0","原始1","原始2","原始3","持物0","持物1","持物2","持物3"],4,"walk-"+FACES[face]+".png")
	if not pack_only:
		await _save_grid(idle_images,idle_labels,2,"original-and-item.png")
	# Fault injection: no authored socket means original sprite only, with no
	# guessed floating item. Compare actual GPU pixels against hidden weapon.
	_select_frame(0,"idle")
	var sockets_path: String = pose.hand_sockets_path
	pose.hand_sockets_path = "user://original-item-missing-hand-sockets.json"
	pose._load_hand_sockets()
	pose.update_pose()
	check(not pose.is_holding() and pose.get_hand_positions().is_empty(),"missing sockets disable composition and clear hands")
	check(animation.sprite.self_modulate.a == 1.0 and weapon.visible,"fallback restores original sprite without changing weapon visibility ownership")
	if not pack_only:
		var fallback_pixels: Image = await _capture()
		weapon.visible = false
		var hidden_pixels: Image = await _capture()
		check(fallback_pixels.get_data() == hidden_pixels.get_data(),"missing socket GPU pixels equal original body with weapon hidden")
		weapon.visible = true
	pose.hand_sockets_path = sockets_path
	pose._load_hand_sockets()
	pose.update_pose()
	check(pose.is_holding(),"original held item restores after metadata recovery")
	check(not weapon.try_shoot() and not weapon.state.start_reload(),"held prop remains noncombat")
	check(weapon.equip_weapon("ar08"),"switch back to future rifle")
	weapon.tick(0.2)
	animation.reset_animation()
	weapon.aim_at(game.player.global_position+Vector2.RIGHT*200)
	pose.update_pose()
	check(weapon.try_shoot(),"rifle still fires")
	var bullet: Node2D=get_nodes_in_group("projectiles").back()
	bullet.set_physics_process(false)
	check(bullet.global_position.distance_to(weapon.get_muzzle_global_position())<0.001,"firearm true-muzzle origin remains intact")
	bullet.queue_free()
	check(weapon.equip_weapon("grenade"),"return to original item mode")
	_select_frame(0,"idle")
	game.player.take_damage(10000)
	check(not pose.is_holding() and not weapon.visible,"death restores original fall and hides item")
	await _frames(70)
	game.queue_free()
	await _frames(3)
	print("ORIGINAL ITEM GPU: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
