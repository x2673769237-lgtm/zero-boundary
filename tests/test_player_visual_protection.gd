extends SceneTree
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: " + label)

func run() -> void:
	var guard_path := "res://tests/player_visual_scene_guard.gd"
	check(FileAccess.file_exists(guard_path), "bounded visual scene guard exists")
	if failures:
		finish()
		return
	var guard = load(guard_path)
	var baseline: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://reports/m02/protected-baseline.json"))
	var original_hash := ""
	for item: Dictionary in baseline.files:
		if String(item.path).replace("\\", "/") == "scenes/player.tscn":
			original_hash = item.sha256
	var legacy_path := "res://reports/player-integration/legacy-player-scene.txt"
	check(FileAccess.get_sha256(legacy_path).to_upper() == original_hash.to_upper(), "legacy fixture retains original historical SHA256")
	var current := FileAccess.get_file_as_string("res://scenes/player.tscn")
	check(current.contains("VisualController"), "real player scene includes visual component")
	check(guard.matches_legacy_or_visual_only(current, original_hash), "visual-only injection accepted against unchanged historical hash")
	check(guard.matches_legacy_or_visual_only(FileAccess.get_file_as_string(legacy_path), original_hash), "historical scene still accepted")
	check(not guard.matches_legacy_or_visual_only(current.replace("radius = 9.0", "radius = 10.0"), original_hash), "collision changes are rejected")
	check(not guard.matches_legacy_or_visual_only(current.replace("scripts/actors/player.gd", "scripts/actors/enemy.gd"), original_hash), "root behavior replacement rejected")
	check(not guard.matches_legacy_or_visual_only(current.replace("type=\"CharacterBody2D\"", "type=\"Node2D\""), original_hash), "physics root replacement rejected")
	check(not guard.matches_legacy_or_visual_only(current.replace("player_visual_controller.gd", "player_animation_preview.gd"), original_hash), "wrong component rejected")
	check(not guard.matches_legacy_or_visual_only(current + "\n[node name=\"Extra\" type=\"Node2D\" parent=\".\"]\n", original_hash), "extra children rejected")
	check(not guard.matches_legacy_or_visual_only(current.replace("load_steps=4", "load_steps=5"), original_hash), "unexpected resources rejected")
	check(not guard.matches_legacy_or_visual_only(current.replace("script = ExtResource(\"2_visual\")", "script = ExtResource(\"1\")"), original_hash), "child script substitution rejected")
	finish()

func finish() -> void:
	print("PLAYER VISUAL PROTECTION: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
