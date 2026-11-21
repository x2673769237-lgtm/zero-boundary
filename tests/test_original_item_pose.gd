extends SceneTree
## Item mode retains each authored full-body frame, including its existing gloves.
const POSE := preload("res://scripts/animation/player_hold_pose.gd")
const OUTLINE := preload("res://scripts/animation/player_frame_outline.gd")
const FACES := ["south", "north", "west", "east"]
const DIRECTIONS := [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]
var checks := 0
var failures := 0
var player: CharacterBody2D
var visual: Node
var animation: Node2D
var weapon: Node2D
var pose: Node2D

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", label)

func frame_image(clip: String, index: int = 0) -> Image:
	var frame: AtlasTexture = animation.sprite.sprite_frames.get_frame_texture(clip, index)
	return frame.atlas.get_image().get_region(Rect2i(frame.region))

func select_frame(face: int, state: String, index: int = 0) -> void:
	animation.reset_animation()
	animation.set_motion(DIRECTIONS[face] * 100)
	if state == "walk":
		animation.advance(index / 8.0)
	else:
		animation.set_motion(Vector2.ZERO)
		if state in ["hit", "dash"]:
			animation.play_action(state, FACES[face], true)
	pose.update_pose()

func assert_original(clip: String, index: int = 0) -> void:
	var original := frame_image(clip, index)
	var actual: Image = pose.get_composed_image()
	check(actual != null and actual.get_data() == original.get_data(), "%s/%d original full-body RGBA" % [clip, index])
	check(pose.body.visible and animation.sprite.self_modulate.a == 0, "exactly one complete body is visible")
	check(pose.get_arm_points().is_empty() and not pose.hand_overlay.visible and pose.hand_overlay.get_overlay_hand_positions().is_empty(), "no added arms or glove overlays")
	var hands: Dictionary = pose.get_hand_positions()
	check(hands.has("primary") and hands.has("support"), "both original hand sockets available")
	if hands.size() != 2:
		return
	for hand in hands:
		var source := Vector2i(hands[hand] - animation.sprite.offset)
		check(Rect2i(0, 0, 48, 48).has_point(source) and original.get_pixelv(source).a > 0.1, "socket lies on original opaque glove/wrist")
	check(player.to_local(weapon.to_global(weapon.get_grip_points().primary)).distance_to(hands.primary) < 0.001, "current item attaches to original primary hand")
	var relative: Transform2D = player.global_transform.affine_inverse() * weapon.global_transform * weapon.get_draw_transform()
	check(relative.x.is_equal_approx(Vector2.RIGHT) and relative.y.is_equal_approx(Vector2.DOWN), "item uses its native upright shape")

func run() -> void:
	player = load("res://scenes/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	visual = player.get_node("VisualController")
	visual.set_process(false)
	animation = visual.animation
	weapon = player.weapon
	pose = visual.hold_pose
	check(weapon.equip_weapon("grenade"), "production held item equips")
	for face in 4:
		for state in ["idle", "walk", "hit", "dash"]:
			for index in (4 if state == "walk" else 1):
				select_frame(face, state, index)
				assert_original(state + "_" + FACES[face], index)
	# A prior firearm action cannot replace the prop's original locomotion.
	for action in ["shoot", "reload"]:
		select_frame(2, "walk", 2)
		animation.play_action(action, "north", true)
		pose.update_pose()
		assert_original("walk_west", 2)
		animation.advance(0.125)
		pose.update_pose()
		assert_original("walk_west", 3)
	select_frame(0, "idle")
	# Hand attachment responds to the currently equipped artwork's grip metadata.
	var original_grip: Vector2 = weapon.config.primary_grip
	weapon.config.primary_grip += Vector2(3, -2)
	pose.update_pose()
	check(player.to_local(weapon.to_global(weapon.get_grip_points().primary)).is_equal_approx(pose.get_hand_positions().primary), "changed current-item grip remains on original hand")
	weapon.config.primary_grip = original_grip
	pose.update_pose()
	var outline := OUTLINE.new()
	outline.animation = animation
	outline.pose_provider = pose
	visual.add_child(outline)
	var contour: PackedVector2Array = outline.get_frame_outline_pixels()
	var image := frame_image("idle_south")
	var outside := not contour.is_empty()
	for pixel in contour:
		var source := Vector2i(pixel - animation.sprite.offset)
		if Rect2i(0, 0, 48, 48).has_point(source) and image.get_pixelv(source).a > 0.1:
			outside = false
	check(outside, "outline follows original full-body outer alpha")
	weapon.rotation = 2.7
	pose.update_pose()
	check(outline.get_frame_outline_pixels() == contour, "mouse aiming does not alter original-body outline")
	outline.free()
	for id in ["ar08", "k9"]:
		check(weapon.equip_weapon(id), "switch to " + id)
		pose.update_pose()
		check(pose.is_holding() and pose.hand_overlay.get_overlay_hand_positions().size() == 2 and pose.get_arm_points().size() == 2, "firearm two-arm pose and two gloves restored")
		check(weapon.equip_weapon("grenade"), "switch back to original item")
		pose.update_pose()
		assert_original("idle_south")
	for bad_case in ["missing", "fractional", "transparent"]:
		var path := "user://original-item-invalid-sockets.json"
		if bad_case != "missing":
			var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(POSE.HAND_SOCKETS))
			data.frames.idle_south[0].primary = [32.5, 31] if bad_case == "fractional" else [0, 0]
			var output := FileAccess.open(path, FileAccess.WRITE)
			output.store_string(JSON.stringify(data))
			output.close()
		pose.hand_sockets_path = "user://missing-item-sockets.json" if bad_case == "missing" else path
		pose._load_hand_sockets()
		pose.update_pose()
		check(not pose.is_holding() and pose.get_composed_image() == null and pose.get_hand_positions().is_empty() and pose.get_arm_points().is_empty(), bad_case + " metadata removes composite and stale sockets")
		check(animation.sprite.self_modulate.a == 1 and not pose.body.visible and not pose.hand_overlay.visible, bad_case + " metadata restores original complete sprite")
		check(not weapon._has_held_item_anchor and weapon.visible, bad_case + " metadata clears drawing anchor without mutating gameplay visibility")
		check(weapon.equip_weapon("ar08"), "fallback still permits firearms")
		pose.update_pose()
		check(pose.is_holding() and pose.hand_overlay.visible, "firearm remains renderable without hand metadata")
		weapon.equip_weapon("grenade")
		pose.hand_sockets_path = POSE.HAND_SOCKETS
		pose._load_hand_sockets()
		pose.update_pose()
		assert_original("idle_south")
	DirAccess.remove_absolute("user://original-item-invalid-sockets.json")
	player.take_damage(10000)
	check(not pose.is_holding() and not weapon.visible and animation.sprite.self_modulate.a == 1, "death restores original fall and hides held item")
	check(not weapon._has_held_item_anchor and pose.get_hand_positions().is_empty(), "death clears stale hand attachment")
	var overlay: Node = pose.hand_overlay
	player.free()
	await process_frame
	check(not is_instance_valid(overlay), "owned overlay released on teardown")
	print("ORIGINAL ITEM POSE: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
