extends SceneTree

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)


func _run() -> void:
	_check(FileAccess.file_exists("res://scripts/world/arena.gd"), "Arena exists")
	_check(FileAccess.file_exists("res://scripts/actors/enemy.gd"), "Enemy exists")
	_check(FileAccess.file_exists("res://scenes/enemy.tscn"), "Enemy scene exists")
	if failures > 0:
		_finish()
		return
	var arena_script: Script = load("res://scripts/world/arena.gd") as Script
	var enemy_scene: PackedScene = load("res://scenes/enemy.tscn") as PackedScene
	_check(arena_script != null and arena_script.can_instantiate() and enemy_scene != null, "Modules parse and scene loads")
	if arena_script == null or not arena_script.can_instantiate() or enemy_scene == null:
		_finish()
		return
	var stage: Node2D = Node2D.new()
	root.add_child(stage)
	current_scene = stage
	var arena: Node2D = arena_script.new() as Node2D
	stage.add_child(arena)
	arena.call("setup")
	arena.call("setup")
	_check((arena.get("enemy_spawns") as Array).size() == 6, "Arena provides exactly six enemy spawns")
	var world_count: int = get_nodes_in_group("world").size()
	_check(world_count >= 9 and world_count < 20, "Arena setup is idempotent and creates solid obstacles")
	await physics_frame
	await physics_frame
	var route: PackedVector2Array = arena.call("find_path", Vector2(288, 320), Vector2(544, 320))
	_check(route.size() >= 4, "AStar creates a detour around the blocking crate")
	var route_clear: bool = true
	for i: int in range(route.size() - 1):
		var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(route[i], route[i + 1], 1)
		if not stage.get_world_2d().direct_space_state.intersect_ray(query).is_empty():
			route_clear = false
	_check(route_clear, "Every path segment avoids solid world collisions")
	var spawns_reachable: bool = true
	for spawn: Vector2 in arena.get("enemy_spawns"):
		var spawn_path: PackedVector2Array = arena.call("find_path", spawn, arena.get("player_spawn"))
		if spawn_path.is_empty():
			spawns_reachable = false
		for i: int in range(spawn_path.size() - 1):
			var spawn_query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(spawn_path[i], spawn_path[i + 1], 1)
			if not stage.get_world_2d().direct_space_state.intersect_ray(spawn_query).is_empty():
				spawns_reachable = false
	_check(spawns_reachable, "All six enemy spawns have collision-free routes to the player spawn")
	var blocked_ray: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(288, 320), Vector2(544, 320), 1)
	_check(not stage.get_world_2d().direct_space_state.intersect_ray(blocked_ray).is_empty(), "Crates block the direct line of fire")
	var boundary_ray: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(Vector2(64, 480), Vector2(-32, 480), 1)
	_check(not stage.get_world_2d().direct_space_state.intersect_ray(boundary_ray).is_empty(), "Arena boundary has real collision")
	var player: CharacterBody2D = CharacterBody2D.new()
	player.collision_layer = 2
	player.collision_mask = 1
	player.position = Vector2(544, 320)
	var player_shape: CollisionShape2D = CollisionShape2D.new()
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = 12.0
	player_shape.shape = circle
	player.add_child(player_shape)
	player.add_to_group("player")
	stage.add_child(player)
	var enemy: CharacterBody2D = enemy_scene.instantiate() as CharacterBody2D
	enemy.position = Vector2(288, 320)
	stage.add_child(enemy)
	enemy.call("configure", player, arena)
	enemy.set_physics_process(false)
	await physics_frame
	_check(not bool(enemy.call("has_line_of_sight")), "Enemy cannot see a player through a crate")
	player.position = Vector2(256, 224)
	await physics_frame
	_check(bool(enemy.call("has_line_of_sight")), "Enemy detects an unobstructed nearby player")
	enemy.call("_physics_process", 0.1)
	_check(String(enemy.get("state")) == "attack" or String(enemy.get("state")) == "chase", "Visible player triggers combat state")
	var shots_before: int = get_nodes_in_group("projectiles").size()
	enemy.call("_physics_process", 1.2)
	_check(get_nodes_in_group("projectiles").size() == shots_before + 1, "Visible player receives a live enemy projectile after cooldown")
	player.position = Vector2(544, 320)
	await physics_frame
	enemy.call("_physics_process", 0.1)
	_check(String(enemy.get("state")) == "search", "Breaking sight changes combat into search")
	shots_before = get_nodes_in_group("projectiles").size()
	enemy.call("_fire")
	_check(get_nodes_in_group("projectiles").size() == shots_before, "Shot-time sight query rejects firing through a crate")
	enemy.call("_physics_process", 3.0)
	_check(String(enemy.get("state")) == "return", "Search expires and sentinel returns to its post")
	enemy.position = Vector2(288, 320)
	enemy.call("_physics_process", 0.1)
	_check(String(enemy.get("state")) == "patrol", "Reaching home resumes patrol")
	enemy.call("_physics_process", 1.0)
	_check(enemy.velocity.length_squared() > 0.0, "Patrol uses the obstacle-avoiding route")
	var elimination_count: Array[int] = [0]
	enemy.connect("eliminated", func() -> void: elimination_count[0] += 1)
	enemy.call("take_damage", 1000.0)
	enemy.call("take_damage", 1000.0)
	_check(not bool(enemy.call("is_alive")), "Lethal damage marks enemy dead immediately")
	_check(enemy.velocity == Vector2.ZERO, "Enemy death clears movement on the same frame")
	_check(elimination_count[0] == 1, "Enemy emits elimination only once")
	shots_before = get_nodes_in_group("projectiles").size()
	enemy.call("_fire")
	enemy.call("_physics_process", 2.0)
	_check(enemy.velocity == Vector2.ZERO and get_nodes_in_group("projectiles").size() == shots_before, "Dead sentinel cannot move or produce shots")
	await process_frame
	_check(enemy.collision_layer == 0 and enemy.collision_mask == 0, "Dead enemy has collisions disabled")
	# Use real engine physics ticks: a direct _physics_process call can miss repeated
	# grid-cell recentering and incorrectly report patrol motion as progress.
	player.position = Vector2(-1000, -1000)
	var patrol_enemy: CharacterBody2D = enemy_scene.instantiate() as CharacterBody2D
	patrol_enemy.position = (arena.get("enemy_spawns") as Array[Vector2])[5]
	stage.add_child(patrol_enemy)
	patrol_enemy.call("configure", player, arena)
	var returning_enemy: CharacterBody2D = enemy_scene.instantiate() as CharacterBody2D
	returning_enemy.position = (arena.get("enemy_spawns") as Array[Vector2])[0]
	stage.add_child(returning_enemy)
	returning_enemy.call("configure", player, arena)
	returning_enemy.position += Vector2(0, 160)
	returning_enemy.set("state", &"return")
	var return_completed: bool = false
	for frame: int in range(720):
		await physics_frame
		if String(returning_enemy.get("state")) == "patrol":
			return_completed = true
	_check(int(patrol_enemy.get("_patrol_index")) >= 3, "Sixth default sentinel completes multiple patrol legs over 12 seconds of real physics")
	_check(return_completed and int(returning_enemy.get("_patrol_index")) > 0, "First default sentinel completes its return route and resumes real patrol")
	var no_route_enemy: CharacterBody2D = enemy_scene.instantiate() as CharacterBody2D
	no_route_enemy.position = Vector2(176, 256)
	stage.add_child(no_route_enemy)
	no_route_enemy.position += Vector2(0, 160)
	no_route_enemy.set("state", &"return")
	no_route_enemy.call("_physics_process", 0.1)
	_check(String(no_route_enemy.get("state")) == "return", "An empty return path away from home cannot be mistaken for arrival")
	stage.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("ENEMY TESTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
