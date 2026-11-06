extends SceneTree
var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _game_with_loop() -> Node:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = 22050
	var data := PackedByteArray()
	data.resize(4410)
	sample.data = data
	sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sample.loop_begin = 0
	sample.loop_end = 2205
	game.player.weapon.config.fire_sound = sample
	game.player.weapon.try_shoot()
	return game

func _run() -> void:
	var game: Node = _game_with_loop()
	var weapon: Node2D = game.player.weapon
	check(weapon.sound.playing, "循环测试音频实际开始播放")
	var cancellations: Array[int] = [0]
	if weapon.state.has_signal("cancelled"):
		weapon.state.cancelled.connect(func() -> void: cancellations[0] += 1)
	game.player.take_damage(1000.0)
	weapon.state.cancel()
	await process_frame
	check(game.status == "dead" and not weapon.sound.playing, "玩家死亡即时停止配置枪声")
	check(cancellations[0] == 1, "重复取消只发一次通知")
	check(weapon.recoil == 0.0 and weapon.flash == 0.0, "结算同步清除枪械反馈")
	await _cleanup(game)
	game = _game_with_loop()
	weapon = game.player.weapon
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.take_damage(1000.0)
	await process_frame
	check(game.status == "cleared" and not weapon.sound.playing, "清场也停止配置枪声")
	await _cleanup(game)
	game = _game_with_loop()
	weapon = game.player.weapon
	await create_timer(0.3).timeout
	check(game.status == "active" and not weapon.sound.playing, "单次射击不会因循环资源永久发声")
	await _cleanup(game)
	print("M02 AUDIO: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _cleanup(game: Node) -> void:
	# 所有断言完成后释放场景，并让音频线程完成队列清理。
	game.queue_free()
	await process_frame
	await create_timer(0.15).timeout
