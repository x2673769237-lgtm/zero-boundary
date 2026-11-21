extends Node2D
## 本局唯一协调器；场景重载就是状态边界，不保存跨局引用。
var arena: Node2D
var player: CharacterBody2D
var hud: CanvasLayer
var remaining: int = 0
var elapsed: float = 0.0
var status: String = "active"
var restarting: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	arena = preload("res://scripts/world/arena.gd").new()
	arena.name = "IndustrialArena"
	add_child(arena)
	arena.setup()
	player = preload("res://scenes/player.tscn").instantiate()
	player.position = arena.player_spawn
	add_child(player)
	if scene_file_path == "res://scenes/main.tscn":
		add_child(preload("res://scripts/world/energy_supply.gd").new())
	for cargo: Node2D in arena.cargo_visuals:
		cargo.set_observer(player)
	var outline: Node2D = preload("res://scripts/visual/occlusion_outline.gd").new()
	outline.name = "OcclusionOutline"
	outline.occluders = arena.cargo_visuals
	player.add_child(outline)
	player.health.died.connect(_on_player_died)
	for spawn: Vector2 in arena.enemy_spawns:
		var enemy: CharacterBody2D = preload("res://scenes/enemy.tscn").instantiate()
		enemy.process_mode = Node.PROCESS_MODE_PAUSABLE
		enemy.position = spawn
		add_child(enemy)
		enemy.configure(player, arena)
		enemy.eliminated.connect(_on_enemy_eliminated)
		remaining += 1
	hud = preload("res://scripts/ui/hud.gd").new()
	hud.name = "HUD"
	add_child(hud)
	hud.bind(player, self)
	var crosshair: Node2D = preload("res://scripts/ui/crosshair.gd").new()
	add_child(crosshair)

func _process(delta: float) -> void:
	if status == "active" and not get_tree().paused:
		elapsed += delta
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if get_tree().paused or status != "active" else Input.MOUSE_MODE_HIDDEN

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not event.is_echo():
		toggle_pause()
		get_viewport().set_input_as_handled()

func toggle_pause() -> void:
	if status == "active" and not restarting:
		get_tree().paused = not get_tree().paused

func restart() -> void:
	if restarting:
		return
	restarting = true
	get_tree().paused = false
	for action: String in ["move_up", "move_down", "move_left", "move_right", "shoot", "dash", "reload"]:
		Input.action_release(action)
	call_deferred("_reload_scene")

func _reload_scene() -> void:
	var result: Error = get_tree().reload_current_scene()
	if result != OK:
		restarting = false
		push_error("重试场景加载失败：%s" % error_string(result))

func quit_game() -> void:
	get_tree().paused = false
	get_tree().quit()

func _on_player_died() -> void:
	if status != "active":
		return
	status = "dead"
	_stop_combat()

func _on_enemy_eliminated() -> void:
	remaining = maxi(0, remaining - 1)
	if remaining == 0 and status == "active":
		status = "cleared"
		_stop_combat()

func _stop_combat() -> void:
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	player.weapon.state.cancel()
	for enemy: Node in get_tree().get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	for bullet: Node in get_tree().get_nodes_in_group("projectiles"):
		# queue_free延迟到帧末；先同步消费，防止同帧后续弹丸改写结算。
		bullet.consumed = true
		bullet.set_physics_process(false)
		bullet.queue_free()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and status == "active":
		get_tree().paused = true

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
