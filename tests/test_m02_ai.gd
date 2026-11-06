extends SceneTree
## M02: exercise production AI through real scenes and physics, without changing visuals.

const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const PROJECTILE_SCRIPT: Script = preload("res://scripts/combat/projectile.gd")

var checks: int = 0
var failures: int = 0
var _enemy_shots: int = 0
var _shots_by_shooter: Dictionary = {}


func _initialize() -> void:
	node_added.connect(_observe_node_added)
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: ", description)
	else:
		failures += 1
		printerr("FAIL: ", description)


func _observe_node_added(node: Node) -> void:
	if node.get_script() != PROJECTILE_SCRIPT or int(node.get("mask")) != 3:
		return
	_enemy_shots += 1
	var excluded: Array[RID] = node.get("excluded")
	if not excluded.is_empty():
		var shooter: RID = excluded[0]
		_shots_by_shooter[shooter] = int(_shots_by_shooter.get(shooter, 0)) + 1


func _shots_for(shooter: RID) -> int:
	return int(_shots_by_shooter.get(shooter, 0))


func _spawn_game() -> Node:
	var game: Node = MAIN_SCENE.instantiate()
	root.add_child(game)
	current_scene = game
	var player: CharacterBody2D = game.get("player") as CharacterBody2D
	# Disable input-driven movement only in the fixture. Damage and AI remain real.
	player.set_physics_process(false)
	var health: Node = player.get("health") as Node
	health.set("max_health", 100000.0)
	health.call("reset")
	return game


func _wait_physics(frames: int) -> void:
	for frame: int in range(frames):
		await physics_frame


func _dispose_game(game: Node) -> void:
	game.queue_free()
	await process_frame
	await process_frame
	current_scene = null


func _run() -> void:
	print("M02 AI BASELINE: production main scene, real 60 Hz physics; no direct AI tick calls")
	await _test_sight_and_player_death()
	await _test_enemy_death()
	await _test_six_enemy_combat_and_restart()
	_check(get_nodes_in_group("enemies").is_empty() and get_nodes_in_group("projectiles").is_empty(), "All test scenes release their enemies and projectiles")
	print("M02 AI TESTS: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _test_sight_and_player_death() -> void:
	var game: Node = _spawn_game()
	var player: CharacterBody2D = game.get("player") as CharacterBody2D
	var enemies: Array[Node] = get_nodes_in_group("enemies")
	for other: Node in enemies:
		other.set_physics_process(false)
	var enemy: CharacterBody2D = enemies[0] as CharacterBody2D
	enemy.position = Vector2(176, 480)
	player.position = Vector2(400, 480)
	# Let PhysicsServer register both teleports before enabling real AI movement.
	await _wait_physics(2)
	enemy.set_physics_process(true)
	var shots_before: int = _enemy_shots
	await _wait_physics(100)
	_check(String(enemy.get("state")) == "attack" and bool(enemy.call("has_line_of_sight")), "A real sentinel acquires a visible player and attacks")
	_check(_enemy_shots > shots_before and float(player.get("health").get("current")) < 100000.0, "A real enemy projectile reaches and damages the player")

	var wall: StaticBody2D = StaticBody2D.new()
	wall.position = Vector2(288, 480)
	wall.collision_layer = 1
	wall.collision_mask = 0
	var shape_node: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(16, 160)
	shape_node.shape = shape
	wall.add_child(shape_node)
	game.add_child(wall)
	# Drain any projectile already beyond the new obstruction before measuring.
	await _wait_physics(35)
	shots_before = _enemy_shots
	var health_before: float = float(player.get("health").get("current"))
	await _wait_physics(90)
	_check(not bool(enemy.call("has_line_of_sight")), "An inserted world collider breaks actual physics line of sight")
	_check(_enemy_shots == shots_before and float(player.get("health").get("current")) == health_before, "Sight loss prevents new shots and wall-penetrating damage for a full fire interval")
	wall.queue_free()
	await _wait_physics(90)
	_check(_enemy_shots > shots_before and bool(enemy.call("has_line_of_sight")), "Removing the collider allows the existing sentinel to reacquire and fire")

	# Start a genuine chase, then kill the player through the shared Health component.
	enemy.set_physics_process(false)
	enemy.position = Vector2(176, 480)
	player.position = Vector2(552, 480)
	await _wait_physics(2)
	enemy.set_physics_process(true)
	await _wait_physics(12)
	_check(String(enemy.get("state")) == "chase" and enemy.velocity.length_squared() > 1.0, "Player-death fixture begins during an actual moving chase")
	player.call("take_damage", 1000000.0)
	var frozen_positions: Array[Vector2] = []
	var stopped_immediately: bool = true
	for other: Node in enemies:
		frozen_positions.append((other as Node2D).global_position)
		stopped_immediately = stopped_immediately and not other.is_physics_processing()
	shots_before = _enemy_shots
	_check(String(game.get("status")) == "dead" and stopped_immediately, "Player death synchronously disables all enemy physics in the real Game")
	await _wait_physics(180)
	var positions_unchanged: bool = true
	for index: int in range(enemies.size()):
		positions_unchanged = positions_unchanged and (enemies[index] as Node2D).global_position.is_equal_approx(frozen_positions[index])
	_check(positions_unchanged and _enemy_shots == shots_before, "For three seconds after player death no enemy moves or produces another shot")
	_check(get_nodes_in_group("projectiles").is_empty(), "Player-death settlement removes all in-flight projectiles")
	await _dispose_game(game)


func _test_enemy_death() -> void:
	var game: Node = _spawn_game()
	var player: CharacterBody2D = game.get("player") as CharacterBody2D
	for other: Node in get_nodes_in_group("enemies"):
		other.set_physics_process(false)
	var enemy: CharacterBody2D = get_nodes_in_group("enemies")[0] as CharacterBody2D
	enemy.position = Vector2(176, 480)
	player.position = Vector2(552, 480)
	await _wait_physics(2)
	enemy.set_physics_process(true)
	await _wait_physics(12)
	_check(String(enemy.get("state")) == "chase" and enemy.velocity.length_squared() > 1.0, "Enemy-death fixture begins during an actual moving chase")
	var eliminated: Array[int] = [0]
	enemy.connect("eliminated", func() -> void: eliminated[0] += 1)
	var shooter: RID = enemy.get_rid()
	var shots_before: int = _shots_for(shooter)
	var remaining_before: int = int(game.get("remaining"))
	var death_position: Vector2 = enemy.global_position
	enemy.call("take_damage", 1000.0)
	enemy.call("take_damage", 1000.0)
	_check(not bool(enemy.call("is_alive")) and enemy.velocity == Vector2.ZERO and not enemy.is_physics_processing(), "Lethal enemy damage immediately stops an ongoing chase")
	_check(eliminated[0] == 1 and int(game.get("remaining")) == remaining_before - 1, "Repeated lethal requests emit one signal and decrement the real Game only once")
	await _wait_physics(40)
	_check(is_instance_valid(enemy) and enemy.global_position.is_equal_approx(death_position), "The death remnant does not continue moving")
	_check(enemy.collision_layer == 0 and enemy.collision_mask == 0 and _shots_for(shooter) == shots_before, "The dead sentinel cannot block actors or create new projectiles")
	await _wait_physics(80)
	_check(not is_instance_valid(enemy), "The dead sentinel and its child components are eventually released")
	_check(int(game.get("remaining")) == 5 and String(game.get("status")) == "active", "Releasing a corpse does not emit elimination a second time")
	await _dispose_game(game)


func _test_six_enemy_combat_and_restart() -> void:
	var game: Node = _spawn_game()
	var player: CharacterBody2D = game.get("player") as CharacterBody2D
	player.position = Vector2(784, 656)
	var enemies: Array[Node] = get_nodes_in_group("enemies")
	var positions: Array[Vector2] = [Vector2(592, 560), Vector2(656, 560), Vector2(720, 560), Vector2(848, 560), Vector2(912, 560), Vector2(976, 560)]
	var shooters: Array[RID] = []
	for index: int in range(enemies.size()):
		var enemy: CharacterBody2D = enemies[index] as CharacterBody2D
		enemy.set_physics_process(false)
		enemy.position = positions[index]
		shooters.append(enemy.get_rid())
	await _wait_physics(2)
	for enemy: Node in enemies:
		enemy.set_physics_process(true)
	await _wait_physics(360)
	var all_attack: bool = true
	var all_fire: bool = true
	for index: int in range(enemies.size()):
		all_attack = all_attack and String(enemies[index].get("state")) == "attack" and bool(enemies[index].call("is_alive"))
		all_fire = all_fire and _shots_for(shooters[index]) >= 3
	_check(all_attack and String(game.get("status")) == "active", "Six real sentinels sustain simultaneous combat without losing their targets")
	_check(all_fire and float(player.get("health").get("current")) < 100000.0, "Every sentinel independently fires repeatedly during six seconds of combat")
	var after_death_counts: Array[int] = []
	for index: int in range(3):
		enemies[index].call("take_damage", 1000.0)
		enemies[index].call("take_damage", 1000.0)
	for shooter: RID in shooters:
		after_death_counts.append(_shots_for(shooter))
	await _wait_physics(180)
	var dead_stopped: bool = true
	var survivors_fire: bool = true
	for index: int in range(3):
		dead_stopped = dead_stopped and _shots_for(shooters[index]) == after_death_counts[index]
	for index: int in range(3, 6):
		survivors_fire = survivors_fire and _shots_for(shooters[index]) > after_death_counts[index]
	_check(dead_stopped and survivors_fire and int(game.get("remaining")) == 3, "Killing half the enemies stops only their firing and preserves the other three attack loops")

	var old_refs: Array[WeakRef] = []
	for enemy: Node in get_nodes_in_group("enemies"):
		old_refs.append(weakref(enemy))
	old_refs.append(weakref(player))
	for cycle: int in range(3):
		game.call("restart")
		game.call("restart")
		await process_frame
		await process_frame
		await _wait_physics(3)
		game = current_scene
		player = game.get("player") as CharacterBody2D
		enemies = get_nodes_in_group("enemies")
		_check(String(game.get("status")) == "active" and int(game.get("remaining")) == 6 and enemies.size() == 6, "Actual restart %d creates exactly six living enemies and fresh state" % (cycle + 1))
		var correct_target: bool = true
		for enemy: Node in enemies:
			correct_target = correct_target and enemy.get("_player") == player and bool(enemy.call("is_alive"))
		_check(correct_target and get_nodes_in_group("player").size() == 1, "Actual restart %d binds every enemy to the new single player" % (cycle + 1))
		enemies[0].call("take_damage", 1000.0)
		enemies[0].call("take_damage", 1000.0)
		_check(int(game.get("remaining")) == 5, "Actual restart %d has no duplicate elimination signal subscriptions" % (cycle + 1))
	var old_references_released: bool = true
	for old_ref: WeakRef in old_refs:
		old_references_released = old_references_released and old_ref.get_ref() == null
	_check(old_references_released, "Restart releases the former player and all surviving old enemy references")
	await _dispose_game(game)
