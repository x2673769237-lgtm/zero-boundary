extends SceneTree
## Real weapon/physics contracts: visible muzzle launch, prefix obstruction, legacy enemies.
const WEAPON: Script = preload("res://scripts/combat/weapon.gd")
const CONFIG: Script = preload("res://scripts/combat/weapon_config.gd")
const PROJECTILE: Script = preload("res://scripts/combat/projectile.gd")
const DEPTH: Script = preload("res://scripts/visual/depth.gd")
class Actor extends CharacterBody2D:
	func is_alive() -> bool:
		return true
class Target extends StaticBody2D:
	var health: Node
	var hits: int = 0
	func _ready() -> void:
		health = preload("res://scripts/core/health.gd").new()
		add_child(health)
		add_to_group("enemies")
	func take_damage(amount: float) -> void:
		hits += 1
		health.damage(amount)
var checks: int = 0
var failures: int = 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)
func _stage(transformed: bool = false) -> Node2D:
	var stage := Node2D.new()
	if transformed:
		stage.position = Vector2(40, -12)
		stage.rotation = -0.21
		stage.scale = Vector2(1.2, 0.9)
	root.add_child(stage)
	current_scene = stage
	return stage
func _actor(stage: Node2D, player: bool = true, data: Resource = null) -> Actor:
	var actor := Actor.new()
	actor.position = Vector2(200, 200)
	actor.collision_layer = 2
	actor.collision_mask = 5
	if player:
		actor.add_to_group("player")
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 9
	shape.shape = circle
	actor.add_child(shape)
	stage.add_child(actor)
	var gun: Node2D = WEAPON.new()
	gun.name = "Weapon"
	gun.position = Vector2(0, -8)
	if data != null:
		gun.config = data
	actor.add_child(gun)
	return actor
func _body(stage: Node2D, point: Vector2, size: Vector2, target: bool = false) -> StaticBody2D:
	var body: StaticBody2D = Target.new() if target else StaticBody2D.new()
	body.position = point
	body.collision_layer = 4 if target else 1
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	shape.shape = rect
	body.add_child(shape)
	stage.add_child(body)
	return body
func _run() -> void:
	_test_muzzle_coordinates()
	_test_cursor_axis()
	_test_move_after_aim()
	_test_state_and_legacy()
	_test_config_isolation()
	_test_production_default()
	await _test_prefix_obstruction()
	await _test_prefix_obstruction(true)
	await _test_muzzle_target()
	await _test_terminal_prefix_hit()
	await process_frame
	await process_frame
	# Rapid fixture teardown needs one real audio callback to release playback refs.
	await create_timer(0.12).timeout
	print("MUZZLE BALLISTICS: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
func _test_muzzle_coordinates() -> void:
	# A feet-origin regression, ignored cosmetic offset/scale, or late recoil all fail this.
	for transformed: bool in [false, true]:
		var stage := _stage(transformed)
		var data: Resource = CONFIG.new()
		var actor := _actor(stage, true, data)
		if transformed:
			actor.rotation = 0.41
			actor.scale = Vector2(1.3, 0.8)
		var gun: Node2D = actor.get_node("Weapon")
		for index: int in range(16):
			var angle: float = TAU * index / 16.0
			gun.rotation = angle
			gun.state.cooldown = 0.0
			gun.recoil = 0.0
			var expected: Vector2 = actor.to_global(Vector2(0, -17) + Vector2(17.5, 0).rotated(angle))
			check(gun.try_shoot(), "actual player shot at angle %d" % index)
			var bullet: Node2D = get_nodes_in_group("projectiles").back()
			check(bullet.global_position.distance_to(expected) < 0.001, "projectile physically begins at scaled raised muzzle with new recoil %d/%s" % [index, transformed])
			check(gun.recoil == 2.0 and gun.flash > 0.0, "recoil and flash belong to this shot")
			check(gun.has_method("get_muzzle_global_position"), "weapon exposes actual rendered muzzle")
			if gun.has_method("get_muzzle_global_position"):
				check(gun.get_muzzle_global_position().distance_to(expected) < 0.001, "muzzle API matches independent draw coordinates")
			check(bullet.get("draw_offset") == Vector2.ZERO, "player bullet does not add a second hand-height offset")
			check(bullet.has_method("get_visible_trail_length"), "muzzle tracer exposes travelled segment length")
			if bullet.has_method("get_visible_trail_length"):
				check(bullet.get_visible_trail_length() == 0.0, "fresh bullet has no trail behind muzzle")
				bullet._physics_process(0.004)
				check(absf(bullet.get_visible_trail_length() - 3.6) < 0.001, "new tracer only covers actually travelled distance")
			bullet.free()
		stage.free()
func _test_cursor_axis() -> void:
	for transformed: bool in [false, true]:
		var stage := _stage(transformed)
		var data: Resource = CONFIG.new()
		var actor := _actor(stage, true, data)
		if transformed:
			actor.rotation = 0.41
			actor.scale = Vector2(1.3, 0.8)
		var gun: Node2D = actor.get_node("Weapon")
		for gun_id: String in ["ar08", "k9"]:
			gun.equip_weapon(gun_id)
			gun.tick(0.2)
			for y: float in [0.0, 3.0]:
				gun.config = gun.config.duplicate()
				gun.config.muzzle_offset.y = y
				for angle: float in [0.0, PI / 2, PI, -PI / 2, 0.57, -2.2]:
					var cursor: Vector2 = actor.to_global(Vector2(0, -17) + Vector2.RIGHT.rotated(angle) * 180.0)
					gun.aim_at(cursor)
					gun.state.cooldown = 0.0
					check(gun.try_shoot(), "aimed shot succeeds")
					var bullet: Node2D = get_nodes_in_group("projectiles").back()
					check(bullet.direction.dot((cursor - bullet.global_position).normalized()) > 0.999999, "actual barrel and projectile axis point from muzzle to cursor %s/y%s/transform%s" % [gun_id, y, transformed])
					bullet.free()
		stage.free()
func _test_state_and_legacy() -> void:
	var stage := _stage()
	var data: Resource = CONFIG.new()
	data.magazine_size = 7
	data.starting_reserve = 13
	var actor := _actor(stage, true, data)
	var gun: Node2D = actor.get_node("Weapon")
	check(gun.config == data and gun.state.ammo == 7 and gun.state.reserve == 13, "explicit custom fixture is not replaced by player rifle")
	paused = true
	check(not gun.try_shoot() and gun.state.ammo == 7, "pause cannot launch from muzzle or spend ammo")
	paused = false
	gun.equip_weapon("grenade")
	gun.tick(0.2)
	check(not gun.try_shoot() and gun.state.ammo == 0 and gun.flash == 0.0, "one-handed held grenade cannot fire or flash")
	var enemy := _actor(stage, false)
	enemy.position += Vector2(100, 100)
	var enemy_gun: Node2D = enemy.get_node("Weapon")
	check(enemy_gun.try_shoot(), "enemy legacy weapon fires")
	var bullet: Node2D = get_nodes_in_group("projectiles").back()
	check(bullet.global_position == enemy.global_position and bullet.get("draw_offset") == DEPTH.HAND_OFFSET, "enemy retains ground collision origin and hand-height rendering")
	check(enemy_gun.config.weapon_texture == null and enemy_gun.get_visual_scale() == 1.0, "player art and compact scale do not leak to enemy")
	bullet.free()
	bullet = PROJECTILE.new()
	bullet.configure(Vector2(20, 30), Vector2.UP, 12.0, 300.0, 5, [] as Array[RID])
	stage.add_child(bullet)
	check(bullet.position == Vector2(20, 30) and bullet.get("draw_offset") == DEPTH.HAND_OFFSET, "direct configure caller retains original ground and hand offsets")
	stage.free()
func _test_move_after_aim() -> void:
	# Production Player aims, moves, then fires within one physics tick.
	var stage := _stage(true)
	var actor := _actor(stage, true, CONFIG.new())
	var gun: Node2D = actor.get_node("Weapon")
	var cursor: Vector2 = stage.to_global(Vector2(380, 200))
	gun.aim_at(cursor)
	actor.position += Vector2(7, 13)
	check(gun.try_shoot(), "moving between aim and fire still produces a shot")
	var bullet: Node2D = get_nodes_in_group("projectiles").back()
	check(bullet.direction.dot((cursor - bullet.global_position).normalized()) > 0.999999, "shot refreshes shoulder aim after the actual player movement step")
	stage.free()
func _test_production_default() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	game.player.set_physics_process(false)
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var player: Node2D = game.player
	var gun: Node2D = player.weapon
	check(gun.config.weapon_texture == load("res://art/weapons/ar08-rift-rifle.png") and gun.config.visual_scale == 1.0 and gun.config.muzzle_offset == Vector2(20, 0), "actual main player automatically equips the imported new rifle metadata and shared PNG")
	check(gun.get_weapon_id() == "ar08" and gun.state.ammo == 30 and gun.state.reserve == 120, "new rifle initializes original ammo once before inventory state")
	gun.aim_at(player.to_global(Vector2(200, -17)))
	check(gun.try_shoot(), "actual new rifle fires from production scene")
	var bullet: Node2D = get_nodes_in_group("projectiles").back()
	check(bullet.global_position.distance_to(player.to_global(Vector2(18, -17))) < 0.001 and bullet.draw_offset == Vector2.ZERO, "production rifle uses calibrated 20px muzzle and this shot's 2px recoil")
	var attack: RefCounted = bullet.attack
	var runtime: Node = gun.protocols
	gun.equip_weapon("k9")
	gun.tick(0.13)
	check(gun.protocols == runtime and bullet.attack == attack and bullet.damage == 25.0 and bullet.speed == 900.0, "switch preserves one runtime and in-flight rifle snapshot")
	bullet.free()
	gun.aim_at(player.to_global(Vector2(200, -17)))
	check(gun.try_shoot(), "actual main pistol uses same muzzle launch path")
	bullet = get_nodes_in_group("projectiles").back()
	check(bullet.global_position.distance_to(player.to_global(Vector2(20, -17))) < 0.001 and bullet.direction.distance_to(Vector2.RIGHT) < 0.001, "pistol muzzle includes chest extension, .65 model scale and 1px recoil")
	gun.equip_weapon("ar08")
	check(gun.state.ammo == 29 and gun.state.reserve == 120, "muzzle rendering never overwrites spent rifle ammo")
	game.free()
func _test_config_isolation() -> void:
	# ResourceLoader caches blueprints: editing one weapon must not poison the
	# next fixture/round, while expensive immutable textures remain shared.
	var stage := _stage()
	var first := _actor(stage)
	var second := _actor(stage)
	var a: Node2D = first.get_node("Weapon")
	var b: Node2D = second.get_node("Weapon")
	var blueprint: Resource = load("res://resources/weapons/ar08_rift_rifle.tres")
	check(a.config != blueprint and b.config != blueprint and a.config != b.config, "each player owns independent numeric rifle configuration")
	check(a.config.weapon_texture == blueprint.weapon_texture and b.config.weapon_texture == blueprint.weapon_texture, "shallow rifle copies retain the identical imported texture")
	a.config.reload_duration = 0.4
	a.config.projectile_lifetime = 0.01
	check(b.config.reload_duration == 1.4 and blueprint.reload_duration == 1.4 and b.config.projectile_lifetime == 1.8, "editing one rifle cannot alter another player or blueprint")
	var later := _actor(stage)
	check(later.get_node("Weapon").config.reload_duration == 1.4 and later.get_node("Weapon").state.ammo == 30, "new round reads pristine 1.4-second rifle reload and initial ammo")
	# Restore mutations as well, so a meaningful RED does not pollute other tests.
	a.config.reload_duration = 1.4
	a.config.projectile_lifetime = 1.8
	for id: String in ["k9", "grenade"]:
		a.equip_weapon(id)
		b.equip_weapon(id)
		var original_name: String = b.config.display_name
		a.config.display_name = "isolated fixture override"
		check(a.config != b.config and b.config.display_name == original_name, id + " cached equipment blueprint is cloned per player")
		check(a.config.weapon_texture == b.config.weapon_texture, id + " shallow copy retains shared immutable artwork")
		a.config.display_name = original_name
	stage.free()
func _test_prefix_obstruction(transformed: bool = false) -> void:
	var stage := _stage(transformed)
	var actor := _actor(stage, true, CONFIG.new())
	var gun: Node2D = actor.get_node("Weapon")
	var wall := _body(stage, Vector2(210, 188), Vector2(2, 40))
	var target: Target = _body(stage, Vector2(240, 183), Vector2(6, 20), true)
	var runtime: Node = gun.protocols
	runtime.acquire(load("res://resources/protocols/kinetic_recovery.tres"))
	runtime.equip(&"kinetic_recovery")
	var attacks: Array[RefCounted] = []
	var impacts: Array[int] = [0]
	var points: Array[Vector2] = []
	gun.attack_started.connect(func(context: RefCounted) -> void:
		attacks.append(context))
	await physics_frame
	await physics_frame
	gun.aim_at(stage.to_global(Vector2(500, 183)))
	var ammo: int = gun.state.ammo
	check(gun.try_shoot(), "thin-wall blocked launch consumes a real attack")
	var bullet: Node2D = get_nodes_in_group("projectiles").back()
	var expected_hit: Vector2 = stage.to_global(Vector2(209, 200.0 - 17.0 * 9.0 / 17.5))
	check(bullet.consumed and not bullet.visible and bullet.global_position.distance_to(expected_hit) < 0.001, "body-to-muzzle sweep blocks at first thin-wall face before any render")
	check(gun.state.ammo == ammo - 1 and attacks.size() == 1 and bullet.attack == attacks[0], "prefix hit spends exactly one round and one shared attack")
	check(get_nodes_in_group("combat_feedback").size() == 1 and gun.flash == 0.0, "prefix hit has exactly one impact and no far-side muzzle flash")
	var effect: Node2D = get_nodes_in_group("combat_feedback").back()
	check(effect.get("draw_offset") == Vector2.ZERO and effect.global_position.distance_to(expected_hit) < 0.001, "player impact starts at true collision without legacy visual height")
	bullet.impacted.connect(func(point: Vector2, _hit_actor: bool) -> void:
		impacts[0] += 1
		points.append(point))
	bullet._physics_process(0.1)
	check(impacts[0] == 0 and target.hits == 0 and runtime.charges == 0, "consumed prefix shot cannot resolve again or damage/charge beyond wall")
	await physics_frame
	await physics_frame
	check(target.hits == 0 and get_nodes_in_group("projectiles").is_empty(), "no bullet escapes thin wall next frame")
	wall.free()
	stage.free()
func _test_muzzle_target() -> void:
	# A target intersecting the launch prefix uses the same once-only damage path.
	var stage := _stage()
	var actor := _actor(stage, true, CONFIG.new())
	var gun: Node2D = actor.get_node("Weapon")
	var target: Target = _body(stage, Vector2(212, 188), Vector2(4, 28), true)
	var runtime: Node = gun.protocols
	runtime.acquire(load("res://resources/protocols/kinetic_recovery.tres"))
	runtime.equip(&"kinetic_recovery")
	var attacks: Array[RefCounted] = []
	var valid: Array[int] = [0]
	gun.attack_started.connect(func(context: RefCounted) -> void:
		attacks.append(context)
		context.valid_damage.connect(func(_id: int, _target: int, _damage: float, _origin: int) -> void: valid[0] += 1))
	await physics_frame
	await physics_frame
	gun.aim_at(Vector2(500, 183))
	check(gun.try_shoot() and target.hits == 1 and target.health.current == 75.0, "muzzle prefix target takes exactly one immediate base hit")
	check(attacks.size() == 1 and valid[0] == 1 and runtime.charges == 1, "prefix target resolves existing protocol exactly once after attack event")
	await physics_frame
	await physics_frame
	check(target.hits == 1 and valid[0] == 1 and runtime.charges == 1, "queued projectile never damages or charges twice")
	stage.free()
func _test_terminal_prefix_hit() -> void:
	var stage := _stage()
	var actor := _actor(stage, true, CONFIG.new())
	var gun: Node2D = actor.get_node("Weapon")
	var target: Target = _body(stage, Vector2(212, 188), Vector2(4, 28), true)
	target.health.current = 25.0
	target.health.died.connect(func() -> void: gun.state.cancel())
	await physics_frame
	await physics_frame
	gun.aim_at(Vector2(500, 183))
	check(gun.try_shoot() and target.health.dead and gun.state.disabled, "immediate lethal prefix hit can synchronously cancel round")
	check(not gun.sound.playing and gun.flash == 0.0 and gun.recoil == 0.0 and gun._sound_remaining == 0.0, "terminal prefix hit cannot restart canceled weapon feedback")
	stage.free()
