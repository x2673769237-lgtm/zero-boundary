extends SceneTree
## Real weapon detail textures, energy colors and unchanged gameplay coordinates.
const FACTOR := 3
const SIZES := [0.85, 1.0, 1.4]
const DETAIL_PATH := "res://art/weapons/detail/"

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", label)

func run() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	var actor: CharacterBody2D = game.player
	actor.set_physics_process(false)
	actor.global_position = Vector2(544,480)
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var visual: Node = actor.get_node("VisualController")
	visual.set_process(false)
	var gun: Node2D = actor.weapon
	check(gun.has_method("get_display_texture"), "weapon exposes selected display texture")
	if gun.has_method("get_display_texture"):
		for id in ["ar08", "k9"]:
			exercise(gun, visual, actor, id)
		check(gun.equip_weapon("grenade") and gun.get_display_texture() == gun.config.weapon_texture, "held grenade keeps its original artwork")
	game.free()
	await process_frame
	await create_timer(0.12).timeout
	print("WEAPON DETAIL: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func exercise(gun: Node2D, visual: Node, actor: CharacterBody2D, id: String) -> void:
	check(gun.equip_weapon(id), "equip production firearm " + id)
	gun.tick(0.2)
	var base: Texture2D = gun.config.weapon_texture
	var detail: Texture2D = gun.config.detail_texture
	check(detail != null and detail.resource_path == DETAIL_PATH + id + ".png" and detail.get_size() == base.get_size() * FACTOR, id + " ships a native 3x texture")
	if detail == null or detail.get_size() != base.get_size() * FACTOR:
		return
	var original := detail.get_image()
	var bytes := original.get_data()
	var nearest := base.get_image().duplicate() as Image
	nearest.resize(original.get_width(), original.get_height(), Image.INTERPOLATE_NEAREST)
	check(original.get_data() != nearest.get_data() and same_alpha(nearest, original), id + " adds color details within the original silhouette")
	var base_region: Rect2i = gun.config.energy_glow_region
	var detail_region := Rect2i(base_region.position * FACTOR, base_region.size * FACTOR)
	var selected := {}
	for status in ["ready", "charging", "empty"]:
		gun.state.ammo = 1 if status == "ready" else 0
		gun.state.reserve = 1 if status == "charging" else 0
		var texture: Texture2D = gun.get_display_texture()
		var legacy: Texture2D = gun.get_draw_texture()
		check(texture.get_size() == detail.get_size() and legacy.get_size() == base.get_size(), id + " " + status + " has independent detail and legacy textures")
		var image := texture.get_image()
		check(same_alpha(original, image) and same_outside(original, image, detail_region), id + " " + status + " only affects energy pixels and preserves alpha")
		var color := brightest_color(image, detail_region)
		match status:
			"ready":
				check(color.g > color.r and color.b > color.r, id + " ready strip is blue")
			"charging":
				check(color.r > color.g and color.g > color.b, id + " charging strip is orange")
			"empty":
				check(color.r > color.g * 1.8 and color.r > color.b * 1.8, id + " empty strip is red")
		selected[status] = texture
		check(gun.get_display_texture() == texture, id + " " + status + " reuses the cached texture")
	check(detail.get_image().get_data() == bytes, id + " color transitions never modify the imported source")
	check(gun.refill_energy() and gun.get_display_texture() == selected.ready, id + " replenishing energy restores blue")
	for size: float in SIZES:
		check(visual.set_display_scale(size), id + " accepts body size %.2f" % size)
		gun.aim_at(actor.to_global(Vector2(175.0, -17.0 * size)))
		var before: Transform2D = gun.get_draw_transform()
		var muzzle: Vector2 = gun.get_muzzle_global_position()
		var grips: Dictionary = gun.get_grip_points()
		gun.config.detail_texture = base
		check(gun.get_display_texture() == gun.get_draw_texture(), id + " wrong-size detail falls back to original")
		gun.config.detail_texture = null
		check(gun.get_display_texture() == gun.get_draw_texture(), id + " missing detail falls back to original")
		gun.config.detail_texture = detail
		check(gun.get_display_texture() == selected.ready and gun.get_draw_transform() == before and gun.get_muzzle_global_position() == muzzle and gun.get_grip_points() == grips, id + " selecting detail does not move scaled artwork, grips or muzzle")
		gun.state.cooldown = 0.0
		check(gun.try_shoot(), id + " fires at detail size %.2f" % size)
		var bullets := get_nodes_in_group("projectiles")
		check(not bullets.is_empty(), id + " actual shot creates a projectile")
		if not bullets.is_empty():
			var bullet: Node2D = bullets.back()
			check(bullet.global_position.distance_to(gun.get_muzzle_global_position()) < 0.001, id + " shot starts at actual muzzle with recoil")
			bullet.free()

func same_alpha(a: Image, b: Image) -> bool:
	if a.get_size() != b.get_size():
		return false
	for y in a.get_height():
		for x in a.get_width():
			if a.get_pixel(x, y).a != b.get_pixel(x, y).a:
				return false
	return true

func same_outside(a: Image, b: Image, region: Rect2i) -> bool:
	for y in a.get_height():
		for x in a.get_width():
			var point := Vector2i(x, y)
			if not region.has_point(point) and a.get_pixelv(point) != b.get_pixelv(point):
				return false
	return true

func brightest_color(image: Image, region: Rect2i) -> Color:
	var brightest := Color.BLACK
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.0 and pixel.get_luminance() > brightest.get_luminance():
				brightest = pixel
	return brightest
