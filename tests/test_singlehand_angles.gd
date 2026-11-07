extends SceneTree
## Regression: aiming must never rebuild original arms or orbit a held item.
var checks := 0
var failures := 0
const FACES := ["south", "north", "west", "east"]
const DIRECTIONS := [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 16:
			print("FAIL: ", label)

func run() -> void:
	var player: CharacterBody2D = load("res://scenes/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	var visual: Node = player.get_node("VisualController")
	visual.set_process(false)
	var animation: Node2D = visual.animation
	var weapon: Node2D = player.weapon
	var pose: Node2D = visual.hold_pose
	check(weapon.equip_weapon("grenade"), "real original-frame held item equips")
	for transformed in [false, true]:
		player.rotation = 0.39 if transformed else 0.0
		player.scale = Vector2(1.3, 0.8) if transformed else Vector2.ONE
		weapon.scale = Vector2(0.9, 1.2) if transformed else Vector2.ONE
		for face in 4:
			for gait in 5:
				animation.reset_animation()
				animation.set_motion(DIRECTIONS[face] * 100)
				if gait == 0:
					animation.set_motion(Vector2.ZERO)
				else:
					animation.advance((gait - 1) / 8.0)
				var frame: AtlasTexture = animation.get_locomotion_texture()
				var original: Image = frame.atlas.get_image().get_region(Rect2i(frame.region))
				pose.update_pose()
				var original_hands: Dictionary = pose.get_hand_positions()
				var original_item: Transform2D = weapon.global_transform * weapon.get_draw_transform()
				var phase: float = animation.get_locomotion_phase()
				for sample in 64:
					weapon.rotation = -PI + sample * TAU / 64.0
					weapon.recoil = sample % 5
					var gameplay_transform := weapon.transform
					weapon.show_behind_parent = sin(weapon.rotation) < -0.01
					pose.update_pose()
					var label := "%s gait %d angle %d transformed %s" % [FACES[face], gait, sample, transformed]
					check(pose.get_composed_image().get_data() == original.get_data(), "complete original RGBA: " + label)
					check(pose.get_hand_positions() == original_hands and pose.get_arm_points().is_empty() and pose.hand_overlay.get_overlay_hand_positions().is_empty(), "original hands and no synthetic arms: " + label)
					check((weapon.global_transform * weapon.get_draw_transform()).is_equal_approx(original_item), "aim/recoil never rotates or moves held artwork: " + label)
					check(player.to_local(weapon.to_global(weapon.get_grip_points().primary)).distance_to(original_hands.primary) < 0.001, "item remains on original hand: " + label)
					check(weapon.transform == gameplay_transform and animation.get_locomotion_phase() == phase, "node transforms and gait clock unchanged: " + label)
					check(weapon.show_behind_parent == (face == 1) and pose.get_upper_facing() == FACES[face], "depth and body facing follow original animation: " + label)
	var owned: WeakRef = weakref(player)
	player.free()
	await process_frame
	check(owned.get_ref() == null, "owned fixture released")
	print("SINGLEHAND ANGLES: %d checks, %d failures; 64 aim angles x 4 original faces x idle/4 walk frames x 2 parent transforms" % [checks, failures])
	quit(0 if failures == 0 else 1)
