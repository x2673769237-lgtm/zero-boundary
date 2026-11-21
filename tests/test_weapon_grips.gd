extends SceneTree
const POSE = preload("res://scripts/animation/player_hold_pose.gd")
const OUTLINE = preload("res://scripts/animation/player_frame_outline.gd")
var checks := 0
var failures := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var player = load("res://scenes/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	var visual = player.get_node("VisualController")
	visual.set_process(false)
	check(visual.hold_pose.is_holding(), "real delivered torso is active in the production controller")
	# Only one compositor may own a sprite; test a separately owned rig for teardown checks.
	visual.hold_pose.free()
	var animation = visual.animation
	var weapon = player.weapon
	var pose = POSE.new()
	visual.add_child(pose)
	check(pose.configure(player, animation, weapon), "delivered real torso configures production compositor")
	var initial_position: Vector2 = weapon.position
	var signatures := {}
	for selection in [["ar08", "rifle"], ["k9", "pistol"], ["grenade", "one_handed"]]:
		weapon.equip_weapon(selection[0], selection[1])
		for angle in [0.0, 0.47, PI / 2, PI, -PI / 2, -2.6]:
			weapon.rotation = angle
			var actual_angle: float = weapon.rotation
			for recoil in [0.0, 1.5, 4.0]:
				weapon.recoil = recoil
				pose.update_pose()
				var hands: Dictionary = pose.get_hand_positions()
				var grips: Dictionary = weapon.get_grip_points()
				var expected: Vector2 = player.to_local(weapon.to_global(grips.primary))
				check(hands.primary.distance_to(expected) < 0.0001, "%s exact primary at angle/recoil %s/%s" % [selection[1], angle, recoil])
				expected = player.to_local(weapon.to_global(grips.support))
				if selection[1] == "one_handed":
					check(hands.support.distance_to(expected) > 3, "free hand stays away from gun")
				else:
					check(hands.support.distance_to(expected) < 0.0001, "two-hand support follows exact grip")
				check(weapon.rotation == actual_angle and weapon.position == initial_position, "compositor never mutates gameplay weapon transform")
		weapon.rotation = 0
		weapon.recoil = 0
		pose.update_pose()
		signatures[selection[1]] = pose.get_composed_image().get_data()
		pose.get_composed_image().save_png("user://weapon-grip-body-%s.png" % selection[1])
	check(signatures.rifle != signatures.pistol and signatures.pistol != signatures.one_handed, "three profiles produce different real alpha/color images")
	weapon.equip_weapon("ar08")
	weapon.rotation = 0
	weapon.recoil = 0
	pose.update_pose()
	var rested_head: PackedByteArray = pose.get_composed_image().get_region(Rect2i(16, 8, 17, 10)).get_data()
	var rested_boots: PackedByteArray = pose.get_composed_image().get_region(Rect2i(0, 34, 48, 14)).get_data()
	weapon.recoil = 4
	pose.update_pose()
	check(rested_head != pose.get_composed_image().get_region(Rect2i(16, 8, 17, 10)).get_data(), "authoritative recoil also shifts head and shoulder pixels")
	check(rested_boots == pose.get_composed_image().get_region(Rect2i(0, 34, 48, 14)).get_data(), "shoulder recoil preserves exact ground anchor and boots")
	weapon.recoil = 0
	animation.set_motion(Vector2.LEFT * 100)
	weapon.rotation = -PI / 2
	pose.update_pose()
	check(animation.get_facing() == "west" and pose.get_upper_facing() == "north", "leg motion and upper aim are independent")
	var frame: AtlasTexture = animation.sprite.sprite_frames.get_frame_texture(animation.sprite.animation, animation.sprite.frame)
	var old: Image = frame.atlas.get_image().get_region(Rect2i(frame.region))
	check(pose.get_composed_image().get_pixel(21, 37) == old.get_pixel(21, 37), "boot pixels retain exact locomotion frame")
	var outline = OUTLINE.new()
	outline.animation = animation
	outline.pose_provider = pose
	visual.add_child(outline)
	var mask: Image = pose.get_composed_image()
	var contour: PackedVector2Array = outline.get_frame_outline_pixels()
	var pure := contour.size() > 0
	for pixel in contour:
		var local := Vector2i(pixel - animation.sprite.offset)
		if Rect2i(0,0,48,48).has_point(local) and mask.get_pixelv(local).a > 0.1:
			pure = false
	check(pure, "outline uses actual composite outer alpha with no body pixels")
	weapon.rotation = 0.3
	pose.update_pose()
	check(outline.get_frame_outline_pixels() != contour, "outline updates for aim change")
	check(outline._composed_contour.size() > 0 and outline._contours.is_empty(), "aim cache stores one bounded contour")
	weapon.equip_weapon("ar08")
	weapon.state.ammo = 0
	# Exercise the retained manual reload pose only under a manual fixture.
	weapon.config.uses_energy = false
	weapon.state.start_reload()
	var reload_hands := []
	for progress in [0.0, 0.35, 0.7, 1.0]:
		weapon.state.reload_remaining = weapon.state.reload_total * (1 - progress)
		pose.update_pose()
		reload_hands.append(pose.get_hand_positions().support)
		check(pose.get_hand_positions().primary.distance_to(player.to_local(weapon.to_global(weapon.get_grip_points().primary))) < 0.001, "reload primary remains gripping")
	check(reload_hands[0] != reload_hands[1] and reload_hands[1] != reload_hands[2] and reload_hands[0].distance_to(reload_hands[3]) < 0.01, "reload follows belt magazine grip path")
	animation.play_action("death", "south", true)
	pose.update_pose()
	check(not pose.is_holding() and pose.get_composed_image() == null and not pose.hand_overlay.visible and animation.sprite.self_modulate.a == 1, "death restores full old frame and hides hands")
	var overlay = pose.hand_overlay
	pose.free()
	await process_frame
	check(not is_instance_valid(overlay) and animation.sprite.self_modulate.a == 1, "exit removes only owned weapon overlay and restores sprite")
	var fallback = POSE.new()
	fallback.torso_path = "user://missing-weapon-torso.png"
	visual.add_child(fallback)
	check(not fallback.configure(player, animation, weapon) and not fallback.is_holding() and animation.sprite.self_modulate.a == 1, "missing torso retains visible complete fallback")
	fallback.free()
	player.free()
	await process_frame
	print("Weapon grips: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
