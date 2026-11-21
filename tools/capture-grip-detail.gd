extends "res://tools/capture-vanguard.gd"
## Sample production pose and draw order after aiming, with a stationary camera.
const ANGLES := [
	[Vector2.LEFT, "向左"],
	[Vector2(-1, 0.16), "向左偏下"],
	[Vector2(-1, -0.16), "向左偏上"],
	[Vector2.RIGHT, "向右"],
	[Vector2.UP, "向上"],
	[Vector2.DOWN, "向下"],
	[Vector2(-1, -1), "左上"],
	[Vector2(1, 1), "右下"],
]

func run() -> void:
	output = ProjectSettings.globalize_path("res://reports/native-detail/gpu")
	var baseline_dir := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
		elif arg.begins_with("--baseline="):
			baseline_dir = arg.trim_prefix("--baseline=")
	check(DirAccess.make_dir_recursive_absolute(output) == OK, "create output directory")
	if not await start_game("scout"):
		await release_game()
		quit(1)
		return
	for armor_id: String in ["scout", "vanguard"]:
		if armor_id == "vanguard":
			check(armor.toggle_vanguard_tryout() and armor.get_armor_id() == armor_id, "use actual trial toggle")
		for gun_index in 2:
			var gun_id: String = WEAPONS[gun_index]
			check(weapon.equip_weapon(gun_id), "equip " + gun_id)
			var images: Array[Image] = []
			var labels: Array[String] = []
			for i in ANGLES.size():
				var dir: Vector2 = ANGLES[i][0].normalized()
				# The muzzle is offset from the feet. Aim from the physical muzzle
				# until its direction converges, including the exactly horizontal case.
				for align in 4:
					weapon.aim_at(weapon.get_muzzle_global_position() + dir * 320)
				visual._process(0.0)
				game.hud._process(0.0)
				validate_pose(armor_id + "/" + gun_id + "/" + str(i))
				check(Vector2.RIGHT.rotated(weapon.rotation).dot(dir) > 0.9999, "capture requested angle")
				var full_name := "gameplay-left.png" if armor_id == "scout" and gun_index == 0 and i == 1 else ""
				var cropped: Image = await capture(full_name)
				images.append(cropped)
				labels.append("%s · %s · %s" % [armor.get_display_name(), WEAPON_LABELS[gun_index], ANGLES[i][1]])
			var name_prefix := armor_id + "-" + gun_id
			await save_grid(images, labels, name_prefix + "-grips.png")
			if armor_id == "scout":
				if baseline_dir.is_empty():
					check(images[1].save_png(output.path_join(name_prefix + "-left.png")) == OK, "save comparison input")
				else:
					var before := Image.load_from_file(baseline_dir.path_join(name_prefix + "-left.png"))
					check(before != null and before.get_size() == images[1].get_size(), "identical camera and crop size")
					if before != null:
						var pair: Array[Image] = [before, images[1]]
						var pair_labels: Array[String] = ["修改前 · " + WEAPON_LABELS[gun_index], "修改后 · " + WEAPON_LABELS[gun_index]]
						await save_grid(pair, pair_labels, name_prefix + "-before-after.png", 2)
	await release_game()
	print("GRIP DETAIL GPU: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
