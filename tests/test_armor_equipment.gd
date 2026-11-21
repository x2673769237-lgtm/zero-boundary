extends SceneTree
## Real armor swaps preserve action clocks, all original frames and combat state.
var checks := 0
var failures := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", label)
func run() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	freeze(game)
	var player: CharacterBody2D = game.player
	var visual: Node = player.get_node("VisualController")
	var equipment: Node = visual.get_node_or_null("ArmorEquipment")
	check(equipment != null, "production visual owns armor equipment")
	if equipment == null:
		game.free()
		finish()
		return
	var animation: Node2D = visual.animation
	var pose: Node2D = visual.hold_pose
	var sprite: AnimatedSprite2D = animation.sprite
	var weapon: Node2D = player.weapon
	var base_frames := sprite.sprite_frames
	check(equipment.get_armor_id() == "scout" and equipment.list_armor_ids() == ["scout","urban","vanguard"], "three usable appearances start with scout")
	check(equipment.get_appearance().is_valid(), "default appearance valid")
	game.hud._process(0)
	var label: Label = game.hud.find_child("ArmorText",true,false)
	check(label != null and label.text.contains(equipment.get_display_name()) and label.text.contains("4"), "HUD presents current armor and key")
	check(not equipment.equip_armor("missing") and equipment.get_armor_id() == "scout", "unknown armor rejected transactionally")
	weapon.state.ammo -= 3
	# Preserve the legacy manual-reload equip contract; production guns use energy.
	weapon.config.uses_energy = false
	check(weapon.state.start_reload(), "real reload fixture active")
	animation.set_motion(Vector2.LEFT * 100)
	animation.advance(0.1875)
	animation.play_action("reload", "west", true)
	animation.seek_normalized(0.42)
	pose.update_pose()
	var old_body: PackedByteArray = pose.get_composed_image().get_data()
	var clip := sprite.animation
	var frame := sprite.frame
	var frame_progress := sprite.frame_progress
	var motion_phase: float = animation.get_locomotion_phase()
	var action_phase: float = animation.get_phase()
	var ammo: int = weapon.state.ammo
	var reserve: int = weapon.state.reserve
	var reload_remaining: float = weapon.state.reload_remaining
	check(equipment.equip_armor("urban"), "real appearance switches while walking/reloading")
	var urban_frames := sprite.sprite_frames
	check(urban_frames != base_frames and pose.get_composed_image().get_data() != old_body, "both atlas and held body actually change appearance")
	check(sprite.animation == clip and sprite.frame == frame and sprite.frame_progress == frame_progress, "clip/frame/progress preserved")
	check(animation.get_locomotion_phase() == motion_phase and animation.get_phase() == action_phase and animation.get_state() == "reload", "motion and action clocks preserved")
	check(weapon.state.ammo == ammo and weapon.state.reserve == reserve and weapon.state.reload_remaining == reload_remaining and weapon.state.reloading, "armor does not alter reload/ammunition")
	check(player.health.current == 100 and weapon.get_weapon_id() == "ar08", "health and weapon selection remain intact")
	game.hud._process(0)
	check(label.text.contains(equipment.get_display_name()), "HUD updates after armor switch")
	var urban: Resource = equipment.get_appearance()
	check(urban.map_color(Color("7bf0db")) == Color("7bf0db"), "protocol visor glow preserved")
	check(urban.map_color(urban.sleeve_light) != urban.sleeve_light and urban.map_color(urban.glove_color) != urban.glove_color, "sleeves and gloves have current armor materials")
	for name in base_frames.get_animation_names():
		check(urban_frames.get_frame_count(name) == base_frames.get_frame_count(name) and urban_frames.get_animation_speed(name) == base_frames.get_animation_speed(name) and urban_frames.get_animation_loop(name) == base_frames.get_animation_loop(name), "clip definition retained " + name)
		for index in base_frames.get_frame_count(name):
			var original := frame_image(base_frames,name,index)
			var current := frame_image(urban_frames,name,index)
			var matches := true
			for y in original.get_height():
				for x in original.get_width():
					if current.get_pixel(x,y).to_rgba32() != urban.map_color(original.get_pixel(x,y)).to_rgba32():
						matches = false
			check(matches, "palette-only complete original frame " + name + str(index))
	check(equipment.equip_armor("scout") and sprite.sprite_frames == base_frames, "default restores exact original atlas object")
	weapon.state.cancel_reload()
	weapon.config.uses_energy = true
	weapon.equip_weapon("grenade")
	animation.reset_animation()
	animation.set_motion(Vector2.RIGHT * 100)
	animation.advance(0.25)
	pose.update_pose()
	check(pose.get_composed_image().get_data() == frame_image(base_frames,"walk_east",2).get_data(), "default single-held body remains exact original RGBA")
	var original_hands: Dictionary = pose.get_hand_positions()
	var held_transform: Transform2D = weapon.global_transform * weapon.get_draw_transform()
	check(equipment.equip_armor("urban"), "single-held appearance switches")
	check(pose.get_composed_image().get_data() == frame_image(urban_frames,"walk_east",2).get_data() and pose.get_arm_points().is_empty(), "alternate prop keeps complete frame and no reconstructed arms")
	check(pose.get_hand_positions() == original_hands and (weapon.global_transform * weapon.get_draw_transform()).is_equal_approx(held_transform), "armor keeps original item hand attachment")
	for index in 30:
		check(equipment.equip_armor("scout" if index % 2 == 0 else "urban"), "repeat switch accepted")
	check(sprite.sprite_frames == urban_frames and equipment._frame_cache.size() == 2, "repeated switch reuses two bounded frame sets")
	var saved_frames := sprite.sprite_frames
	paused = true
	check(not equipment.equip_armor("scout") and sprite.sprite_frames == saved_frames, "pause rejects armor change")
	paused = false
	var event := InputEventKey.new()
	event.physical_keycode = KEY_4
	event.pressed = true
	root.push_input(event,true)
	check(equipment.get_armor_id() == "vanguard", "real key4 cycles to Vanguard after Urban")
	event.echo = true
	root.push_input(event,true)
	check(equipment.get_armor_id() == "vanguard", "key repeat does not repeatedly cycle armor")
	check(equipment.equip_armor("scout"), "restore original appearance for validation fixtures")
	var bad: Resource = equipment._appearances.urban
	var original_palette: PackedColorArray = bad.palette_to.duplicate()
	bad.palette_to = PackedColorArray()
	check(not equipment.equip_armor("urban") and sprite.sprite_frames == base_frames and equipment.get_armor_id() == "scout", "invalid palette rejects equip without partial state")
	bad.palette_to = original_palette
	var invalid := bad.duplicate() as Resource
	invalid.palette_from = bad.palette_from.duplicate()
	invalid.palette_from[1] = invalid.palette_from[0]
	check(not invalid.is_valid(), "duplicate source color rejected")
	invalid = bad.duplicate()
	invalid.palette_to = bad.palette_to.duplicate()
	invalid.palette_to[0] = Color(1,1,1,0)
	check(not invalid.is_valid(), "alpha-changing armor palette rejected")
	invalid = bad.duplicate()
	invalid.sleeve_light = Color(NAN,0,0,1)
	check(not invalid.is_valid(), "nonfinite sleeve color rejected")
	invalid = bad.duplicate()
	invalid.shoulder_regions = invalid.shoulder_regions.duplicate()
	invalid.shoulder_regions[0] = Rect2i(47,0,8,8)
	check(not invalid.is_valid(), "out-of-atlas shoulder rectangle rejected")
	invalid = bad.duplicate()
	invalid.torso_texture = null
	check(not invalid.is_valid(), "missing torso rejected")
	var custom: Resource = equipment.get_appearance().duplicate()
	custom.armor_id = "custom"
	custom.display_name = "自定义装甲"
	custom.walk_texture = ImageTexture.create_from_image(Image.create(1,1,false,Image.FORMAT_RGBA8))
	check(not equipment.register_armor(custom), "wrong-size replacement atlas rejected")
	var original_walk: AtlasTexture = base_frames.get_frame_texture("walk_east",2)
	var replacement := original_walk.atlas.get_image().duplicate() as Image
	var marker := Vector2i(original_walk.region.position) + Vector2i(23,20)
	replacement.set_pixelv(marker, Color("c77322"))
	custom.walk_texture = ImageTexture.create_from_image(replacement)
	check(equipment.register_armor(custom) and not equipment.register_armor(custom), "new appearance registers once")
	custom.display_name = "调用方资源已修改"
	check(equipment.equip_armor("custom") and equipment.get_display_name() == "自定义装甲", "registered appearance belongs to this character")
	var custom_frame := frame_image(sprite.sprite_frames,"walk_east",2)
	check(custom_frame.get_pixel(23,20) == replacement.get_pixelv(marker) and custom_frame.get_data() != frame_image(base_frames,"walk_east",2).get_data(), "custom atlas appears in the original walk frame")
	check(pose.get_composed_image().get_data() == custom_frame.get_data() and pose.get_hand_positions() == original_hands, "custom art retains prop attachment and full frame")
	check(equipment.equip_armor("urban"), "valid appearance remains usable after rejected inputs")
	player.take_damage(10000)
	check(animation.get_state() == "death" and sprite.sprite_frames == urban_frames, "death retains current armor atlas")
	check(not equipment.equip_armor("scout") and equipment.get_armor_id() == "urban", "dead player cannot replace armor")
	var old_equipment: WeakRef = weakref(equipment)
	game.restart()
	await process_frame
	await process_frame
	await process_frame
	game = current_scene
	freeze(game)
	visual = game.player.get_node("VisualController")
	check(old_equipment.get_ref() == null and visual.armor_equipment.get_armor_id() == "scout", "restart releases old inventory and restores default armor")
	check(visual.armor_equipment.get_appearance().is_valid() and visual.armor_equipment._frame_cache.size() == 1, "new instance owns clean materials and bounded cache")
	game.player.weapon.state.cancel()
	check(not visual.armor_equipment.equip_armor("urban"), "cleared/disabled combat cannot switch armor")
	game.free()
	await process_frame
	finish()
func freeze(game: Node) -> void:
	game.set_process(false)
	game.player.set_physics_process(false)
	game.player.get_node("VisualController").set_process(false)
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
func frame_image(frames: SpriteFrames, clip: String, index: int) -> Image:
	var frame: AtlasTexture = frames.get_frame_texture(clip,index)
	return frame.atlas.get_image().get_region(Rect2i(frame.region))
func finish() -> void:
	print("ARMOR EQUIPMENT: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
