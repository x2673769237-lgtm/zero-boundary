extends SceneTree
## Regression: a free arm must hang from its own shoulder, never grip/overlap the prop.
var checks := 0
var failures := 0
const EPSILON := 0.001
const SHOULDER_X := {"south": -7.0, "north": -7.0, "east": -4.0, "west": 4.0}
var _fixture: Node

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 16:
			print("FAIL: ", label)

func _item_polygons(player: Node2D, weapon: Node2D) -> Array[PackedVector2Array]:
	var polygons: Array[PackedVector2Array] = []
	var image: Image = weapon.config.weapon_texture.get_image()
	var draw_offset: Vector2 = weapon.get_visual_offset() - Vector2(weapon.recoil, 0)
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a < 0.1:
				continue
			var polygon := PackedVector2Array()
			for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				var local: Vector2 = (Vector2(x, y) + corner - weapon.config.texture_pivot) * weapon.get_visual_scale() + draw_offset
				polygon.append(player.to_local(weapon.to_global(local)))
			polygons.append(polygon)
	return polygons

func _clearance(pixels: PackedVector2Array, polygons: Array[PackedVector2Array]) -> float:
	var clearance := INF
	# Each body pixel fills a 1x1 cell. Its circumcircle conservatively encloses
	# that full cell; distance to the actual rotated opaque texel is independent
	# of the compositor's collision/avoidance implementation.
	for pixel in pixels:
		var center := pixel + Vector2(0.5, 0.5)
		for polygon in polygons:
			if Geometry2D.is_point_in_polygon(center, polygon):
				return -1
			for index in 4:
				var nearest := Geometry2D.get_closest_point_to_segment(center, polygon[index], polygon[(index + 1) % 4])
				clearance = minf(clearance, center.distance_to(nearest) - sqrt(0.5))
	return clearance

func run() -> void:
	var scene := load("res://scenes/player.tscn") as PackedScene
	check(scene != null, "production player fixture loads")
	if scene == null:
		await _finish()
		return
	_fixture = scene.instantiate()
	root.add_child(_fixture)
	_fixture.set_physics_process(false)
	var visual: Node = _fixture.get_node_or_null("VisualController")
	check(visual != null, "production fixture owns visual controller")
	if visual == null:
		await _finish()
		return
	visual.set_process(false)
	var animation: Node2D = visual.animation
	var weapon: Node2D = _fixture.weapon
	var pose: Node2D = visual.hold_pose
	check(is_instance_valid(animation) and is_instance_valid(weapon) and is_instance_valid(pose), "production fixture configured all real visual components")
	if not is_instance_valid(animation) or not is_instance_valid(weapon) or not is_instance_valid(pose):
		await _finish()
		return
	check(weapon.equip_weapon("grenade", "one_handed"), "real single-hand inventory equips")
	check(weapon.config.weapon_texture != null and weapon.config.weapon_texture.resource_path == "res://art/weapons/grenade-held.png", "regression uses real imported grenade alpha")
	if weapon.config.weapon_texture == null:
		await _finish()
		return
	check(pose.has_method("get_arm_points") and pose.has_method("get_free_arm_pixels") and pose.has_method("get_free_forearm_pixels"), "production arm geometry and actual visible CPU forearm pixels are inspectable")
	var inspectable := pose.has_method("get_arm_points") and pose.has_method("get_free_arm_pixels")
	var hands_by_phase := {}
	for transformed in [false, true]:
		_fixture.rotation = 0.39 if transformed else 0.0
		_fixture.scale = Vector2(1.3, 0.8) if transformed else Vector2.ONE
		for sample in 64:
			var angle := -PI + sample * TAU / 64.0
			weapon.rotation = angle
			var polygons := _item_polygons(_fixture, weapon)
			for gait in 9:
				animation.reset_animation()
				if gait > 0:
					animation.set_motion(Vector2.LEFT * 100)
					animation.advance((gait - 1) * 0.045)
				var phase: float = animation.get_locomotion_phase()
				var frame: int = animation.get_locomotion_frame()
				var original_transform := weapon.transform
				pose.update_pose()
				var hands: Dictionary = pose.get_hand_positions()
				var face: String = pose.get_upper_facing()
				var side := -1.0 if face != "west" else 1.0
				var anchor: float = SHOULDER_X[face]
				var label := "angle %.3f gait %d transformed %s" % [angle, gait, transformed]
				check((hands.support.x - anchor) * side >= 1.0, "free glove remains outside its actual shoulder: " + label)
				check(hands.support.y >= -9 and hands.support.y <= -4, "free glove stays at waist/upper thigh, away from feet: " + label)
				check(hands.primary.distance_to(_fixture.to_local(weapon.to_global(weapon.get_grip_points().primary))) < EPSILON, "primary stays on exact real grip: " + label)
				check(weapon.transform == original_transform and animation.get_locomotion_phase() == phase and animation.get_locomotion_frame() == frame, "pose preserves weapon and independent locomotion: " + label)
				# The old implementation already fails the actual glove-vs-alpha check,
				# independently of the geometry diagnostics added by this regression.
				var glove := PackedVector2Array()
				for y in range(-1, 2):
					for x in range(-1, 2):
						glove.append(hands.support.round() + Vector2(x, y))
				check(_clearance(glove, polygons) >= 2.0, "whole free glove has two-pixel prop clearance: " + label)
				if inspectable:
					var arms: Dictionary = pose.get_arm_points()
					var support: Dictionary = arms.support
					check(absf(support.shoulder.x - anchor) <= 3.01 and support.hand.is_equal_approx(hands.support), "arm starts beneath other shoulder armor and ends at free glove: " + label)
					check((support.elbow.x - support.shoulder.x) * side >= 1.0 and support.elbow.y > support.shoulder.y, "free elbow bends outward/down: " + label)
					check(support.elbow.y >= -15 and support.elbow.y <= -10, "free elbow stays beside torso: " + label)
					check(support.shoulder.distance_to(support.elbow) <= 12 and support.elbow.distance_to(support.hand) <= 12, "free arm remains anatomically bounded: " + label)
					check(support.shoulder.distance_to(support.hand) <= 17, "shoulder-to-wrist reach stays compact: " + label)
					var pixels: PackedVector2Array = pose.get_free_arm_pixels()
					check(pixels.size() >= 12, "visible free arm is drawn rather than hidden: " + label)
					if pose.has_method("get_free_forearm_pixels"):
						var forearm: PackedVector2Array = pose.get_free_forearm_pixels()
						check(forearm.size() >= 9, "real visible free forearm/glove remains drawn: " + label)
						var sleeve_pixels := 0
						for pixel in forearm:
							if absf(pixel.x - hands.support.x) > 1.5 or absf(pixel.y - hands.support.y) > 1.5:
								sleeve_pixels += 1
						check(sleeve_pixels >= 3, "visible forearm extends beyond the glove rather than a floating hand: " + label)
						check(_clearance(forearm, polygons) >= 2.0, "visible free forearm/glove clears transformed prop alpha: " + label)
					var image: Image = pose.get_composed_image()
					var actual := true
					for pixel in pixels:
						if image.get_pixelv(Vector2i(pixel - pose.OFFSET)).a <= 0.1:
							actual = false
					check(actual, "reported support pixels exist in real CPU composition: " + label)
				if not transformed and sample == 8:
					hands_by_phase[gait] = hands.support
	check(hands_by_phase[1] != hands_by_phase[3], "free hand retains natural movement swing")
	for boundary in [-PI / 2, PI / 2]:
		animation.reset_animation()
		weapon.rotation = boundary - 0.0001
		pose.update_pose()
		var before: Vector2 = pose.get_hand_positions().support
		weapon.rotation = boundary + 0.0001
		pose.update_pose()
		check(before.distance_to(pose.get_hand_positions().support) < 0.05, "free hand never flips shoulder while upper facing is unchanged")
	if pose.hand_overlay.has_method("get_overlay_hand_positions"):
		check(pose.hand_overlay.get_overlay_hand_positions().size() == 1, "only gripping hand draws after single-hand prop")
	else:
		check(false, "overlay exposes the actual hands it draws")
	await _finish()

func _finish() -> void:
	var owned: WeakRef = weakref(_fixture) if is_instance_valid(_fixture) else null
	if is_instance_valid(_fixture):
		_fixture.free()
	_fixture = null
	await process_frame
	check(owned == null or owned.get_ref() == null, "all owned fixture nodes are released on completion/failure")
	print("SINGLEHAND ANGLES: %d checks, %d failures; 64 angles x idle/8 walk phases x 2 parent transforms" % [checks, failures])
	quit(0 if failures == 0 else 1)
