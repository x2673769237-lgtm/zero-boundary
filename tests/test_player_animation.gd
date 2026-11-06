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
	var path := "res://scripts/animation/player_animation.gd"
	check(FileAccess.file_exists(path), "animation player exists")
	check(FileAccess.file_exists("res://art/protagonist/animations/manifest.json"), "animation manifest exists")
	if not FileAccess.file_exists(path) or not FileAccess.file_exists("res://art/protagonist/animations/manifest.json"):
		finish()
		return
	var script = load(path)
	check(script != null, "animation script loads")
	if script == null:
		finish()
		return
	var actor = script.new()
	root.add_child(actor)
	actor.set_process(false)
	var configured: bool = actor.configure_from_manifest()
	check(configured,	"manifest	configures")
	if not configured:
		actor.free()
		finish()
		return
	var frames: SpriteFrames = actor.sprite.sprite_frames
	check(frames.get_animation_names().size() == 28, "all seven states have four facings")
	for face in ["south", "north", "west", "east"]:
		check(frames.get_frame_count("walk_" + face) == 4, "four walk frames " + face)
		check(frames.get_frame_count("shoot_" + face) == 2, "two shooting frames " + face)
		check(not frames.get_animation_loop("death_" + face), "death does not loop " + face)
	var expected := {"idle": 1, "walk": 4, "shoot": 2, "reload": 2, "hit": 1, "dash": 1, "death": 4}
	for state in expected:
		for face in ["south", "north", "west", "east"]:
			var name: String = state + "_" + face
			check(frames.get_frame_count(name) == expected[state], "exact frame count " + name)
			for frame in frames.get_frame_count(name):
				var texture: AtlasTexture = frames.get_frame_texture(name, frame)
				check(texture.region.size == Vector2(48, 48), "48 pixel cell " + name)
				check(Rect2(Vector2.ZERO, texture.atlas.get_size()).encloses(texture.region), "cell in atlas bounds " + name)
	var back: AtlasTexture = frames.get_frame_texture("walk_north", 0)
	check(back.region == Rect2(0, 48, 48, 48), "north uses real back row")
	check(actor.sprite.offset == Vector2(-24, -36), "foot anchor")
	actor.set_motion(Vector2(0, -1))
	actor.advance(0.2)
	var phase: float = actor.get_phase()
	actor.set_motion(Vector2(0, -1))
	check(is_equal_approx(phase, actor.get_phase()), "continuous movement retains progress")
	actor.set_motion(Vector2(1, 0))
	check(is_equal_approx(phase, actor.get_phase()), "turn retains walk progress")
	actor.set_motion(Vector2(1, 1))
	check(actor.get_facing() == "east", "diagonal tie retains last face")
	actor.play_action("reload")
	check(not actor.play_action("shoot"), "shoot cannot interrupt reload")
	check(actor.play_action("dash"), "dash interrupts reload")
	check(actor.play_action("hit"), "hit interrupts dash")
	check(not actor.play_action("dash", "south", true), "force cannot bypass priority")
	actor.advance(0.13)
	check(actor.get_state() == "walk", "one shot returns to most recent movement")
	actor.play_action("shoot")
	actor.set_motion(Vector2.ZERO)
	actor.advance(0.13)
	check(actor.get_state() == "idle", "stopping during action returns idle")
	actor.play_action("death")
	actor.advance(20.0)
	check(actor.get_state() == "death" and actor.sprite.frame == 3, "death holds last frame")
	check(not actor.play_action("hit", "south", true), "death remains locked even for forced hit")
	actor.set_motion(Vector2.UP)
	check(actor.get_state() == "death", "motion cannot unlock death")
	actor.reset_animation()
	check(actor.get_state() == "idle" and actor.get_facing() == "south", "reset clears death and facing")
	check(not actor.play_action("unknown"), "unknown action rejected")
	check(not actor.play_action("walk", "diagonal"), "unknown facing rejected")
	phase = actor.get_phase()
	actor.advance(-1.0)
	actor.advance(NAN)
	actor.advance(INF)
	actor.set_motion(Vector2(NAN, 0))
	check(actor.get_phase() == phase and actor.get_state() == "idle", "invalid timing and motion leave state intact")
	actor.set_motion(Vector2.RIGHT)
	actor.set_process(true)
	paused = true
	phase = actor.get_phase()
	await process_frame
	await process_frame
	check(actor.get_phase() == phase, "tree pause freezes animator")
	paused = false
	actor.queue_free()
	await process_frame
	check(not is_instance_valid(actor), "animator releases cleanly")
	var preview = load("res://scenes/player_animation_preview.tscn").instantiate()
	root.add_child(preview)
	await process_frame
	preview.set_demo_state("walk", "north", 2)
	check(preview.actor.get_state() == "walk" and preview.actor.get_facing() == "north" and preview.actor.sprite.frame == 2, "capture API selects exact back walk frame")
	var move_key := InputEventKey.new()
	move_key.physical_keycode = KEY_W
	move_key.pressed = true
	preview._input(move_key)
	preview._process(0.0)
	check(preview.actor.get_state() == "idle", "keyboard reclaims motion after demonstration selection")
	preview.set_demo_action("death")
	check(preview.actor.get_state() == "death", "preview demonstration interface")
	var pause_key := InputEventKey.new()
	pause_key.physical_keycode = KEY_P
	pause_key.pressed = true
	preview._input(pause_key)
	check(paused, "preview P key pauses tree")
	preview.queue_free()
	await process_frame
	check(not paused and not is_instance_valid(preview), "preview cleanup releases pause and nodes")
	await test_missing_resources(script)
	finish()

func finish() -> void:
	print("Player animations: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)



func test_missing_resources(script: Script) -> void:
	var scene = load("res://scenes/player_animation_preview.tscn")
	var preview = scene.instantiate()
	var injectable := false
	for property in preview.get_property_list():
		if property.name == "manifest_path":
			injectable = true
	check(injectable, "preview exposes manifest path for recoverable resource failure")
	preview.free()
	if not injectable:
		return
	var original: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/protagonist/animations/manifest.json"))
	var bad_atlas: Dictionary = original.duplicate(true)
	# Missing-resource fixtures live in user://, outside the real project assets.
	bad_atlas.atlases.walk = "user://animation-absent-atlas-%d.png" % Time.get_ticks_usec()
	var bad_state: Dictionary = original.duplicate(true)
	bad_state.states.walk = []
	var bad_columns: Dictionary = original.duplicate(true)
	bad_columns.states.walk.columns = "invalid"
	var bad_fps: Dictionary = original.duplicate(true)
	bad_fps.states.walk.fps = "eight"
	var bad_column_value: Dictionary = original.duplicate(true)
	bad_column_value.states.walk.columns = ["zero"]
	var bad_atlas_type: Dictionary = original.duplicate(true)
	bad_atlas_type.atlases.walk = 42
	var cases := ["user://missing-animation-manifest.json", "user://animation-bad-atlas.json", "user://animation-bad-state.json", "user://animation-bad-columns.json", "user://animation-invalid-json.json", "user://animation-bad-fps.json", "user://animation-bad-column-value.json", "user://animation-bad-atlas-type.json"]
	var contents := ["", JSON.stringify(bad_atlas), JSON.stringify(bad_state), JSON.stringify(bad_columns), "{bad-json", JSON.stringify(bad_fps), JSON.stringify(bad_column_value), JSON.stringify(bad_atlas_type)]
	for i in range(1, cases.size()):
		var file := FileAccess.open(cases[i], FileAccess.WRITE)
		file.store_string(contents[i])
		file.close()
	for path in cases:
		var fresh = script.new()
		check(not fresh.configure_from_manifest(path), "invalid resource rejected " + path)
		check(not fresh.is_configured() and fresh.sprite == null, "failure leaves fresh player safely unconfigured")
		fresh.set_motion(Vector2.RIGHT)
		fresh.advance(0.5)
		fresh.free()
		var valid = script.new()
		check(valid.configure_from_manifest(), "valid control configures")
		valid.play_action("walk", "north")
		valid.advance(0.2)
		var old_frames: SpriteFrames = valid.sprite.sprite_frames
		check(not valid.configure_from_manifest(path), "invalid replacement rejected")
		check(valid.is_configured() and valid.sprite.sprite_frames == old_frames and valid.get_state() == "walk" and valid.get_facing() == "north" and is_equal_approx(valid.get_phase(), 0.2), "bad replacement preserves working configuration and phase")
		valid.free()
		preview = scene.instantiate()
		preview.manifest_path = path
		root.add_child(preview)
		await process_frame
		await process_frame
		check(not preview.get_load_error().is_empty(), "resource failure has readable UI status")
		check(not preview.is_processing() and not preview.is_processing_input() and preview.get_child_count() == 0, "failure disables input and all actor nodes")
		preview.set_demo_action("shoot")
		preview.set_demo_state("walk", "north", 2)
		preview.set_demo_facing("east")
		check(not paused, "failed preview cannot alter pause state")
		preview.queue_free()
		await process_frame
	for i in range(1, cases.size()):
		DirAccess.remove_absolute(cases[i])
