extends SceneTree

class FakeHealth extends Node:
	var current: float = 73.0
	var max_health: float = 100.0

class FakeState extends RefCounted:
	var ammo: int = 17
	var reserve: int = 83
	var reloading: bool = false
	var reload_remaining: float = 0.0

class FakeConfig extends Resource:
	var uses_energy: bool = false
	var magazine_size: int = 30
	var reload_time: float = 1.4

class FakeWeapon extends Node:
	var state := FakeState.new()
	var config := FakeConfig.new()

class FakePlayer extends Node:
	var health := FakeHealth.new()
	var weapon := FakeWeapon.new()
	var dash_cooldown_remaining: float = 0.0
	func _init() -> void:
		add_child(health)
		add_child(weapon)

class FakeGame extends Node:
	var remaining: int = 6
	var elapsed: float = 65.5
	var status: String = "active"
	var restart_count: int = 0
	var quit_count: int = 0
	func toggle_pause() -> void:
		get_tree().paused = not get_tree().paused
	func restart() -> void:
		restart_count += 1
	func quit_game() -> void:
		quit_count += 1

var failures: Array[String] = []
var check_count: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	check_count += 1
	if not condition:
		failures.append(message)
		push_error(message)

func _run() -> void:
	root.size = Vector2i(960, 540)
	if not FileAccess.file_exists("res://scripts/ui/hud.gd"):
		push_error("RED: HUD module missing; bind and state presentation cannot be exercised")
		quit(1)
		return
	var script = load("res://scripts/ui/hud.gd")
	if script == null or not script.can_instantiate():
		push_error("HUD script cannot instantiate")
		quit(1)
		return
	var game := FakeGame.new()
	var player := FakePlayer.new()
	root.add_child(game)
	root.add_child(player)
	var hud = script.new()
	root.add_child(hud)
	hud.bind(player, game)
	await process_frame
	hud._process(0.016)
	check(hud.process_mode == Node.PROCESS_MODE_ALWAYS, "HUD must process while paused")
	print("layout: ", hud.find_child("OverlayCard", true, false).position, ", health: ", hud.find_child("HealthBar", true, false).size, ", protocol: ", hud.find_child("Protocol", true, false).position)
	check(hud.find_child("OverlayCard", true, false).position.is_equal_approx(Vector2(262, 115)), "Overlay card must be centered inside 960x540 viewport")
	check(hud.find_child("HealthBar", true, false).size.y <= 6, "Health bar must retain thin tactical layout")
	check(hud.find_child("Protocol", true, false).position.x >= 0, "Protocol label must stay inside footer")
	check(hud.find_child("HealthText", true, false).text == "073 / 100", "HUD reads health contract")
	check(hud.find_child("AmmoText", true, false).text == "17", "HUD reads ammo contract")
	check(hud.find_child("ReserveText", true, false).text == "/ 083", "HUD reads reserve contract")
	check(hud.find_child("EnemyText", true, false).text == "06", "HUD reads remaining enemies")
	check(hud.find_child("TimeText", true, false).text == "01:05", "HUD formats elapsed game time")
	check(not hud.find_child("Overlay", true, false).visible, "Active game has no overlay")
	for node: Node in hud.find_children("*", "Control", true, false):
		check(node.mouse_filter == (Control.MOUSE_FILTER_STOP if node is Button else Control.MOUSE_FILTER_IGNORE), "Only buttons may intercept pointer: " + node.name)
	player.health.current = 24
	player.weapon.state.reloading = true
	player.weapon.state.reload_remaining = 0.7
	player.dash_cooldown_remaining = 0.9
	hud._process(0.016)
	check(hud.find_child("HealthText", true, false).text == "024 / 100", "HUD responds to health changes")
	check("装填" in hud.find_child("WeaponStatus", true, false).text, "Reload state is visible")
	check("0.9" in hud.find_child("DashText", true, false).text, "Dash cooldown is visible")
	paused = true
	hud._process(0.016)
	check(hud.find_child("Overlay", true, false).visible, "Paused game shows overlay")
	check(hud.find_child("OverlayTitle", true, false).text == "战术暂停", "Paused overlay title")
	click_button(hud.find_child("ContinueButton", true, false))
	check(not paused, "Continue button calls game pause API")
	game.status = "dead"
	hud._process(0.016)
	check(hud.find_child("OverlayTitle", true, false).text == "信号中断", "Death overlay title")
	check(not hud.find_child("ContinueButton", true, false).visible, "Death cannot continue")
	click_button(hud.find_child("RetryButton", true, false))
	check(game.restart_count == 1, "Retry button calls game restart API")
	game.status = "cleared"
	hud._process(0.016)
	check(hud.find_child("OverlayTitle", true, false).text == "区域肃清", "Cleared overlay title")
	click_button(hud.find_child("QuitButton", true, false))
	check(game.quit_count == 1, "Quit button calls game quit API")
	print("HUD CONTRACT CHECK: ", "PASS" if failures.is_empty() else "FAIL", ", ", check_count, " checks; ", failures.size(), " failures")
	game.free()
	player.free()
	hud.free()
	quit(0 if failures.is_empty() else 1)




func click_button(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)

