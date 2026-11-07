extends SceneTree

var checks := 0
var failures := 0

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		print("FAIL: ", message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	var player = game.player
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var visual = player.get_node_or_null("VisualController")
	check(visual != null, "real main scene has player visual controller")
	if visual != null:
		await exercise(game, player, visual)
		var old_id: int = game.get_instance_id()
		game.restart()
		await process_frame
		await process_frame
		await process_frame
		game = current_scene
		check(is_instance_valid(game) and game.get_instance_id() != old_id, "real restart replaces whole game scene")
		player = game.player
		visual = player.get_node("VisualController")
		check(visual.animation.get_state() == "idle" and player.weapon.visible and not paused, "real restart restores fresh animation weapon and pause state")
		check(get_nodes_in_group("player").size() == 1 and player.weapon.shot_fired.get_connections().size() == 1, "real restart retains one player and one visual signal binding")
	game.queue_free()
	await process_frame
	var lab = load("res://scenes/protocol_lab.tscn").instantiate()
	root.add_child(lab)
	current_scene = lab
	check(lab.player.get_node("VisualController").animation.is_configured(), "protocol lab inherits real visual player")
	lab.queue_free()
	await process_frame
	print("Player animation integration: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func exercise(game, player, visual) -> void:
	var animation = visual.animation
	check(animation != null and animation.is_configured(), "configured visual")
	check(player.self_modulate.a == 0 and player.modulate.a == 1, "only old root drawing hidden")
	check(player.get_node("GroundShadow") != null and player.get_node("Camera2D") != null, "original shadow and camera retained")
	check(player.weapon.shot_fired.get_connections().filter(func(c): return c.callable.get_object() == visual).size() == 1, "first ready binds shot exactly once")
	check(player.health.changed.get_connections().filter(func(c): return c.callable.get_object() == visual).size() == 1, "first ready binds health exactly once")
	check(animation.get_state() == "idle", "initial health binding is not hit")
	check(player.weapon.state.cancelled.get_connections().size() == 1, "visual preserves original unique weapon cancellation listener")
	var initial_layer: int = player.collision_layer
	var initial_mask: int = player.collision_mask
	var initial_shape: Shape2D = player.get_node("CollisionShape2D").shape
	for action in ["move_up", "move_down"]:
		Input.action_press(action)
		await physics_frame
		await physics_frame
		visual._process(0)
		check(animation.get_state() == "walk" and animation.get_facing() == ("north" if action == "move_up" else "south"), "actual input movement " + action)
		Input.action_release(action)
	await physics_frame
	await physics_frame
	visual._process(0)
	check(animation.get_state() == "idle" and animation.get_facing() == "south", "actual stop preserves facing")
	player.position = Vector2(44, 480)
	Input.action_press("move_left")
	for i in 12:
		await physics_frame
	visual._process(0)
	check(animation.get_state() == "idle", "blocked input uses actual velocity and idles")
	Input.action_release("move_left")
	player.position = Vector2(176, 480)
	await physics_frame
	await physics_frame
	visual._process(0)
	check(player.collision_layer == initial_layer and player.collision_mask == initial_mask and player.get_node("CollisionShape2D").shape == initial_shape, "movement visual preserves collisions")
	Input.action_press("dash")
	await physics_frame
	await physics_frame
	visual._process(0)
	check(player.dash_remaining > 0 and animation.get_state() == "dash", "real dash input drives observed animation")
	Input.action_release("dash")
	player.dash_remaining = 0
	await physics_frame
	await physics_frame
	visual._process(0)
	player.take_damage(0)
	player.take_damage(NAN)
	check(animation.get_state() == "idle", "invalid damage has no visual")
	player.take_damage(1)
	check(animation.get_state() == "hit", "first actual damage observed synchronously")
	animation.advance(1)
	player.health.reset()
	check(animation.get_state() == "idle", "healing is not hit")
	check(player.weapon.try_shoot(), "real first shot succeeds")
	check(animation.get_state() == "shoot", "first shot observed synchronously")
	animation.advance(1)
	check(not player.weapon.try_shoot() and animation.get_state() == "idle", "cooldown failure has no shooting visual")
	player.weapon.state.cooldown = 0
	player.weapon.state.ammo = 0
	check(not player.weapon.try_shoot() and animation.get_state() == "idle", "empty shot has no shooting visual")
	player.set_physics_process(false)
	player.weapon.config = player.weapon.config.duplicate()
	player.weapon.state.config = player.weapon.config
	# The animation layer still supports explicitly configured manual weapons.
	player.weapon.config.uses_energy = false
	player.weapon.config.reload_duration = 4.0
	check(player.weapon.state.start_reload(), "real configured reload starts")
	visual._process(0)
	check(animation.get_state() == "reload" and animation.sprite.frame == 0, "reload starts first frame")
	check(not player.weapon.try_shoot() and animation.get_state() == "reload", "active reload rejects shooting without losing pose")
	player.weapon.tick(3)
	visual._process(3)
	check(animation.get_state() == "reload" and animation.sprite.frame == 1, "reload remains active past original animation duration")
	check(player.weapon.state.reloading and player.weapon.state.ammo == 0, "visual does not complete gameplay reload")
	player.take_damage(1)
	check(animation.get_state() == "hit", "actual hit interrupts reload visual")
	visual._process(0.2)
	check(animation.get_state() == "reload" and animation.sprite.frame == 1, "reload resumes actual phase after hit")
	player.weapon.tick(1)
	check(player.weapon.try_shoot(), "shot succeeds on exact reload completion tick")
	check(animation.get_state() == "shoot", "reload completion shot replaces stale reload before visual process")
	animation.advance(1)
	visual._process(0)
	check(animation.get_state() == "idle" and not player.weapon.state.reloading, "real reload completion settles")
	player.weapon.config.reload_duration = 0.2
	player.weapon.state.ammo = 0
	player.weapon.state.start_reload()
	visual._process(0)
	player.weapon.tick(0.2)
	visual._process(0)
	check(animation.get_state() == "idle", "short configured reload completes without visual tail")
	player.weapon.aim_at(player.global_position + Vector2.UP * 100)
	var rotation_before: float = player.weapon.rotation
	visual._process(0)
	check(player.weapon.show_behind_parent, "north aim puts weapon behind body")
	check(player.weapon.rotation == rotation_before and player.weapon.position == Vector2(0, -8), "visual preserves weapon transform")
	player.weapon.aim_at(player.global_position + Vector2.DOWN * 100)
	visual._process(0)
	check(not player.weapon.show_behind_parent, "south aim puts weapon in front")
	player.dash_remaining = 0.1
	visual._process(0)
	check(animation.get_state() == "dash", "real dash remaining drives dash")
	player.dash_remaining = 0
	visual._process(0)
	check(animation.get_state() == "idle", "dash ends immediately with authoritative state")
	visual._process(0.2)
	check(animation.get_state() == "idle", "finished dash settles")
	player.take_damage(1)
	player.weapon.tick(0.2)
	check(player.weapon.try_shoot() and animation.get_state() == "hit", "successful shot preserves active higher priority hit")
	animation.advance(1)
	player.dash_remaining = 0.1
	visual._process(0)
	player.weapon.tick(0.2)
	check(player.weapon.try_shoot() and animation.get_state() == "dash", "successful shot preserves active authoritative dash")
	player.weapon.tick(0.2)
	player.dash_remaining = 0
	check(player.weapon.try_shoot(), "shot succeeds on exact dash completion tick")
	check(animation.get_state() == "shoot", "dash completion shot replaces stale dash before visual process")
	visual._process(0)
	check(animation.get_state() == "shoot", "visual tick retains dash completion shot")
	animation.advance(1)
	paused = true
	var phase: float = animation.get_phase()
	await process_frame
	await process_frame
	check(animation.get_phase() == phase, "tree pause freezes visual")
	paused = false
	await process_frame
	var outline = player.get_node("OcclusionOutline")
	var frame_outline = outline.get_node_or_null("PlayerFrameOutline")
	check(frame_outline != null and outline.self_modulate.a == 0 and outline.z_index == 80, "original occlusion owns new frame outline")
	if frame_outline != null:
		check(frame_outline.get_frame_outline_pixels().size() > 0, "current alpha frame produces outline")
		var pixels = frame_outline.get_frame_outline_pixels()
		animation.set_motion(Vector2.UP)
		check(frame_outline.get_frame_outline_pixels() != pixels, "outline follows directional atlas frame")
		animation.advance(0.16)
		check(frame_outline.get_frame_outline_pixels() != pixels, "outline follows current walk frame")
		var frame: AtlasTexture = frame_outline.get_outline_frame()
		var image: Image = visual.hold_pose.get_composed_image()
		var region_origin := Vector2i.ZERO
		if image == null:
			image = frame.atlas.get_image()
			region_origin = Vector2i(frame.region.position)
		var pure_contour := true
		for pixel in frame_outline.get_frame_outline_pixels():
			var local: Vector2i = Vector2i(pixel - animation.sprite.offset)
			if Rect2i(0, 0, 48, 48).has_point(local) and image.get_pixelv(region_origin + local).a > 0.1:
				pure_contour = false
		check(pure_contour, "outline draws no opaque body pixels")
		player.position = Vector2(416, 238)
		outline._process(0)
		check(outline.visible and frame_outline.is_visible_in_tree(), "behind real cargo shows frame outline")
		player.position = Vector2(416, 460)
		outline._process(0)
		check(not outline.visible and not frame_outline.is_visible_in_tree(), "in front of real cargo hides frame outline")
	game._stop_combat()
	visual._process(0)
	check(animation.get_state() == "idle", "combat cancel settles idle")
	player.take_damage(1000)
	check(not player.is_physics_processing() and animation.get_state() == "death", "death works after parent physics disabled")
	await create_timer(0.8).timeout
	check(animation.get_state() == "death" and animation.sprite.frame == 3 and not player.weapon.visible, "death completes and locks final frame, hides weapon")
	check(not outline.visible, "death hides original occlusion subtree")
	var fallback_player = load("res://scenes/player.tscn").instantiate()
	var original_visual = fallback_player.get_node("VisualController")
	original_visual.manifest_path = "user://nonexistent-player-integration-manifest.json"
	root.add_child(fallback_player)
	check(fallback_player.self_modulate.a == 1 and not original_visual.is_processing(), "missing manifest preserves old drawing and disables component")
	fallback_player.free()
	# Removing this optional component restores every visual property it owns.
	visual.free()
	check(player.self_modulate.a == 1 and player.weapon.visible and not player.weapon.show_behind_parent and outline.self_modulate.a == 1, "component exit restores original visual properties")
	check(player.weapon.shot_fired.get_connections().is_empty(), "removed component leaves no shot connection")
	var fresh = load("res://scenes/player.tscn").instantiate()
	root.add_child(fresh)
	check(fresh.get_node("VisualController").animation.get_state() == "idle" and fresh.weapon.visible, "new run resets animation and weapon")
	fresh.free()
