extends SceneTree
## Production contracts: firearm display scale, chest-level pistol, harmless held prop.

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
	_test_firearm_visuals()
	_test_held_prop()
	_test_configured_noncombat_state()
	print("EQUIPMENT VISUALS: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _test_firearm_visuals() -> void:
	var game: Node = _game()
	var player: Node2D = game.player
	var gun: Node2D = player.weapon
	check(gun.has_method("get_visual_scale"), "weapon exposes a visual scale separate from its transform")
	check(not gun.equip_weapon("k9", "one_handed"), "pistol rejects single-hand equipment classification")
	check(gun.get_weapon_id() == "ar08" and gun.get_grip_profile() == "rifle", "invalid pistol grip does not change active equipment")
	if not gun.has_method("get_visual_scale"):
		game.free()
		return
	# Numeric fixtures include the unchanged (0,-8) node anchor. These catch
	# scaling the offset, scaling recoil, and attaching the pistol at the waist.
	var fixtures: Array[Dictionary] = [
		{"id": "ar08", "scale": 1.0, "origin": Vector2(0, -17), "primary": Vector2(4, -14), "support": Vector2(13, -16)},
		{"id": "k9", "scale": 0.65, "origin": Vector2(8, -17), "primary": Vector2(9.95, -15.05), "support": Vector2(10.6, -14.4)},
	]
	for fixture: Dictionary in fixtures:
		check(gun.equip_weapon(fixture.id), fixture.id + " equips with its two-hand profile")
		check(is_equal_approx(gun.get_visual_scale(), fixture.scale), fixture.id + " display uses its calibrated compact artwork scale")
		for transformed: bool in [false, true]:
			player.rotation = 0.41 if transformed else 0.0
			player.scale = Vector2(1.3, 0.8) if transformed else Vector2.ONE
			gun.rotation = 0.0
			gun.recoil = 0.0
			var node_transform: Transform2D = gun.transform
			var grips: Dictionary = gun.get_grip_points()
			check(player.to_local(gun.to_global(gun.get_visual_offset())).distance_to(fixture.origin) < 0.001, fixture.id + " render origin uses actor-space chest raise")
			check(player.to_local(gun.to_global(grips.primary)).distance_to(fixture.primary) < 0.001, fixture.id + " primary hand follows scaled artwork")
			check(player.to_local(gun.to_global(grips.support)).distance_to(fixture.support) < 0.001, fixture.id + " support hand follows scaled artwork")
			gun.recoil = 2.0
			var kicked: Dictionary = gun.get_grip_points()
			check((grips.primary - kicked.primary).distance_to(Vector2(2, 0)) < 0.001 and (grips.support - kicked.support).distance_to(Vector2(2, 0)) < 0.001, fixture.id + " recoil remains two local pixels rather than being scaled")
			check(gun.position == Vector2(0, -8) and gun.transform == node_transform, fixture.id + " cosmetic size and placement preserve physical node")
		gun.recoil = 0.0
		for angle: float in [0.0, PI / 4.0, PI / 2.0, PI, -PI / 2.0]:
			gun.rotation = angle
			var origin: Vector2 = Vector2(0, -17)
			if fixture.id == "k9":
				origin += Vector2.RIGHT.rotated(angle) * 8.0
			check(player.to_local(gun.to_global(gun.get_visual_offset())).distance_to(origin) < 0.001, fixture.id + " aim rotation preserves actor-space height")
	player.rotation = 0.0
	player.scale = Vector2.ONE
	gun.tick(0.13)
	gun.aim_at(player.global_position + Vector2(100, 37))
	var aim_transform: Transform2D = gun.transform
	check(gun.try_shoot(), "resized pistol still fires after equip lock")
	var bullet: Node2D = get_nodes_in_group("projectiles").back()
	check(bullet.global_position.distance_to(gun.get_muzzle_global_position()) < 0.001, "player projectile physically starts at the drawn firearm muzzle")
	check(bullet.direction.is_equal_approx(Vector2.RIGHT.rotated(aim_transform.get_rotation() + player.global_rotation)), "cosmetic firearm placement does not change heading")
	var foreign := CharacterBody2D.new()
	game.add_child(foreign)
	var foreign_gun: Node2D = load("res://scripts/combat/weapon.gd").new()
	foreign.add_child(foreign_gun)
	foreign_gun.rotation = PI / 3.0
	check(foreign_gun.get_visual_scale() == 1.0 and foreign_gun.get_visual_offset() == Vector2.ZERO, "non-player rifle preserves full size and original anchor")
	check(foreign_gun.get_grip_points().primary == Vector2(6, 3), "non-player grip remains unchanged")
	check(not foreign_gun.equip_weapon("grenade"), "non-player weapon does not gain player prop inventory")
	game.free()

func _test_held_prop() -> void:
	var game: Node = _game()
	var gun: Node2D = game.player.weapon
	var rifle: RefCounted = gun.state
	check(not gun.equip_weapon("grenade", "pistol"), "held grenade rejects firearm grip")
	var selected: bool = gun.equip_weapon("grenade")
	check(selected, "grenade has its own selectable inventory slot")
	if not selected:
		game.free()
		return
	var held: RefCounted = gun.state
	check(gun.get_weapon_id() == "grenade" and gun.get_grip_profile() == "one_handed", "single-hand profile belongs to grenade prop")
	check(gun.config.get("equipment_kind") == "held_prop" and gun.config.get("can_fire") == false, "grenade is explicitly noncombat held equipment")
	var texture: Texture2D = gun.config.weapon_texture
	check(texture != null and texture.resource_path == "res://art/weapons/grenade-held.png" and texture.get_size() == Vector2(64, 16), "held grenade uses its real imported prop texture")
	if texture != null:
		var image: Image = texture.get_image()
		check(image.get_pixel(10, 9).a > 0.5, "held grenade grip reaches an opaque part of the prop")
		var opaque: int = 0
		var contained: bool = true
		for y: int in range(image.get_height()):
			for x: int in range(image.get_width()):
				if image.get_pixel(x, y).a > 0.5:
					opaque += 1
					contained = contained and Rect2i(7, 4, 7, 9).has_point(Vector2i(x, y))
		check(contained and opaque >= 20 and opaque <= 63, "held grenade silhouette stays within the compact seven-by-nine prop footprint")
	check(held != rifle and held.ammo == 0 and held.reserve == 0, "grenade gets a distinct empty state without phantom ammo")
	check(gun.get_visual_scale() == 1.0, "small grenade artwork is not firearm-scaled")
	gun.rotation = 0.0
	var visual: Node = game.player.get_node("VisualController")
	visual.set_process(false)
	visual.animation.reset_animation()
	visual.hold_pose.update_pose()
	# Independent fixture: idle_south original glove is source pixel (32,31),
	# with original frame offset (-24,-36) and grenade primary grip (2,1).
	check(game.player.to_local(gun.to_global(gun.get_visual_offset())).distance_to(Vector2(6, -6)) < 0.001, "grenade artwork originates relative to the actual original glove")
	check(game.player.to_local(gun.to_global(gun.get_grip_points().primary)).distance_to(Vector2(8, -5)) < 0.001, "grenade grip uses the authored idle hand socket")
	var runtime: Node = gun.protocols
	var generation: int = runtime.generation
	var charges: int = runtime.charges
	var projectiles: int = get_nodes_in_group("projectiles").size()
	var attacks: Array = []
	gun.attack_started.connect(func(context: RefCounted) -> void: attacks.append(context))
	gun.tick(0.2)
	check(not gun.try_shoot() and not held.try_fire(), "left click and state API both reject held-prop firing")
	check(not held.start_reload() and not held.reloading, "reload cannot give grenade ammunition")
	check(get_nodes_in_group("projectiles").size() == projectiles and attacks.is_empty(), "held prop emits neither projectile nor protocol attack")
	check(runtime.generation == generation and runtime.charges == charges, "held prop leaves protocol charges and generation untouched")
	check(gun.flash == 0.0 and gun.recoil == 0.0 and not gun.sound.playing, "held prop generates no muzzle flash recoil or firing sound")
	game.hud._process(0.0)
	check("手雷 / 持物展示" in game.hud.find_child("WeaponLabel", true, false).text and "单手" in game.hud.find_child("WeaponLabel", true, false).text, "HUD identifies grenade as single-hand held display")
	check(game.hud.find_child("AmmoText", true, false).text == "—" and game.hud.find_child("ReserveText", true, false).text == "", "held prop HUD shows no firearm ammo count")
	check(game.hud.find_child("WeaponStatus", true, false).text == "持物展示", "held prop HUD does not claim automatic fire or empty ammo")
	check(not game.hud.find_child("MagazineBar", true, false).visible and not game.hud.find_child("ReloadBar", true, false).visible, "held prop hides magazine and reload gauges")
	for index: int in range(5):
		gun.equip_weapon("ar08")
		gun.equip_weapon("k9")
		gun.equip_weapon("grenade")
	check(gun.state == held and held.ammo == 0 and held.reserve == 0 and rifle.ammo == 30 and rifle.reserve == 120, "repeated prop switching neither creates ammo nor recreates held state")
	check(held.cancelled.get_connections().size() == 1 and rifle.cancelled.get_connections().is_empty(), "held state exclusively owns cancellation callback while active")
	gun.equip_weapon("ar08")
	game.hud._process(0.0)
	check(game.hud.find_child("MagazineBar", true, false).visible and game.hud.find_child("AmmoText", true, false).text == "30", "returning to rifle restores normal ammo presentation")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_3
	key.pressed = true
	gun._unhandled_key_input(key)
	check(gun.state == held and gun.get_weapon_id() == "grenade", "number key three selects actual held grenade")
	gun.state.cancel()
	check(held.disabled and rifle.disabled and not gun.equip_weapon("k9"), "terminal cancel while holding grenade disables the complete inventory")
	check(runtime.generation == generation + 1 and not runtime.active, "grenade terminal cancellation resets shared runtime exactly once")
	game.free()
	for terminal: String in ["dead", "cleared"]:
		game = _game()
		gun = game.player.weapon
		gun.equip_weapon("grenade")
		if terminal == "dead":
			game.player.take_damage(1000.0)
		else:
			for enemy: Node in get_nodes_in_group("enemies"):
				enemy.take_damage(1000.0)
		check(gun.state.disabled and not gun.try_shoot() and not gun.equip_weapon("ar08"), terminal + " keeps held grenade terminal and noncombat")
		game.free()

func _test_configured_noncombat_state() -> void:
	var data: Resource = load("res://scripts/combat/weapon_config.gd").new()
	check(data.get("can_fire") == true and data.get("equipment_kind") == "firearm", "legacy weapon defaults remain firearm-capable")
	if data.get("can_fire") == null:
		return
	data.can_fire = false
	data.magazine_size = 12
	data.starting_reserve = 60
	var held: RefCounted = load("res://scripts/combat/weapon_state.gd").new(data)
	check(held.ammo == 0 and held.reserve == 0, "noncombat state never grants ammo even with firearm numeric defaults")
	held.ammo = 7
	held.reserve = 11
	check(not held.try_fire() and held.ammo == 7 and held.cooldown == 0.0, "noncombat state guard cannot be bypassed by assigning ammo")
	check(not held.start_reload() and not held.reloading and held.reserve == 11, "noncombat state guard cannot reload assigned reserve")
