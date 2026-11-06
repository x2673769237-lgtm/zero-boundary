extends SceneTree
## GPU evidence for the independent specimen, not for gameplay or finished art.
var checks: int = 0
var failures: int = 0
var expected_size := Vector2i(1280,720)

func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument == "--size=960x540":
			expected_size = Vector2i(960,540)
		elif argument == "--size=1600x900":
			expected_size = Vector2i(1600,900)
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _run() -> void:
	var preview: Node = load("res://scenes/art_preview.tscn").instantiate()
	root.add_child(preview)
	current_scene = preview
	check(preview.get_contract().get("stage") == "M04.1", "GPU preview reads the engineering manifest")
	check(root.get_camera_2d() == null, "GPU specimen has no camera")
	for entry: Array in [[0,0,"north.png"],[0,1,"south.png"],[3,2,"cargo-04-compare.png"]]:
		check(preview.select_cargo(entry[0]) and preview.set_case(entry[1]), "GPU selects specimen " + entry[2])
		await create_timer(0.4).timeout
		await _capture(entry[2])
	preview.set_guides(false)
	preview.set_neon(false)
	await process_frame
	await _capture("guides-off.png")
	preview.queue_free()
	await process_frame
	print("M04 GPU: %d checks, %d failures" % [checks,failures])
	quit(0 if failures == 0 else 1)

func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var suffix: String = "gpu" if expected_size == Vector2i(1280,720) else "gpu-%dx%d" % [expected_size.x,expected_size.y]
	var folder: String = ProjectSettings.globalize_path("res://reports/m04.1/" + suffix)
	var error: Error = DirAccess.make_dir_recursive_absolute(folder)
	check(error == OK, "GPU output directory is available")
	if error != OK:
		return
	var frame: Image = root.get_texture().get_image()
	check(frame.get_width() == expected_size.x and frame.get_height() == expected_size.y, "GPU window size is %dx%d" % [expected_size.x,expected_size.y])
	check(frame.save_png(folder.path_join(filename)) == OK, "GPU screenshot saved: " + filename)
