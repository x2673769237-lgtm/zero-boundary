extends SceneTree
## M02: exercise the shipped Game/Player/Health/WeaponState/HUD together.

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	call_deferred("_run")


func check(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)


func _run() -> void:
	root.size = Vector2i(960, 540)
	await _test_reload_config()
	await _test_started_reload_duration()
	await _test_health_and_death()
	await _test_ammo_hints()
	await _test_rebind_and_restart()
	paused = false
	print("M02 HUD TESTS: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _new_game() -> Node2D:
	var game: Node2D = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	_freeze_simulation(game)
	return game


func _freeze_simulation(game: Node) -> void:
	# Freeze external inputs and AI only; state changes below use production APIs.
	# This legacy suite intentionally exercises manual-magazine HUD compatibility.
	game.player.weapon.config.uses_energy = false
	game.set_process(false)
	game.player.set_physics_process(false)
	game.hud.set_process(false)
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
		enemy.set_process(false)


func _refresh(game: Node) -> void:
	game.hud._process(0.0)


func _label(game: Node, node_name: String) -> String:
	return (game.hud.find_child(node_name, true, false) as Label).text


func _bar(game: Node, node_name: String) -> ProgressBar:
	return game.hud.find_child(node_name, true, false) as ProgressBar


func _spend_rounds(state: RefCounted, amount: int) -> bool:
	for _index: int in range(amount):
		state.tick(0.125)
		if not state.try_fire():
			return false
	return true


func _release_game(game: Node) -> void:
	paused = false
	game.queue_free()
	await process_frame


func _test_reload_config() -> void:
	var game: Node2D = _new_game()
	await process_frame
	var state: RefCounted = game.player.weapon.state
	var config: Resource = game.player.weapon.config
	for duration: float in [1.4, 2.8, 0.7]:
		config.reload_duration = duration
		check(_spend_rounds(state, 30), "%.1fs fixture empties a real magazine" % duration)
		check(state.start_reload(), "%.1fs real reload starts" % duration)
		_refresh(game)
		var bar: ProgressBar = _bar(game, "ReloadBar")
		check(bar.visible and not _bar(game, "MagazineBar").visible, "%.1fs reload swaps magazine/progress visibility" % duration)
		check(is_equal_approx(bar.value, 0.0), "%.1fs reload starts at 0%%; actual %.2f%%" % [duration, bar.value])
		state.tick(duration * 0.25)
		_refresh(game)
		check(is_equal_approx(bar.value, 25.0), "%.1fs reload quarter-time shows 25%%; actual %.2f%%" % [duration, bar.value])
		check("%.1f" % state.reload_remaining in _label(game, "WeaponStatus"), "%.1fs countdown reads real remaining time" % duration)
		state.tick(duration * 0.25)
		_refresh(game)
		check(is_equal_approx(bar.value, 50.0), "%.1fs reload half-time shows 50%%; actual %.2f%%" % [duration, bar.value])
		state.tick(duration * 0.5)
		_refresh(game)
		check(not bar.visible and _bar(game, "MagazineBar").visible, "%.1fs completed reload hides progress" % duration)
		check(_label(game, "AmmoText") == "30" and _label(game, "ReserveText") == "/ %03d" % state.reserve, "%.1fs completed reload reads new ammo/reserve" % duration)
	await _release_game(game)


func _test_health_and_death() -> void:
	var game: Node2D = _new_game()
	await process_frame
	var health: Node = game.player.health
	var state: RefCounted = game.player.weapon.state
	game.player.take_damage(27.0)
	_refresh(game)
	check(_label(game, "HealthText") == "073 / 100" and is_equal_approx(_bar(game, "HealthBar").value, 73.0), "Damage updates real health text and ratio")
	check(_spend_rounds(state, 4) and state.start_reload(), "Death fixture starts real partial-magazine reload")
	state.tick(0.4)
	_refresh(game)
	check(_bar(game, "ReloadBar").visible, "Live reload is visible before death")
	game.player.take_damage(1000.0)
	_refresh(game)
	check(health.dead and game.status == "dead" and state.disabled, "Real lethal damage stops combat")
	check(_label(game, "HealthText") == "000 / 100" and is_zero_approx(_bar(game, "HealthBar").value), "Dead health display reaches zero")
	check(not state.reloading and not _bar(game, "ReloadBar").visible and "装填" not in _label(game, "WeaponStatus"), "Death cancels and hides in-progress reload")
	check((game.hud.find_child("Overlay", true, false) as Control).visible and _label(game, "OverlayTitle") == "信号中断", "Death overlay follows real game status")
	game.player.take_damage(25.0)
	_refresh(game)
	check(_label(game, "HealthText") == "000 / 100" and not state.start_reload(), "Post-death damage/reload cannot revive stale HUD state")
	await _release_game(game)


func _test_started_reload_duration() -> void:
	var game: Node2D = _new_game()
	await process_frame
	var state: RefCounted = game.player.weapon.state
	var config: Resource = game.player.weapon.config
	check(_spend_rounds(state, 30) and state.start_reload(), "Config-change fixture begins a real 1.4s reload")
	state.tick(0.35)
	_refresh(game)
	check(is_equal_approx(_bar(game, "ReloadBar").value, 25.0), "Started reload reaches quarter-time before config changes")
	# WeaponState captures duration at start. Editing next-reload tuning must not
	# move an already-running HUD progress bar or require the HUD to track time.
	config.reload_duration = 2.8
	state.tick(0.35)
	game.hud.bind(game.player, game)
	_refresh(game)
	check(is_equal_approx(state.reload_remaining, 0.7), "Live config change does not retime the started reload")
	check(is_equal_approx(_bar(game, "ReloadBar").value, 50.0), "HUD keeps started reload duration after config changes and rebind")
	state.tick(0.7)
	_refresh(game)
	check(not _bar(game, "ReloadBar").visible and _label(game, "AmmoText") == "30", "Started reload completes on original schedule")
	await _release_game(game)


func _test_ammo_hints() -> void:
	var game: Node2D = _new_game()
	await process_frame
	var state: RefCounted = game.player.weapon.state
	check(_spend_rounds(state, 30), "Empty-magazine fixture uses real shots")
	_refresh(game)
	check(_label(game, "AmmoText") == "00" and _label(game, "WeaponStatus") == "R 换弹", "Empty magazine with reserve prompts reload")
	check(is_zero_approx(_bar(game, "MagazineBar").value), "Empty magazine ratio reaches zero")
	for _index: int in range(4):
		check(state.start_reload(), "Remaining reserve reload is allowed")
		state.tick(1.4)
		if state.reserve > 0:
			check(_spend_rounds(state, 30), "Spend a replenished magazine without creating ammo")
	_refresh(game)
	check(state.ammo == 30 and state.reserve == 0 and _label(game, "ReserveText") == "/ 000", "Last reserve transfer is reflected without hiding loaded rounds")
	check(_label(game, "WeaponStatus") == "全自动", "Zero reserve with loaded rounds remains usable")
	check(_spend_rounds(state, 30), "Final loaded magazine remains fireable")
	_refresh(game)
	check(not state.start_reload() and _label(game, "AmmoText") == "00" and _label(game, "ReserveText") == "/ 000", "Complete exhaustion cannot start a reload")
	check(_label(game, "WeaponStatus") == "弹药耗尽" and not _bar(game, "ReloadBar").visible, "Complete exhaustion has an accurate status and no phantom reload")
	await _release_game(game)


func _test_rebind_and_restart() -> void:
	var game: Node2D = _new_game()
	await process_frame
	var old_hud: WeakRef = weakref(game.hud)
	var old_player: WeakRef = weakref(game.player)
	for _index: int in range(4):
		game.hud.bind(game.player, game)
	check(game.hud.find_children("TacticalHUD", "Control", true, false).size() == 1, "Repeated bind keeps one HUD tree")
	for name: String in ["ContinueButton", "RetryButton", "QuitButton"]:
		var button: Button = game.hud.find_child(name, true, false)
		check(button.get_signal_connection_list("pressed").size() == 1, "Repeated bind does not duplicate " + name + " callback")
	game.player.take_damage(40.0)
	check(_spend_rounds(game.player.weapon.state, 3), "Restart fixture changes real magazine state")
	game.toggle_pause()
	_refresh(game)
	check(paused and (game.hud.find_child("Overlay", true, false) as Control).visible, "Real pause remains visible after repeated binding")
	var retry: Button = game.hud.find_child("RetryButton", true, false)
	retry.pressed.emit()
	await process_frame
	await process_frame
	var fresh: Node = current_scene
	_freeze_simulation(fresh)
	_refresh(fresh)
	check(old_hud.get_ref() == null and old_player.get_ref() == null, "Real restart releases old HUD/player references")
	check(not paused and fresh.status == "active" and _label(fresh, "HealthText") == "100 / 100", "Restart resets live health and pause display")
	check(_label(fresh, "AmmoText") == "30" and _label(fresh, "ReserveText") == "/ 120" and not _bar(fresh, "ReloadBar").visible, "Restart resets ammo/reserve/reload display")
	check(get_nodes_in_group("player").size() == 1 and fresh.find_children("HUD", "CanvasLayer", true, false).size() == 1, "Real restart creates one player and one HUD")
	await _release_game(fresh)
