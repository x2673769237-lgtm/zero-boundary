extends SceneTree
const CAMERA_KEYS: Array[String] = ["position", "rotation", "zoom", "offset", "enabled", "anchor_mode", "ignore_rotation", "process_callback", "limit_left", "limit_top", "limit_right", "limit_bottom", "limit_smoothed", "position_smoothing_enabled", "position_smoothing_speed", "rotation_smoothing_enabled", "rotation_smoothing_speed", "drag_horizontal_enabled", "drag_vertical_enabled", "drag_left_margin", "drag_right_margin", "drag_top_margin", "drag_bottom_margin"]
const DISPLAY_KEYS: Array[String] = ["window/size/viewport_width", "window/size/viewport_height", "window/size/window_width_override", "window/size/window_height_override", "window/stretch/mode", "textures/canvas_textures/default_texture_filter", "2d/snap/snap_2d_transforms_to_pixel"]
const CAMERA_BASELINE: String = "res://reports/m02/camera-baseline.json"
const SUPPLY_WIRING := "\tif scene_file_path == \"res://scenes/main.tscn\":\n\t\tadd_child(preload(\"res://scripts/world/energy_supply.gd\").new())\n"
var checks: int = 0
var failures: int = 0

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
	var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://reports/m02/protected-baseline.json"))
	for item: Dictionary in record.files:
		var path: String = "res://" + String(item.path).replace("\\", "/")
		var matches_legacy: bool = FileAccess.get_sha256(path).to_upper() == String(item.sha256).to_upper()
		if not matches_legacy and path == "res://scenes/player.tscn":
			# 2026-11-07: user-authorized visual child only. Reverse that exact
			# injection and compare the unchanged historical hash, never re-record it.
			matches_legacy = preload("res://tests/player_visual_scene_guard.gd").matches_legacy_or_visual_only(FileAccess.get_file_as_string(path), String(item.sha256))
		if not matches_legacy and path == "res://scripts/game.gd":
			var source := FileAccess.get_file_as_string(path)
			matches_legacy = source.count(SUPPLY_WIRING) == 1 and source.replace(SUPPLY_WIRING, "").sha256_text().to_upper() == String(item.sha256).to_upper()
		check(matches_legacy, "受保护文件保持（玩家视觉和能量补给接入按精确例外验证）：" + path)
	if failures > 0:
		_finish()
		return
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await physics_frame
	await physics_frame
	var camera: Camera2D = game.player.get_node("Camera2D")
	var current: Dictionary = {"camera": {}, "display": {}}
	for key: String in CAMERA_KEYS:
		current.camera[key] = var_to_str(camera.get(key))
	for key: String in DISPLAY_KEYS:
		var section: String = "display/" if key.begins_with("window/") else "rendering/"
		current.display[key] = var_to_str(ProjectSettings.get_setting(section + key))
	if "--record-camera" in OS.get_cmdline_user_args():
		# 仅显式记录；以上14份源码必须先与M02初始哈希一致。
		var file: FileAccess = FileAccess.open(CAMERA_BASELINE, FileAccess.WRITE)
		file.store_string(JSON.stringify(current, "\t"))
		file.close()
		print("RECORDED CAMERA: ", CAMERA_BASELINE)
	else:
		check(FileAccess.file_exists(CAMERA_BASELINE), "摄像机基线存在")
		if FileAccess.file_exists(CAMERA_BASELINE):
			var original: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CAMERA_BASELINE))
			for key: String in CAMERA_KEYS:
				check(current.camera[key] == original.camera[key], "Camera2D保持：" + key)
			for key: String in DISPLAY_KEYS:
				check(current.display[key] == original.display[key], "显示设置保持：" + key)
	game.queue_free()
	await process_frame
	_finish()

func _finish() -> void:
	print("M02 PROTECTION: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
