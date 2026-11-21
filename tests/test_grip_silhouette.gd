extends SceneTree
## Inspect the pose in actor space as seen from the camera.
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FAIL: ", message)

func run() -> void:
	var actor: CharacterBody2D = load("res://scenes/player.tscn").instantiate()
	root.add_child(actor)
	actor.set_physics_process(false)
	var visual: Node = actor.get_node("VisualController")
	visual.set_process(false)
	var weapon: Node2D = actor.weapon
	var pose: Node = visual.hold_pose
	for armor: String in ["scout", "urban", "vanguard"]:
		check(visual.armor_equipment.equip_armor(armor), "equip " + armor)
		for id: String in ["ar08", "k9"]:
			check(weapon.equip_weapon(id), "equip " + id)
			for sign_x: int in [-1, 1]:
				for slope: float in [-0.55, -0.10, 0.0, 0.12, 0.55]:
					weapon.rotation = Vector2(sign_x, slope).angle()
					visual._process(0.0)
					var label := "%s/%s x=%d slope=%.2f " % [armor, id, sign_x, slope]
					var drawn: Transform2D = weapon.get_draw_transform()
					var grip_down := actor.to_local(weapon.to_global(drawn * Vector2.DOWN)) - actor.to_local(weapon.to_global(drawn.origin))
					check(grip_down.y > 0.0, label + "grip and magazine hang below the barrel")
					check(not weapon.show_behind_parent, label + "side-facing weapon stays in front of the chest")
					var arms: Dictionary = pose.get_arm_points()
					check((arms.support.shoulder.x - arms.primary.shoulder.x) * sign_x > 0.0, label + "support arm starts at the forward shoulder")
					check(arms.primary.elbow.y > arms.primary.shoulder.y + 1.0, label + "near elbow bends below the shoulder")
					var spacing: float = arms.primary.hand.distance_to(arms.support.hand)
					check(spacing > 5.0 if id == "ar08" else spacing < 3.1, label + "hand spacing matches the selected grip")
			weapon.rotation = -PI * 0.5
			visual._process(0.0)
			check(weapon.show_behind_parent, id + " back-facing weapon is occluded by the armor")
	actor.free()
	await process_frame
	print("GRIP SILHOUETTE: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
