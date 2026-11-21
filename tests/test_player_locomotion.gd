extends SceneTree
## Regression: upper-body actions must never replace or rewind moving boot frames.
const ANIMATION = preload("res://scripts/animation/player_animation.gd")
var checks := 0
var failures := 0

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		print("FAIL: ", message)

func _initialize() -> void:
	call_deferred("run")

func has_locomotion_api(actor) -> bool:
	for method in ["get_locomotion_texture", "get_locomotion_phase", "get_locomotion_frame", "is_locomoting"]:
		if not actor.has_method(method):
			return false
	return true

func run() -> void:
	var actor = ANIMATION.new()
	check(has_locomotion_api(actor), "independent locomotion sampling API exists")
	if has_locomotion_api(actor):
		check(actor.get_locomotion_texture() == null and not actor.is_locomoting(), "unconfigured locomotion is safe")
		root.add_child(actor)
		actor.set_process(false)
		check(actor.configure_from_manifest(), "real atlas configures")
		test_independent_actions(actor)
		test_stop_direction_and_guards(actor)
		await test_pause_and_death(actor)
		await test_manifest_timing()
	actor.free()
	await test_real_main_reload()
	print("Player locomotion: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func test_independent_actions(actor) -> void:
	actor.set_motion(Vector2.RIGHT * 100)
	actor.advance(0.13)
	check(actor.is_locomoting() and actor.get_locomotion_frame() == 1, "actual motion advances walk at manifest fps")
	check(is_equal_approx(actor.get_locomotion_phase(), 0.13), "locomotion phase is measured in seconds")
	for action in ["shoot", "reload", "hit", "dash"]:
		actor.reset_animation()
		actor.set_motion(Vector2.RIGHT * 100)
		actor.advance(0.13)
		check(actor.play_action(action, "north"), "upper action starts " + action)
		check(is_equal_approx(actor.get_locomotion_phase(), 0.13), "upper action retains walk phase " + action)
		var frame: AtlasTexture = actor.get_locomotion_texture()
		check(frame.region == Rect2(48, 144, 48, 48) and frame.atlas.resource_path.ends_with("/walk.png"), "upper action still samples east walk atlas " + action)
		actor.advance(0.04)
		check(actor.get_state() == action and is_equal_approx(actor.get_locomotion_phase(), 0.17), "walk clock advances during upper action " + action)
	actor.reset_animation()
	actor.set_motion(Vector2.RIGHT)
	actor.advance(0.0625)
	var signatures := {}
	for i in range(12):
		actor.play_action("reload", "north", true)
		actor.seek_normalized(0.2)
		actor.advance(0.125)
		var frame: AtlasTexture = actor.get_locomotion_texture()
		signatures[frame.region] = true
		check(actor.get_state() == "reload" and actor.is_locomoting(), "repeated reload keeps moving legs %d" % i)
		check(is_equal_approx(actor.get_locomotion_phase(), fposmod(0.0625 + (i + 1) * 0.125, 0.5)), "forced reload and authoritative seek never reset walk clock %d" % i)
	check(signatures.size() == 4, "all four walk textures continue across three reload cycles")
	var phase: float = actor.get_locomotion_phase()
	actor.seek_normalized(0.95)
	actor.settle_motion()
	check(actor.get_locomotion_phase() == phase and actor.get_state() == "walk", "settling and seeking preserve independent clock")

func test_stop_direction_and_guards(actor) -> void:
	actor.reset_animation()
	actor.set_motion(Vector2.LEFT * 100)
	actor.advance(0.2)
	actor.play_action("reload", "north")
	check(actor.get_facing() == "north" and actor.get_locomotion_texture().region.position.y == 96, "action aim cannot rotate west-facing legs")
	actor.set_motion(Vector2(-1, -1))
	check(actor.get_locomotion_texture().region.position.y == 96, "diagonal tie keeps last lower-body direction")
	actor.set_motion(Vector2.UP * 100)
	check(actor.get_locomotion_texture().region.position.y == 48 and is_equal_approx(actor.get_locomotion_phase(), 0.2), "turn changes lower-body row without resetting step")
	actor.set_motion(Vector2.ZERO)
	var phase: float = actor.get_locomotion_phase()
	var idle: AtlasTexture = actor.get_locomotion_texture()
	check(not actor.is_locomoting() and actor.get_locomotion_frame() == 0 and idle.region == Rect2(0, 48, 48, 48) and idle.atlas.resource_path.ends_with("/actions.png"), "stopping during reload selects correct idle legs")
	actor.advance(0.4)
	check(actor.get_state() == "reload" and actor.get_locomotion_phase() == phase, "stopped reload freezes lower-body clock only")
	actor.set_motion(Vector2.UP)
	actor.advance(0.0625)
	check(is_equal_approx(actor.get_locomotion_phase(), 0.2625) and actor.get_locomotion_frame() == 2, "resumed movement continues the saved walk cycle")
	phase = actor.get_locomotion_phase()
	for delta in [-1.0, NAN, INF, -INF]:
		actor.advance(delta)
	check(actor.get_locomotion_phase() == phase, "negative and nonfinite delta cannot change walk clock")
	actor.set_motion(Vector2(NAN, 0))
	actor.set_motion(Vector2(INF, 0))
	check(actor.is_locomoting() and actor.get_locomotion_texture().region.position.y == 48, "invalid motion preserves last valid locomotion")
	actor.advance(1.7976931348623157e308)
	check(is_finite(actor.get_locomotion_phase()) and actor.get_locomotion_phase() >= 0.0 and actor.get_locomotion_phase() < 0.5 and actor.get_locomotion_frame() < 4, "largest finite delta cannot overflow looping walk clock")

func test_pause_and_death(actor) -> void:
	actor.reset_animation()
	actor.set_motion(Vector2.DOWN)
	actor.advance(0.2)
	actor.set_process(true)
	paused = true
	var phase: float = actor.get_locomotion_phase()
	await process_frame
	await process_frame
	check(actor.get_locomotion_phase() == phase, "scene-tree pause freezes independent locomotion")
	actor.set_process(false)
	paused = false
	actor.play_action("death", "south")
	actor.set_motion(Vector2.RIGHT)
	actor.advance(10)
	check(not actor.is_locomoting() and actor.get_locomotion_phase() == phase, "death freezes walk clock and ignores subsequent motion")
	var dead: AtlasTexture = actor.get_locomotion_texture()
	check(dead == actor.sprite.sprite_frames.get_frame_texture("death_south", 3) and actor.get_locomotion_frame() == 3, "death safely samples held death frame instead of living legs")
	actor.reset_animation()
	check(actor.get_locomotion_phase() == 0.0 and actor.get_locomotion_frame() == 0 and not actor.is_locomoting(), "reset clears clock and death lock")
	check(actor.get_locomotion_texture().region == Rect2(0, 0, 48, 48), "reset restores south idle lower body")

func test_manifest_timing() -> void:
	var path := "user://player-locomotion-manifest-%d.json" % Time.get_ticks_usec()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ANIMATION.MANIFEST))
	data.states.walk.fps = 5.0
	for loop in [true, false]:
		data.states.walk.loop = loop
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(data))
		file.close()
		var actor = ANIMATION.new()
		check(actor.configure_from_manifest(path), "custom walk timing configures")
		actor.set_motion(Vector2.RIGHT)
		actor.advance(0.21)
		check(actor.get_locomotion_frame() == 1 and is_equal_approx(actor.get_locomotion_phase(), 0.21), "walk sampling uses configured fps")
		actor.advance(0.8)
		check(actor.get_locomotion_frame() == (1 if loop else 3) and is_equal_approx(actor.get_locomotion_phase(), 0.21 if loop else 0.8), "walk clock obeys configured loop flag")
		actor.free()
	DirAccess.remove_absolute(path)

func boots(pose) -> PackedByteArray:
	return pose.get_composed_image().get_region(Rect2i(0, 34, 48, 14)).get_data()

func test_real_main_reload() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var player = game.player
	var visual = player.get_node("VisualController")
	var animation = visual.animation
	var pose = visual.hold_pose
	visual.set_process(false)
	player.position = Vector2(100, 480)
	var weapon = player.weapon
	weapon.config = weapon.config.duplicate()
	weapon.state.config = weapon.config
	# Retain the explicit manual-reload locomotion regression for legacy configs.
	weapon.config.uses_energy = false
	weapon.config.reload_duration = 4.0
	weapon.state.ammo = 0
	check(weapon.state.start_reload(), "real main gameplay reload begins")
	Input.action_press("move_right")
	await physics_frame
	await physics_frame
	var signatures: Array[PackedByteArray] = []
	var frames := {}
	for i in range(8):
		await physics_frame
		visual._process(0.125)
		var pixels := boots(pose)
		if not signatures.has(pixels):
			signatures.append(pixels)
		check(player.get_real_velocity().x > 0 and animation.get_state() == "reload" and weapon.state.reloading, "actual moving reload remains authoritative %d" % i)
		if has_locomotion_api(animation):
			frames[animation.get_locomotion_texture().region] = true
	check(signatures.size() >= 3, "real reload compositor keeps changing boots across multiple walk frames")
	if has_locomotion_api(animation):
		check(frames.size() == 4, "real moving reload samples all four walk textures")
	Input.action_release("move_right")
	await physics_frame
	await physics_frame
	visual._process(0)
	var stopped: PackedByteArray = boots(pose)
	if has_locomotion_api(animation):
		var phase: float = animation.get_locomotion_phase()
		var idle: AtlasTexture = animation.get_locomotion_texture()
		var expected: PackedByteArray = idle.atlas.get_image().get_region(Rect2i(int(idle.region.position.x), int(idle.region.position.y) + 34, 48, 14)).get_data()
		check(not animation.is_locomoting() and idle.atlas.resource_path.ends_with("/actions.png") and stopped == expected, "stopping mid-reload restores exact idle boot pixels")
		visual._process(0.2)
		check(animation.get_state() == "reload" and animation.get_locomotion_phase() == phase and boots(pose) == stopped, "stationary reload keeps idle feet and frozen clock")
		Input.action_press("move_right")
		await physics_frame
		await physics_frame
		visual._process(0.125)
		visual.set_process(true)
		paused = true
		phase = animation.get_locomotion_phase()
		var remaining: float = weapon.state.reload_remaining
		await process_frame
		await process_frame
		check(animation.get_locomotion_phase() == phase and weapon.state.reload_remaining == remaining, "main pause freezes gameplay reload and independent walk clock")
		visual.set_process(false)
		paused = false
		Input.action_release("move_right")
		player.take_damage(1000)
		visual._process(1)
		check(animation.get_state() == "death" and not animation.is_locomoting() and animation.get_locomotion_phase() == phase and not pose.is_holding(), "main death stops leg composition and freezes movement clock")
		check(animation.get_locomotion_frame() == 3 and animation.get_locomotion_texture().atlas.resource_path.ends_with("/death.png"), "main death holds original final full-body atlas")
	game.queue_free()
	await process_frame
