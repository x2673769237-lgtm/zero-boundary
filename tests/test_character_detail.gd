extends SceneTree
## Native detail changes displayed texels while retaining the established 48px contracts.
const FACES := ["south", "north", "west", "east"]
const DIRECTIONS := [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)

func upscale(source: Image) -> Texture2D:
	var image := source.duplicate() as Image
	image.convert(Image.FORMAT_RGBA8)
	image.resize(source.get_width() * 3, source.get_height() * 3, Image.INTERPOLATE_NEAREST)
	for y in source.get_height():
		for x in source.get_width():
			var color := source.get_pixel(x,y)
			if color.a > 0.0:
				color.r = 1.0 - color.r
				image.set_pixel(x*3+1,y*3+1,color)
	return ImageTexture.create_from_image(image)

func alpha_matches(logic: Image, detail: Image) -> bool:
	if detail == null or logic == null or detail.get_size() != logic.get_size() * 3:
		return false
	for y in detail.get_height():
		for x in detail.get_width():
			if not is_equal_approx(detail.get_pixel(x,y).a, logic.get_pixel(x/3,y/3).a):
				return false
	return true

func run() -> void:
	var player: CharacterBody2D = load("res://scenes/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	var visual: Node = player.get_node("VisualController")
	visual.set_process(false)
	var pose: Node = visual.hold_pose
	var armor: Node = visual.armor_equipment
	var animation: Node = visual.animation
	var weapon: Node2D = player.weapon
	check(pose.has_method("get_display_raster_scale") and pose.has_method("get_detail_image"), "pose exposes native display raster separately from logic")
	if not pose.has_method("get_display_raster_scale") or not pose.has_method("get_detail_image"):
		player.free()
		finish()
		return
	var original_material: Material = pose.body.material
	check(armor.toggle_vanguard_tryout() and pose.get_display_raster_scale() == 3, "shipped trial equips the native atlas set")
	check(pose.get_detail_image() != null and alpha_matches(pose.get_composed_image(),pose.get_detail_image()), "shipped firearm pose uses a registered 144px body")
	check(armor.toggle_vanguard_tryout() and pose.body.material == original_material, "trial restores previous display material")
	var native: Resource = armor.get_appearance().duplicate()
	native.armor_id = "native_fixture"
	native.display_name = "Native fixture"
	native.walk_texture = load("res://art/protagonist/animations/walk.png")
	native.actions_texture = load("res://art/protagonist/animations/actions.png")
	native.death_texture = load("res://art/protagonist/animations/death.png")
	native.detail_torso_texture = upscale(native.torso_texture.get_image())
	native.detail_walk_texture = upscale(native.walk_texture.get_image())
	native.detail_actions_texture = upscale(native.actions_texture.get_image())
	native.detail_death_texture = upscale(native.death_texture.get_image())
	check(native.is_valid() and native.has_detail_textures(), "complete 3x native atlas set is valid")
	for property: String in ["detail_torso_texture", "detail_walk_texture", "detail_actions_texture", "detail_death_texture"]:
		var invalid := native.duplicate() as Resource
		invalid.set(property,ImageTexture.create_from_image(Image.create(48,48,false,Image.FORMAT_RGBA8)))
		check(not invalid.is_valid(), "wrong native dimensions rejected " + property)
		invalid.set(property,null)
		check(not invalid.is_valid(), "incomplete native set rejected " + property)
	check(armor.register_armor(native) and armor.equip_armor("native_fixture"), "actual armor inventory installs native set")
	check(pose.get_display_raster_scale() == 3 and pose.body.texture.get_size() == Vector2(144,144), "actual sprite displays native 144 texture")
	check(pose.body.material == null and pose.body.offset == Vector2(-72,-108), "native texels bypass old detail shader with matching foot anchor")
	for id: String in ["ar08", "k9", "grenade"]:
		weapon.equip_weapon(id)
		for face in 4:
			for frame in 4:
				animation.reset_animation()
				animation.set_motion(DIRECTIONS[face]*100.0)
				animation.advance((float(frame)+0.25)*0.125)
				weapon.rotation = DIRECTIONS[face].angle()
				pose.update_pose()
				var logic: Image = pose.get_composed_image()
				var detail: Image = pose.get_detail_image()
				check(logic.get_size() == Vector2i(48,48) and alpha_matches(logic,detail), id + " native alpha exactly follows legacy moving composite")
				var nearest := logic.duplicate() as Image
				nearest.resize(144,144,Image.INTERPOLATE_NEAREST)
				check(detail.get_data() != nearest.get_data(), id + " native microtexels survive actual compositor")
				var hands: Dictionary = pose.get_hand_positions()
				check(hands.primary.distance_to(player.to_local(weapon.to_global(weapon.get_grip_points().primary))) < 0.001, id + " detail does not move actual primary grip")
				if id == "grenade":
					var source: AtlasTexture = animation.get_locomotion_texture()
					var region := Rect2i(Vector2i(source.region.position)*3,Vector2i(source.region.size)*3)
					check(detail.get_data() == native.detail_walk_texture.get_image().get_region(region).get_data(), "single-held detail frame is exact current authored frame")
					check(pose.hand_overlay.get_overlay_hand_positions().is_empty(), "native single-held item keeps original hands only")
				else:
					check(hands.support.distance_to(player.to_local(weapon.to_global(weapon.get_grip_points().support))) < 0.001, id + " detail does not move actual support grip")
	for size: float in [0.85,1.0,1.4]:
		check(visual.set_display_scale(size) and pose.body.scale.is_equal_approx(Vector2.ONE*size/3.0), "native sprite scale cancels raster density exactly once")
		check(pose.body.to_global(-pose.body.offset).distance_to(player.to_global(Vector2(24,36)*size)) < 0.001, "native source foot shares legacy actor anchor")
	var phase: float = animation.get_locomotion_phase()
	check(armor.equip_armor_part("head","urban"), "mixed head remains supported")
	check(pose.get_display_raster_scale() == 1 and pose.get_detail_image() == null and pose.body.material == original_material, "mixed slots restore established shader fallback")
	check(pose.body.offset == Vector2(-24,-36) and pose.body.scale.is_equal_approx(Vector2.ONE*1.4) and animation.get_locomotion_phase() == phase, "mixed fallback keeps size and locomotion phase")
	check(armor.clear_armor_part("head") and pose.get_display_raster_scale() == 3 and pose.body.material == null, "clearing last override restores full native set")
	check(armor.equip_armor("scout") and pose.get_display_raster_scale() == 1 and pose.body.material == original_material, "leaving native set restores original material")
	check(armor.equip_armor("native_fixture"), "native set can be reequipped")
	for face in 4:
		animation.reset_animation()
		animation.play_action("hit",FACES[face],true)
		pose.update_pose()
		check(alpha_matches(pose.get_composed_image(),pose.get_detail_image()), "native hit uses actual actions frame alpha")
	player.take_damage(10000)
	check(not pose.is_holding() and pose.get_composed_image() == null and not weapon.visible, "native death preserves public holding and combat contracts")
	for frame in 4:
		animation.seek_normalized((float(frame)+0.25)/4.0)
		pose.update_pose()
		var source: AtlasTexture = animation.sprite.sprite_frames.get_frame_texture(animation.sprite.animation,animation.sprite.frame)
		var original: Image = source.atlas.get_image().get_region(Rect2i(source.region))
		check(pose.body.visible and animation.sprite.self_modulate.a == 0.0 and alpha_matches(original,pose.get_detail_image()), "native falling frame replaces old visible sprite without shape drift")
		var region := Rect2i(Vector2i(source.region.position)*3,Vector2i(source.region.size)*3)
		check(pose.get_detail_image().get_data() == native.detail_death_texture.get_image().get_region(region).get_data(), "actual native death frame retains exact source microtexels")
		check(pose.body.scale.is_equal_approx(Vector2.ONE*1.4/3.0) and pose.body.material == null, "native death keeps body size and material")
	player.free()
	await process_frame
	finish()

func finish() -> void:
	print("CHARACTER DETAIL: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)
