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
func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	await process_frame
	event = InputEventKey.new()
	event.keycode = code
	event.pressed = false
	root.push_input(event)
	await process_frame
func _run() -> void:
	var game: Node = load("res://scenes/protocol_lab.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.player.set_physics_process(false)
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var runtime: Node = game.player.weapon.protocols
	check(runtime.owned.is_empty() and runtime.equipped == null, "独立入口初始没有自动获得或装备")
	check(get_nodes_in_group("enemies").size() == 6 and get_nodes_in_group("player").size() == 1, "独立入口沿用真实主战斗与六敌人")
	await key(KEY_F7)
	check(runtime.equipped == null, "未获得时F7不能装备")
	await key(KEY_F6)
	check(runtime.owned.size() == 1, "真实视口输入F6获得协议")
	await key(KEY_F6)
	check(runtime.owned.size() == 1, "重复F6不复制协议")
	await key(KEY_F7)
	check(runtime.equipped != null and runtime.charges == 0, "真实视口输入F7装备")
	var target: Node = get_nodes_in_group("enemies")[0]
	runtime.create_attack().resolve_damage(target, 25.0)
	check(runtime.charges == 1, "调试入口连接真实敌人Health")
	check("充能 1/3" in game._protocol_label.text, "最小提示实时显示充能")
	await key(KEY_F7)
	check(runtime.charges == 1, "重复装备不刷新充能")
	await key(KEY_F8)
	check(runtime.equipped == null and runtime.charges == 0 and runtime.owned.size() == 1, "F8卸装清充能并保留所有权")
	await key(KEY_F8)
	check(runtime.equipped == null and runtime.charges == 0, "重复卸载无副作用")
	await key(KEY_F7)
	check(runtime.equipped != null, "卸载后可以再次装备")
	game.toggle_pause()
	await key(KEY_F8)
	check(runtime.equipped != null, "暂停时调试输入不修改协议")
	game.toggle_pause()
	game.player.take_damage(1000.0)
	check(not runtime.active and runtime.owned.is_empty() and runtime.equipped == null and runtime.charges == 0, "真实死亡清空调试运行态")
	await key(KEY_F6)
	await key(KEY_F7)
	check(runtime.owned.is_empty() and runtime.equipped == null, "死亡后不能用调试键恢复本局装备")
	game.restart()
	await process_frame
	await process_frame
	await physics_frame
	game = current_scene
	check(game.has_node("ProtocolDebug") and game.player.weapon.protocols.owned.is_empty(), "真实重开仍进入协议实验且状态全新")
	game.queue_free()
	await create_timer(0.2).timeout
	check(get_nodes_in_group("player").is_empty() and get_nodes_in_group("enemies").is_empty(), "调试入口退出释放原角色")
	print("M03 LAB: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
