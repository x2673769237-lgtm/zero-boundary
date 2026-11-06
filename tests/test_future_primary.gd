extends SceneTree
var checks := 0
var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)
func _run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.player.set_physics_process(false)
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var gun = game.player.weapon
	var blueprint: Resource = load("res://resources/weapons/ar08_rift_rifle.tres")
	check(gun.config != blueprint and gun.config.weapon_id == blueprint.weapon_id and gun.config.weapon_texture == blueprint.weapon_texture, "default primary uses isolated tuning with the authored blueprint's exact texture")
	var texture: Texture2D = gun.config.weapon_texture
	check(texture != null and texture.resource_path == "res://art/weapons/ar08-rift-rifle.png", "held primary uses the actual delivered PNG instead of procedural rectangles")
	if texture != null:
		var image := texture.get_image()
		var reference: Texture2D = load("res://art/weapons/ar08-rift-rifle.png")
		check(image.get_data() == reference.get_image().get_data(), "production gun and standalone artwork have identical RGBA pixels")
		check(image.get_size() == Vector2i(64, 24) and gun.get_visual_scale() == 1.0, "native compact sprite remains one logical pixel per artwork pixel")
		var occupied := 0
		var bounded := true
		var binary_alpha := true
		for y in image.get_height():
			for x in image.get_width():
				var alpha: float = image.get_pixel(x, y).a
				binary_alpha = binary_alpha and (alpha == 0.0 or alpha == 1.0)
				if alpha > 0.0:
					occupied += 1
					bounded = bounded and Rect2i(4, 4, 24, 9).has_point(Vector2i(x, y))
		check(bounded and binary_alpha and occupied > 60, "rifle stays within its 24x9 silhouette and binary transparent margins")
		for grip in [gun.config.primary_grip, gun.config.support_grip]:
			check(image.get_pixelv(Vector2i(grip + gun.config.texture_pivot)).a == 1.0, "calibrated hand anchor reaches an actual opaque gun pixel")
		var muzzle := Vector2i(gun.config.muzzle_offset + gun.config.texture_pivot)
		check(image.get_pixelv(muzzle).a == 0.0 and image.get_pixelv(muzzle + Vector2i.LEFT).a == 1.0, "muzzle endpoint is exactly one pixel beyond the drawn barrel tip")
	check(gun.state.ammo == 30 and gun.state.reserve == 120 and gun.config.damage == 25.0 and gun.config.fire_rate == 8.0, "new primary retains original rifle combat tuning")
	var state = gun.state
	check(gun.equip_weapon("k9") and gun.get_grip_profile() == "pistol" and gun.get_visual_scale() == 0.65, "pistol retains two-hand classification and independent scale")
	check(gun.equip_weapon("grenade") and not gun.try_shoot() and not gun.state.start_reload(), "future primary does not turn the one-handed prop into a firearm")
	check(gun.equip_weapon("ar08") and gun.state == state and gun.config.weapon_texture == texture, "switching back restores the same primary art and ammunition state")
	game.free()
	await process_frame
	print("FUTURE PRIMARY: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
