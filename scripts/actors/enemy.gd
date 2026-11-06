extends CharacterBody2D
## Mechanical sentinel: patrol -> chase/attack -> search -> return.

signal eliminated

const HEALTH_SCRIPT: Script = preload("res://scripts/core/health.gd")
const PROJECTILE_SCRIPT: Script = preload("res://scripts/combat/projectile.gd")
const DEPTH: Script = preload("res://scripts/visual/depth.gd")
const SHADOW: Script = preload("res://scripts/visual/actor_shadow.gd")
const WALK_SPEED: float = 78.0
const CHASE_SPEED: float = 106.0
const SIGHT_RANGE: float = 420.0
const ATTACK_RANGE: float = 300.0
const FIRE_INTERVAL: float = 1.15

var health: Node
var state: StringName = &"patrol"
var _player: Node2D
var _arena: Node2D
var _home: Vector2
var _last_seen: Vector2
var _path: PackedVector2Array = PackedVector2Array()
var _path_destination: Vector2 = Vector2.INF
var _path_index: int = 0
var _path_refresh: float = 0.0
var _shot_cooldown: float = 0.7
var _search_time: float = 0.0
var _patrol_wait: float = 0.5
var _patrol_index: int = 0
var _aim_angle: float = 0.0
var _step_time: float = 0.0
var _hit_flash: float = 0.0
var _muzzle_flash: float = 0.0
var _death_time: float = 0.0
var _dead: bool = false


func _ready() -> void:
	_home = global_position
	_last_seen = _home
	DEPTH.apply(self, global_position.y)
	var ground_shadow: Node2D = SHADOW.new()
	ground_shadow.name = "GroundShadow"
	ground_shadow.set("shadow_scale", Vector2(1.2, 1.1))
	add_child(ground_shadow)
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	add_to_group("enemies")
	health = HEALTH_SCRIPT.new() as Node
	health.set("max_health", 100.0)
	health.connect("died", _on_died)
	add_child(health)
	queue_redraw()


func configure(player: Node2D, arena: Node2D) -> void:
	_player = player
	_arena = arena


func is_alive() -> bool:
	return not _dead and is_instance_valid(health) and not bool(health.get("dead"))


func take_damage(amount: float) -> void:
	if not is_alive():
		return
	if bool(health.call("damage", amount)):
		_hit_flash = 0.12
		if is_alive() and _target_alive():
			_last_seen = _player.global_position
			state = &"chase"
			_path_refresh = 0.0
	queue_redraw()


func _target_alive() -> bool:
	if not is_instance_valid(_player):
		return false
	return not _player.has_method("is_alive") or bool(_player.call("is_alive"))


func has_line_of_sight() -> bool:
	if not _target_alive() or not is_inside_tree():
		return false
	if global_position.distance_squared_to(_player.global_position) > SIGHT_RANGE * SIGHT_RANGE:
		return false
	var excluded: Array[RID] = [get_rid()]
	var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(global_position, _player.global_position, 1 | 2, excluded)
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == _player


func _physics_process(delta: float) -> void:
	if not is_alive():
		return
	_shot_cooldown = maxf(0.0, _shot_cooldown - delta)
	_path_refresh -= delta
	_patrol_wait = maxf(0.0, _patrol_wait - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_muzzle_flash = maxf(0.0, _muzzle_flash - delta)
	var visible: bool = has_line_of_sight()
	if visible:
		_last_seen = _player.global_position
		_search_time = 2.8
		if global_position.distance_to(_last_seen) <= ATTACK_RANGE:
			state = &"attack"
		else:
			state = &"chase"
	elif state == &"attack" or state == &"chase":
		state = &"search"
		_path_refresh = 0.0
	velocity = Vector2.ZERO
	match state:
		&"attack":
			_aim_angle = (_last_seen - global_position).angle()
			if _shot_cooldown <= 0.0:
				_fire()
		&"chase":
			_follow_path(_last_seen, CHASE_SPEED)
		&"search":
			_search_time -= delta
			if global_position.distance_to(_last_seen) > 24.0:
				_follow_path(_last_seen, WALK_SPEED)
			else:
				_aim_angle += delta * 1.5
			if _search_time <= 0.0:
				state = &"return"
				_path_refresh = 0.0
		&"return":
			_follow_path(_home, WALK_SPEED)
			# AStar ends at the safe grid centre near home. Its cell offset plus
			# waypoint tolerance may exceed the exact-home distance threshold.
			var arrived_at_home_cell: bool = not _path.is_empty() and _path_index >= _path.size()
			if global_position.distance_to(_home) < 22.0 or arrived_at_home_cell:
				state = &"patrol"
				_patrol_wait = 0.8
				_path_refresh = 0.0
		&"patrol":
			if _patrol_wait <= 0.0:
				var offsets: Array[Vector2] = [Vector2(80, 0), Vector2(0, 80), Vector2(-64, 0), Vector2.ZERO]
				var destination: Vector2 = _home + offsets[_patrol_index % offsets.size()]
				_follow_path(destination, WALK_SPEED * 0.65)
				if _path.is_empty() or _path_index >= _path.size() or global_position.distance_to(destination) < 22.0:
					_patrol_index += 1
					_patrol_wait = 1.0
					_path_refresh = 0.0
	if velocity.length_squared() > 1.0:
		_step_time += delta * 12.0
		if state != &"chase":
			_aim_angle = lerp_angle(_aim_angle, velocity.angle(), minf(1.0, delta * 8.0))
		else:
			_aim_angle = (_last_seen - global_position).angle()
	move_and_slide()
	DEPTH.apply(self, global_position.y)
	queue_redraw()


func _follow_path(destination: Vector2, speed: float) -> void:
	if not is_instance_valid(_arena):
		return
	# Keep progress for a stationary goal. Rebuilding the same path every 0.35 s
	# reset the first waypoint to the current cell centre, pulling slow diagonal
	# patrols backwards before they could cross the 32-pixel cell boundary.
	if _path.is_empty() or (_path_refresh <= 0.0 and not destination.is_equal_approx(_path_destination)):
		_path = _arena.call("find_path", global_position, destination)
		_path_destination = destination
		_path_index = 0
		_path_refresh = 0.35
	while _path_index < _path.size() and global_position.distance_to(_path[_path_index]) < 10.0:
		_path_index += 1
	if _path_index < _path.size():
		velocity = global_position.direction_to(_path[_path_index]) * speed


func _fire() -> void:
	# Query again at the instant of the shot: remembered positions never authorize fire.
	if not is_alive() or not has_line_of_sight():
		return
	var direction: Vector2 = global_position.direction_to(_player.global_position)
	if direction.is_zero_approx():
		return
	var projectile: Node2D = PROJECTILE_SCRIPT.new() as Node2D
	var excluded: Array[RID] = [get_rid()]
	# Start the sweep at the body centre so a muzzle adjacent to a wall cannot skip it.
	projectile.call("configure", global_position, direction, 9.0, 520.0, 1 | 2, excluded)
	get_tree().current_scene.add_child(projectile)
	_shot_cooldown = FIRE_INTERVAL
	_muzzle_flash = 0.08


func _on_died() -> void:
	if _dead:
		return
	_dead = true
	state = &"dead"
	velocity = Vector2.ZERO
	_path.clear()
	set_physics_process(false)
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	eliminated.emit()
	queue_redraw()


func _process(delta: float) -> void:
	if _dead:
		_death_time += delta
		modulate.a = clampf(1.0 - (_death_time - 1.0) / 0.6, 0.0, 1.0)
		if _death_time > 1.6:
			queue_free()


func _draw() -> void:
	if _dead:
		draw_rect(Rect2(-17, -8, 31, 11), Color("13212a"))
		draw_rect(Rect2(-12, -7, 20, 8), Color("4b5356"))
		draw_rect(Rect2(-6, -6, 9, 5), Color("252e32"))
		draw_rect(Rect2(12, -4, 9, 4), Color("37444d"))
		draw_rect(Rect2(-19, 2, 6, 3), Color("6a5140"))
		return
	var armor: Color = Color("b4a18c") if _hit_flash <= 0.0 else Color("fff3cf")
	var light: Color = Color("e3c6a2") if _hit_flash <= 0.0 else Color.WHITE
	var stride: float = roundf(sin(_step_time) * 2.0) if velocity.length_squared() > 1.0 else 0.0
	# Heavy boots end at the ground origin; a tall chassis rises above them.
	draw_rect(Rect2(-10, -9 + stride, 7, 10), Color("111d27"))
	draw_rect(Rect2(4, -9 - stride, 7, 10), Color("111d27"))
	draw_rect(Rect2(-11, -1 + stride, 8, 3), Color("172731"))
	draw_rect(Rect2(4, -1 - stride, 8, 3), Color("172731"))
	draw_rect(Rect2(-10, -2 + stride, 6, 2), Color("7a8080"))
	draw_rect(Rect2(5, -2 - stride, 6, 2), Color("7a8080"))
	draw_rect(Rect2(-13, -23, 27, 19), Color("13212c"))
	draw_rect(Rect2(-11, -22, 23, 16), armor)
	draw_rect(Rect2(-10, -22, 18, 3), light)
	draw_rect(Rect2(9, -19, 3, 13), Color("716b60"))
	draw_rect(Rect2(-16, -21, 5, 13), Color("47555e"))
	draw_rect(Rect2(12, -21, 5, 13), Color("47555e"))
	draw_rect(Rect2(-15, -21, 4, 3), light)
	draw_rect(Rect2(12, -21, 4, 3), armor)
	draw_rect(Rect2(-15, -17, 3, 3), Color("deaa58"))
	draw_rect(Rect2(13, -17, 3, 3), Color("deaa58"))
	draw_rect(Rect2(-7, -16, 14, 10), Color("293641"))
	draw_rect(Rect2(-5, -15, 4, 5), Color("6b736e"))
	draw_rect(Rect2(1, -15, 4, 5), Color("3c4d54"))
	draw_rect(Rect2(-7, -6, 15, 3), Color("373c3e"))
	# Distinct sensor head and crown light establish the upper silhouette.
	draw_rect(Rect2(-8, -31, 16, 12), Color("152630"))
	draw_rect(Rect2(-7, -30, 14, 9), Color("7d817a"))
	draw_rect(Rect2(-6, -30, 11, 2), light)
	draw_rect(Rect2(5, -28, 2, 7), Color("434f56"))
	draw_rect(Rect2(-6, -26, 12, 5), Color("26353f"))
	draw_rect(Rect2(-4, -25, 8, 2), Color("f17660") if state != &"patrol" else Color("d8a657"))
	# A separate turret makes the facing direction visible without rotating the sprite.
	draw_set_transform(DEPTH.HAND_OFFSET, _aim_angle)
	draw_rect(Rect2(2, -4, 24, 8), Color("101d27"))
	draw_rect(Rect2(5, -3, 17, 5), Color("68757b"))
	draw_rect(Rect2(9, -3, 7, 2), Color("aab1af"))
	draw_rect(Rect2(22, -2, 6, 4), Color("273c45"))
	if _muzzle_flash > 0.0:
		draw_colored_polygon(PackedVector2Array([Vector2(28, -5), Vector2(39, 0), Vector2(28, 5), Vector2(31, 0)]), Color("ffd28a"))
	draw_set_transform(Vector2.ZERO)
	if state == &"attack" or state == &"chase":
		draw_rect(Rect2(-1, -45, 3, 7), Color("ffb17b"))
		draw_rect(Rect2(-1, -36, 3, 2), Color("ffb17b"))
	if is_instance_valid(health) and float(health.get("current")) < float(health.get("max_health")):
		draw_rect(Rect2(-17, -36, 34, 4), Color("0c1822"))
		var ratio: float = float(health.get("current")) / float(health.get("max_health"))
		draw_rect(Rect2(-16, -35, 32.0 * ratio, 2), Color("e09270"))
