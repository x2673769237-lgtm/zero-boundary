extends SceneTree
## Production scene contracts for cosmetic size, attachments and actual muzzle launch.
const SIZES := [0.85, 1.0, 1.4]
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

func freeze(game: Node) -> void:
	game.set_process(false)
	game.player.set_physics_process(false)
	game.player.get_node("VisualController").set_process(false)
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)

func key(code: Key, echo: bool = false, pressed: bool = true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	event.echo = echo
	root.push_input(event, true)

func run() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	freeze(game)
	var player: CharacterBody2D = game.player
	player.global_position = Vector2(544, 480)
	var visual: Node = player.get_node("VisualController")
	check(visual.has_method("set_display_scale") and visual.has_method("get_display_scale"), "production controller exposes display size API")
	if not visual.has_method("set_display_scale") or not visual.has_method("get_display_scale"):
		game.free()
		finish()
		return
	var animation: Node = visual.animation
	var pose: Node = visual.hold_pose
	var weapon: Node2D = player.weapon
	var collision: CollisionShape2D = player.get_node("CollisionShape2D")
	var camera: Camera2D = player.get_node("Camera2D")
	visual._process(0.0)
	var outline: Node2D = player.get_node("OcclusionOutline/PlayerFrameOutline")
	var physical: Transform2D = player.transform
	var collision_transform: Transform2D = collision.transform
	var circle_radius: float = collision.shape.radius
	var camera_transform: Transform2D = camera.transform
	var camera_zoom: Vector2 = camera.zoom
	var collision_layers := Vector2i(player.collision_layer, player.collision_mask)
	check(is_equal_approx(visual.get_display_scale(), 1.0), "new round has original default size")
	check(animation.sprite.scale == Vector2.ONE and pose.body.scale == Vector2.ONE, "default sprite and compositor keep authored size")
	for id: String in ["ar08", "k9"]:
		check(weapon.equip_weapon(id), "equip production firearm " + id)
		weapon.tick(0.2)
		for size: float in SIZES:
			for direction: Vector2 in DIRECTIONS:
				weapon.rotation = direction.angle()
				weapon.recoil = 0.0
				animation.reset_animation()
				animation.set_motion(direction * 100.0)
				animation.advance(0.1875)
				var phase: float = animation.get_locomotion_phase()
				var ammo: int = weapon.state.ammo
				var reserve: int = weapon.state.reserve
				var transform_before: Transform2D = weapon.transform
				check(visual.set_display_scale(size), "accept firearm size %.2f" % size)
				check(is_equal_approx(visual.get_display_scale(), size), "size getter reports accepted value")
				check(weapon.transform.is_equal_approx(transform_before), "size never moves or scales the gameplay weapon node")
				check(weapon.state.ammo == ammo and weapon.state.reserve == reserve and animation.get_locomotion_phase() == phase, "size preserves energy and walking phase")
				var points: Dictionary = weapon.get_grip_points()
				var hands: Dictionary = pose.get_hand_positions()
				for hand: String in ["primary", "support"]:
					check(hands[hand].distance_to(player.to_local(weapon.to_global(points[hand]))) < 0.001, "%s %.2f %s actual glove remains on weapon grip" % [id, size, hand])
				check(pose.hand_overlay.get_overlay_hand_positions() == hands.values(), "overlay gloves follow scaled actor-space sockets")
				check(animation.sprite.scale.is_equal_approx(Vector2.ONE * size) and pose.body.scale.is_equal_approx(Vector2.ONE * size), "original atlas and reconstructed upper body use same scale")
				check(outline.scale.is_equal_approx(Vector2.ONE * size), "occlusion outline follows actual body size")
				var contour: PackedVector2Array = outline.get_frame_outline_pixels()
				check(not contour.is_empty() and outline.to_global(contour[0]).distance_to(pose.body.to_global(contour[0])) < 0.001, "outline and body pixels share the same world transform")
				var muzzle_pixels: Vector2 = weapon.config.muzzle_offset * weapon.config.visual_scale
				if id == "k9":
					muzzle_pixels.x += 8.0
				var expected: Vector2 = player.to_global((Vector2(0, -17) + muzzle_pixels.rotated(direction.angle())) * size)
				check(weapon.get_muzzle_global_position().distance_to(expected) < 0.001, "scaled muzzle matches independent model coordinates")
				weapon.refill_energy()
				weapon.state.cooldown = 0.0
				check(weapon.try_shoot(), "real production weapon fires at scaled size")
				var bullets: Array[Node] = get_nodes_in_group("projectiles")
				check(not bullets.is_empty(), "real shot creates projectile")
				if not bullets.is_empty():
					var bullet: Node2D = bullets.back()
					muzzle_pixels.x -= weapon.config.recoil_pixels
					expected = player.to_global((Vector2(0, -17) + muzzle_pixels.rotated(direction.angle())) * size)
					check(bullet.global_position.distance_to(expected) < 0.001 and bullet.global_position.distance_to(weapon.get_muzzle_global_position()) < 0.001, "real bullet starts at scaled rendered muzzle including shot recoil")
					check(bullet.draw_offset == Vector2.ZERO, "scaled muzzle projectile adds no foot-height offset")
					bullet.free()
	check(weapon.equip_weapon("grenade"), "equip original single-held item")
	for direction: Vector2 in DIRECTIONS:
		for frame_index: int in 4:
			animation.reset_animation()
			animation.set_motion(direction * 100.0)
			animation.advance((float(frame_index) + 0.25) * 0.125)
			visual.set_display_scale(1.0)
			pose.update_pose()
			var original: AtlasTexture = animation.get_locomotion_texture()
			var original_pixels: PackedByteArray = original.atlas.get_image().get_region(Rect2i(original.region)).get_data()
			var original_hands: Dictionary = pose.get_hand_positions()
			for size: float in SIZES:
				check(visual.set_display_scale(size), "accept prop size")
				check(pose.get_composed_image().get_data() == original_pixels and pose.get_arm_points().is_empty(), "all original prop walk frames retain identical RGBA and no gun arms")
				var primary: Vector2 = pose.get_hand_positions().primary
				check(primary.distance_to(original_hands.primary * size) < 0.001, "authored prop socket scales exactly once")
				check(primary.distance_to(player.to_local(weapon.to_global(weapon.get_grip_points().primary))) < 0.001, "prop visually stays attached to existing original glove")
				check(pose.hand_overlay.get_overlay_hand_positions().is_empty(), "single-held item never gains support hand overlay")
				var prop_world: Transform2D = player.global_transform.affine_inverse() * weapon.global_transform * weapon.get_draw_transform()
				check(prop_world.x.distance_to(Vector2.RIGHT * size) < 0.001 and prop_world.y.distance_to(Vector2.DOWN * size) < 0.001, "item pixels remain upright independent of weapon aim")
	check(player.transform == physical and collision.transform == collision_transform and collision.shape.radius == circle_radius, "all display sizes preserve actual actor position and collision shape")
	check(Vector2i(player.collision_layer, player.collision_mask) == collision_layers and camera.transform == camera_transform and camera.zoom == camera_zoom, "collision masks and camera are unchanged")
	check(visual.armor_equipment.equip_armor("urban") and is_equal_approx(visual.get_display_scale(), 1.4) and pose.body.scale.is_equal_approx(Vector2.ONE * 1.4), "armor switch retains chosen display size")
	for invalid: float in [-1.0, 0.0, 0.849, 1.401, INF, -INF, NAN]:
		check(not visual.set_display_scale(invalid) and is_equal_approx(visual.get_display_scale(), 1.4), "invalid size rejected without mutation")
	paused = true
	check(not visual.set_display_scale(1.0) and is_equal_approx(visual.get_display_scale(), 1.4), "paused direct size change rejected")
	key(KEY_0)
	check(is_equal_approx(visual.get_display_scale(), 1.4), "paused actual reset key cannot change size")
	paused = false
	key(KEY_0)
	check(is_equal_approx(visual.get_display_scale(), 1.0), "actual 0 key resets body size")
	key(KEY_EQUAL)
	check(is_equal_approx(visual.get_display_scale(), 1.1), "actual plus key enlarges body")
	key(KEY_EQUAL, true)
	key(KEY_EQUAL, false, false)
	check(is_equal_approx(visual.get_display_scale(), 1.1), "held key repeat and release do not repeat size changes")
	key(KEY_MINUS)
	check(is_equal_approx(visual.get_display_scale(), 1.0), "actual minus key reduces body")
	for index in 10:
		key(KEY_KP_SUBTRACT)
	check(is_equal_approx(visual.get_display_scale(), 0.85), "numpad subtract clamps at minimum")
	for index in 10:
		key(KEY_KP_ADD)
	check(is_equal_approx(visual.get_display_scale(), 1.4), "numpad add clamps at maximum")
	player.take_damage(10000)
	check(animation.get_state() == "death" and not pose.is_holding() and not weapon.visible, "death restores original falling atlas and hides equipped item")
	check(animation.sprite.scale.is_equal_approx(Vector2.ONE * 1.4) and outline.scale.is_equal_approx(Vector2.ONE * 1.4), "death and contour retain display size")
	for phase: float in [0.0, 0.26, 0.51, 0.99]:
		animation.seek_normalized(phase)
		var frame: AtlasTexture = outline.get_outline_frame()
		var pixels: PackedVector2Array = outline.get_frame_outline_pixels()
		check(frame == animation.sprite.sprite_frames.get_frame_texture(animation.sprite.animation, animation.sprite.frame) and not pixels.is_empty(), "each falling frame retains its exact current alpha contour")
		check(outline.to_global(pixels[0]).distance_to(animation.sprite.to_global(pixels[0])) < 0.001, "falling frame outline shares scaled sprite transform")
	check(not visual.set_display_scale(1.0) and is_equal_approx(visual.get_display_scale(), 1.4), "dead player rejects size mutation")
	var old_visual: WeakRef = weakref(visual)
	game.restart()
	await process_frame
	await process_frame
	await process_frame
	game = current_scene
	freeze(game)
	visual = game.player.get_node("VisualController")
	check(old_visual.get_ref() == null and is_equal_approx(visual.get_display_scale(), 1.0), "real scene restart releases old scaled visual and restores original size")
	check(visual.animation.sprite.scale == Vector2.ONE and visual.hold_pose.body.scale == Vector2.ONE and is_equal_approx(game.player.weapon.get_visual_body_scale(), 1.0), "new body weapon and gloves start consistently")
	game.player.weapon.state.cancel()
	check(not visual.set_display_scale(1.2), "terminal combat rejects display size changes")
	game.free()
	await process_frame
	await create_timer(0.12).timeout
	finish()

func finish() -> void:
	print("PLAYER VISUAL SCALE: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
