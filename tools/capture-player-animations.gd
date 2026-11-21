extends SceneTree
## Real GPU viewport captures of our independent scene; no desktop/UI automation.
const FACES := ["south", "north", "west", "east"]
const ACTIONS := ["idle", "walk", "shoot", "reload", "hit", "dash", "death"]
var checks := 0
var failures := 0
var preview: Node
var gpu_folder := ""
var gif_folder := ""

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	gpu_folder = ProjectSettings.globalize_path("res://reports/player-animations/gpu")
	gif_folder = ProjectSettings.globalize_path("res://.tools/animation-gif-frames")
	check(DirAccess.make_dir_recursive_absolute(gpu_folder) == OK, "GPU directory")
	check(DirAccess.make_dir_recursive_absolute(gif_folder) == OK, "GIF sample directory")
	var scene: PackedScene = load("res://scenes/player_animation_preview.tscn")
	check(scene != null, "independent preview scene")
	if scene == null:
		quit(1)
		return
	preview = scene.instantiate()
	root.add_child(preview)
	current_scene = preview
	await process_frame
	await process_frame
	# Deterministic sampling of our animation nodes only, independent of user input.
	preview.set_process(false)
	for child: Node in preview.get_children():
		child.set_process(false)
	preview.set_demo_facing("south")
	preview.set_demo_action("walk")
	await _capture(gpu_folder.path_join("overview.png"))
	for face: String in FACES:
		for action: String in ACTIONS:
			_select(action, face)
			preview.actor.advance(0.9 if action == "death" else 0.04)
			check(preview.actor.get_state() == action, "selected " + action + " / " + face)
			await _capture(gpu_folder.path_join(face + "-" + action + ".png"))
	for index in 32:
		var face: String = FACES[index / 8]
		_select("walk", face)
		preview.actor.advance(float(index % 8) / 16.0)
		# Keep the four scale comparison rows moving in the GIF too.
		for child: Node in preview.get_children():
			if child != preview.actor and child.has_method("advance"):
				child.advance(1.0 / 16.0)
		await _capture(gif_folder.path_join("walk-%03d.png" % index))
	preview.queue_free()
	await process_frame
	print("PLAYER ANIMATION GPU: %d checks, %d failures; 29 screenshots + 32 GIF frames" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _select(action: String, face: String) -> void:
	# Reset transient muzzle/hit/dash feedback too; frozen captures must not
	# inherit effects from the preceding action or direction.
	preview._reset()
	preview.actor.set_process(false)
	preview.set_demo_facing(face)
	preview.set_demo_action(action)
	preview.queue_redraw()

func _capture(path: String) -> void:
	preview.queue_redraw()
	await RenderingServer.frame_post_draw
	var frame: Image = root.get_texture().get_image()
	check(frame != null and frame.get_width() == 1280 and frame.get_height() == 720, "GPU 1280x720 viewport")
	if frame != null:
		check(frame.save_png(path) == OK, "saved " + path.get_file())
