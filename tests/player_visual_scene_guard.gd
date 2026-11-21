extends RefCounted
## Authorize exactly one reversible visual child; retain the historical hash.
static func matches_legacy_or_visual_only(scene_text: String, legacy_sha256: String) -> bool:
	if scene_text.sha256_text().to_upper() == legacy_sha256.to_upper():
		return true
	var eol := "\r\n" if scene_text.contains("\r\n") else "\n"
	var header := "[gd_scene load_steps=4 format=3]"
	var resource := "[ext_resource type=\"Script\" path=\"res://scripts/animation/player_visual_controller.gd\" id=\"2_visual\"]" + eol
	var child := eol + "[node name=\"VisualController\" type=\"Node2D\" parent=\".\"]" + eol + "script = ExtResource(\"2_visual\")" + eol
	if not scene_text.begins_with(header + eol) or scene_text.count(resource) != 1 or scene_text.count(child) != 1 or not scene_text.ends_with(child):
		return false
	var legacy := scene_text.replace(resource, "").replace(child, "").replace(header, "[gd_scene load_steps=3 format=3]")
	return legacy.sha256_text().to_upper() == legacy_sha256.to_upper()
