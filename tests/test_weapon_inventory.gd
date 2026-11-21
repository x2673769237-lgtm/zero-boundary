extends SceneTree

var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _game() -> Node:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	game.player.set_physics_process(false)
	game.hud.set_process(false)
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	return game

func _run() -> void:
	_test_rifle_shoulder()
	var game: Node = _game()
	var gun: Node = game.player.weapon
	check(gun.has_method("equip_weapon"), "production weapon exposes inventory equip API")
	if not gun.has_method("equip_weapon"):
		game.free()
		_finish()
		return
	check(gun.get_weapon_id() == "ar08" and gun.get_grip_profile() == "rifle" and gun.state.ammo == 30 and gun.state.reserve == 120, "original rifle remains default")
	var key := InputEventKey.new()
	key.keycode = KEY_3
	key.pressed = true
	gun._unhandled_key_input(key)
	check(gun.get_weapon_id() == "grenade" and gun.get_grip_profile() == "one_handed", "logical number key selects single-hand held grenade")
	var grenade: RefCounted = gun.state
	gun.equip_weapon("ar08")
	gun.tick(0.13)
	var rifle: RefCounted = gun.state
	check(gun.try_shoot() and rifle.ammo == 29, "real rifle shot spends one round")
	check(gun.config.uses_energy and not rifle.start_reload() and rifle.get_energy_status() == "ready" and rifle.ammo == 29, "energy rifle rejects manual partial refill without losing charge")
	var runtime: Node = gun.protocols
	var definition: Resource = load("res://resources/protocols/kinetic_recovery.tres")
	check(runtime.acquire(definition) and runtime.equip(&"kinetic_recovery"), "single shared protocol equipped")
	runtime.charges = 2
	var generation: int = runtime.generation
	var attack: RefCounted = runtime.create_attack()
	check(gun.equip_weapon("k9"), "switch to new pistol")
	var pistol: RefCounted = gun.state
	check(pistol != rifle and pistol.ammo == 12 and pistol.reserve == 60, "pistol owns separate 12/60 state")
	var texture: Texture2D = gun.config.weapon_texture
	check(texture != null and texture.get_size() == Vector2(64, 16) and texture.resource_path == "res://art/weapons/k9-pulse-pistol.png", "pistol uses genuine imported 64 by 16 asset")
	if texture != null:
		var image: Image = texture.get_image()
		var primary: Vector2i = Vector2i(gun.config.primary_grip + gun.config.texture_pivot)
		var support: Vector2i = Vector2i(gun.config.support_grip + gun.config.texture_pivot)
		check(image.get_pixelv(primary).a > 0.5 and image.get_pixelv(support).a > 0.5, "both configured pistol grips land on opaque gun pixels")
	check(not rifle.reloading and rifle.ammo == 29 and rifle.reserve == 120 and rifle.charge_remaining == 0.0, "switch preserves partial rifle energy without refill credit")
	check(not gun.try_shoot(), "different weapon switch has short firing lock")
	check(runtime.charges == 2 and runtime.generation == generation and runtime.accepts(attack), "switch preserves charges generation and in-flight attack")
	check(rifle.cancelled.get_connections().size() == 0 and pistol.cancelled.get_connections().size() == 1, "only active state has unique cancellation callback")
	gun.tick(0.13)
	check(rifle.cooldown <= 0.0, "holstered rifle cooldown keeps elapsing")
	check(gun.try_shoot() and pistol.ammo == 11, "pistol really fires after switch lock")
	var grips: Dictionary = gun.get_grip_points()
	var visual_offset: Vector2 = gun.get_visual_offset()
	check(gun.recoil == 1.0 and grips.primary.is_equal_approx(gun.config.primary_grip * 0.65 + visual_offset - Vector2(1, 0)) and grips.support.is_equal_approx(gun.config.support_grip * 0.65 + visual_offset - Vector2(1, 0)), "both grip targets follow scaled gun and actual nonzero visual recoil")
	var bullets: Array[Node] = get_nodes_in_group("projectiles")
	var bullet: Node = bullets.back()
	check(bullet.damage == 18.0 and bullet.speed == 1050.0 and bullet.mask == 5 and bullet.excluded == [game.player.get_rid()], "pistol projectile captures damage speed type and owner")
	check(gun.config.fire_rate == 4.0 and gun.config.reload_duration == 1.1 and gun.config.recoil_pixels == 1.0, "pistol tuning is distinct")
	var cooldown: float = pistol.cooldown
	check(not gun.equip_weapon("k9", "one_handed") and gun.state == pistol and pistol.ammo == 11 and pistol.cooldown == cooldown and gun.get_grip_profile() == "pistol", "invalid single-hand pistol request preserves ammo cooldown and two-hand grip")
	gun.tick(0.125)
	check(is_equal_approx(pistol.cooldown, cooldown - 0.125), "active state ticks exactly once")
	game.hud._process(0.0)
	check("K-9" in game.hud.find_child("WeaponLabel", true, false).text and "单手" not in game.hud.find_child("WeaponLabel", true, false).text, "HUD displays actual pistol without misclassifying it as single-hand equipment")
	check(not gun.equip_weapon("unknown") and not gun.equip_weapon("ar08", "pistol") and gun.state == pistol and gun.get_grip_profile() == "pistol", "unknown id and invalid profile have no side effects")
	check(gun.equip_weapon("ar08") and gun.state == rifle and rifle.ammo == 29 and rifle.reserve == 120, "switch back retains rifle energy without refill credit")
	check(bullet.damage == 18.0 and bullet.speed == 1050.0 and runtime.accepts(bullet.attack), "in-flight pistol snapshot survives rifle switch")
	check(gun.equip_weapon("k9"), "return to spent pistol")
	gun.tick(0.13)
	check(gun.equip_weapon("k9", "pistol") and gun.try_shoot() and pistol.ammo == 10, "same pistol reselect adds no switch firing lock")
	check(gun.config.uses_energy and not pistol.start_reload() and pistol.get_energy_status() == "ready", "energy pistol also rejects manual partial refill")
	for shot in 10:
		gun.tick(0.25)
		check(gun.try_shoot(), "remaining pistol energy fires once %d" % shot)
	check(pistol.ammo == 0 and pistol.reserve == 60 and pistol.get_energy_status() == "charging" and not pistol.reloading, "last pistol shot automatically starts its own charge cycle")
	var charge_total: float = pistol.charge_total
	gun.tick(charge_total * 0.5)
	check(pistol.ammo == 0 and pistol.reserve == 60 and is_equal_approx(pistol.charge_remaining,charge_total*0.5), "partial charge preserves stored energy until completion")
	check(gun.equip_weapon("ar08") and pistol.get_energy_status() == "charging" and rifle.ammo == 29, "holstering charging pistol preserves progress and independent rifle energy")
	gun.tick(pistol.charge_remaining)
	check(pistol.ammo == 12 and pistol.reserve == 48 and pistol.get_energy_status() == "ready" and rifle.ammo == 29 and rifle.reserve == 120, "holstered pistol automatically completes using only its own reserve")
	check(gun.equip_weapon("k9") and gun.state == pistol and pistol.charge_remaining == 0.0, "returning to charged pistol reuses completed state")
	for index: int in range(5):
		gun.equip_weapon("ar08")
		gun.equip_weapon("grenade")
		gun.equip_weapon("k9", "pistol")
	check(pistol.ammo == 12 and pistol.reserve == 48 and rifle.ammo == 29 and rifle.reserve == 120 and grenade.ammo == 0 and grenade.reserve == 0 and runtime.generation == generation and runtime.charges == 2, "repeated three-slot swaps never duplicate energy or reset protocol")
	gun.equip_weapon("ar08")
	paused = true
	check(not gun.equip_weapon("k9"), "pause rejects switching")
	key.physical_keycode = KEY_2
	gun._unhandled_key_input(key)
	check(gun.get_weapon_id() == "ar08", "pause also rejects input path")
	paused = false
	key.echo = true
	gun._unhandled_key_input(key)
	check(gun.get_weapon_id() == "ar08", "key repeat cannot switch weapon")
	key.echo = false
	key.pressed = false
	gun._unhandled_key_input(key)
	check(gun.get_weapon_id() == "ar08", "key release cannot switch weapon")
	key.pressed = true
	await process_frame
	Input.parse_input_event(key)
	await process_frame
	check(gun.get_weapon_id() == "k9" and gun.get_grip_profile() == "pistol", "real viewport key event selects pistol")
	gun.equip_weapon("ar08")
	gun.state.cancel()
	check(rifle.disabled and pistol.disabled and grenade.disabled and not gun.equip_weapon("k9"), "terminal cancellation disables all firearm and held inventory")
	check(not runtime.active and runtime.generation == generation + 1, "terminal cancellation resets runtime once")
	game.free()
	for terminal: String in ["dead", "cleared"]:
		game = _game()
		gun = game.player.weapon
		gun.equip_weapon("k9")
		if terminal == "dead":
			game.player.take_damage(1000.0)
		else:
			for enemy: Node in get_nodes_in_group("enemies"):
				enemy.take_damage(1000.0)
		check(not gun.equip_weapon("ar08") and gun.state.disabled, terminal + " cannot restore weapon by switch")
		game.free()
	game = _game()
	check(game.player.weapon.get_weapon_id() == "ar08" and game.player.weapon.state.ammo == 30 and game.player.weapon.protocols.active, "fresh round restores initial inventory and protocol runtime")
	gun = game.player.weapon
	gun.equip_weapon("k9")
	gun.tick(0.13)
	gun.try_shoot()
	var old_gun: WeakRef = weakref(gun)
	var old_pistol: RefCounted = gun.state
	paused = true
	game.restart()
	await process_frame
	await process_frame
	game = current_scene
	game.player.set_physics_process(false)
	gun = game.player.weapon
	check(old_gun.get_ref() == null and not paused and gun.get_weapon_id() == "ar08" and gun.state.ammo == 30, "real scene restart releases inventory owner and restores rifle")
	check(gun.equip_weapon("k9") and gun.state != old_pistol and gun.state.ammo == 12 and gun.state.reserve == 60, "real restart creates fresh pistol ammo")
	check(gun.state.cancelled.get_connections().size() == 1 and gun.protocols.generation == 0 and gun.protocols.active, "real restart keeps one cancellation callback and clean runtime")
	check(gun.equip_weapon("grenade") and gun.state != grenade and gun.state.ammo == 0 and gun.state.reserve == 0, "real restart creates an empty fresh held state")
	game.free()
	_finish()

func _test_rifle_shoulder() -> void:
	var game: Node = _game()
	var player: Node2D = game.player
	var gun: Node2D = player.weapon
	check(gun.has_method("get_visual_offset"), "rifle exposes actor-space shoulder lift")
	if not gun.has_method("get_visual_offset"):
		game.free()
		return
	for transformed: bool in [false, true]:
		player.rotation = 0.41 if transformed else 0.0
		player.scale = Vector2(1.3, 0.8) if transformed else Vector2.ONE
		for angle: float in [0.0, PI, PI / 2.0, -PI / 2.0]:
			gun.rotation = angle
			var original_transform: Transform2D = gun.transform
			for kick: float in [0.0, 2.0]:
				gun.recoil = kick
				var offset: Vector2 = gun.get_visual_offset()
				var shifted_origin: Vector2 = player.to_local(gun.to_global(offset))
				# World/local float32 round trips near world (192,480) lose about 0.00007px.
				check(shifted_origin.distance_to(Vector2(0, -17)) < 0.001, "rifle render origin remains at shoulder for angle %.2f transform %s recoil %.1f" % [angle, transformed, kick])
				var grips: Dictionary = gun.get_grip_points()
				var model_scale := Vector2(1.0, -1.0 if angle == PI else 1.0) * float(gun.get_visual_scale())
				var primary_shift: Vector2 = player.to_local(gun.to_global(grips.primary)) - player.to_local(gun.to_global(gun.config.primary_grip * model_scale - Vector2(kick, 0)))
				var support_shift: Vector2 = player.to_local(gun.to_global(grips.support)) - player.to_local(gun.to_global(gun.config.support_grip * model_scale - Vector2(kick, 0)))
				check(primary_shift.distance_to(Vector2(0, -9)) < 0.001 and support_shift.distance_to(Vector2(0, -9)) < 0.001, "both rifle hands share the actor-space lift and local recoil")
				check(gun.position == Vector2(0, -8) and gun.transform == original_transform, "visual shoulder lift preserves weapon node transform")
			if angle == 0.0 or angle == PI:
				var stock_center: Vector2 = player.to_local(gun.to_global(gun.get_visual_offset() + Vector2(-0.5, 0)))
				check(is_equal_approx(stock_center.y, -17.0), "left and right rifle stock center stays on shoulder height")
	gun.recoil = 0.0
	check(gun.try_shoot(), "lifted rifle still produces real shot")
	var bullet: Node2D = get_nodes_in_group("projectiles").back()
	check(bullet.global_position.distance_to(gun.get_muzzle_global_position()) < 0.001 and bullet.direction.is_equal_approx(gun.global_transform.x.normalized()), "shoulder muzzle is the physical launch point and transformed barrel heading")
	gun.equip_weapon("k9", "pistol")
	var pistol_origin: Vector2 = player.to_local(gun.to_global(gun.get_visual_offset()))
	check(pistol_origin.distance_to(Vector2.RIGHT.rotated(gun.rotation) * 8.0 + Vector2(0, -17)) < 0.001, "K9 two-hand draw origin extends forward from chest")
	check(not gun.equip_weapon("k9", "one_handed") and gun.get_grip_profile() == "pistol", "K9 single-hand profile is no longer valid")
	var foreign_actor := CharacterBody2D.new()
	game.add_child(foreign_actor)
	var foreign_gun: Node2D = load("res://scripts/combat/weapon.gd").new()
	foreign_actor.add_child(foreign_gun)
	foreign_gun.rotation = PI
	check(foreign_gun.get_visual_offset() == Vector2.ZERO and foreign_gun.get_grip_points().primary == foreign_gun.config.primary_grip, "non-player rifle keeps original draw and grip origin")
	game.free()

func _finish() -> void:
	print("WEAPON INVENTORY: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
