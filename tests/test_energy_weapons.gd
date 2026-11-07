extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FAIL: ", label)

func run() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.player.set_physics_process(false)
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var gun: Node2D = game.player.weapon
	var animation: Node2D = game.player.get_node("VisualController").animation
	var hud_status: Label = game.hud.find_child("WeaponStatus", true, false)
	var charge_bar: ProgressBar = game.hud.find_child("ReloadBar", true, false)
	check(gun.state.get_energy_status() == "ready" and not gun.state.start_reload(), "charged rifle is ready and rejects manual reload")
	gun.state.ammo = 1
	gun.aim_at(game.player.global_position + Vector2(80, -36))
	check(gun.try_shoot() and gun.state.ammo == 0, "last shot spends current energy")
	check(gun.state.get_energy_status() == "charging" and gun.state.charge_remaining > 0 and not gun.state.reloading, "empty cell enters automatic charge without reload pose")
	var before: float = gun.state.charge_remaining
	paused = true
	gun.tick(0.7)
	check(gun.state.charge_remaining == before, "pause freezes automatic charge")
	paused = false
	gun.tick(0.7)
	check(gun.state.ammo == 0 and gun.state.reserve == 120 and not gun.try_shoot(), "automatic recharge cannot transfer reserve early")
	game.hud._process(0.0)
	check(hud_status.text.begins_with("补能") and charge_bar.visible and is_equal_approx(charge_bar.value, 50.0), "HUD displays half of actual automatic recharge")
	game.player.get_node("VisualController")._process(0.2)
	check(animation.get_state() != "reload", "production character never plays a reload during energy charge")
	gun.tick(0.7)
	check(gun.state.ammo == 30 and gun.state.reserve == 90 and gun.state.get_energy_status() == "ready", "empty cell automatically charges from finite reserve")
	gun.state.ammo = 0
	gun.state.reserve = 7
	gun.tick(1.4)
	check(gun.state.ammo == 7 and gun.state.reserve == 0 and gun.state.get_energy_status() == "ready", "last partial reserve transfers once and can still fire")
	gun.state.ammo = 1
	check(gun.try_shoot() and gun.state.get_energy_status() == "empty", "exhausting both pools gives empty status")
	gun.tick(5.0)
	check(gun.state.ammo == 0 and gun.state.reserve == 0 and not gun.try_shoot(), "fully empty gun never generates free energy")
	game.hud._process(0.0)
	check(hud_status.text == "能量耗尽" and not charge_bar.visible and hud_status.get_theme_color("font_color") == Color("ff6a65"), "empty HUD matches the red gun light")
	check(gun.state.refill_energy() and gun.state.get_energy_status() == "ready" and gun.state.ammo == 30 and gun.state.reserve == 120, "external supply restores charged status")
	game.hud._process(0.0)
	check(hud_status.text == "能量就绪" and hud_status.get_theme_color("font_color") == Color("62cfff"), "replenished HUD matches the blue gun light")
	check(not gun.state.refill_energy(), "full energy cannot take a redundant supply")
	check(gun.equip_weapon("k9") and gun.state.get_energy_status() == "ready", "pistol is also an energy firearm")
	gun.tick(0.2)
	gun.state.ammo = 1
	check(gun.try_shoot() and gun.state.get_energy_status() == "charging", "pistol starts its own automatic charge")
	var pistol: RefCounted = gun.state
	check(gun.equip_weapon("grenade") and gun.state.get_energy_status() == "none" and not gun.state.refill_energy(), "held prop stays noncombat")
	gun.tick(1.1)
	check(pistol.ammo == 12 and pistol.reserve == 48, "holstered pistol finishes its own charge")
	check(gun.equip_weapon("ar08") and gun.state.ammo == 30 and gun.state.reserve == 120, "pistol does not spend rifle reserve")
	var rifle: RefCounted = gun.state
	var supply: Node2D = game.get_node_or_null("EnergySupply")
	check(supply != null, "actual main contains an energy supply point")
	if supply != null:
		rifle.ammo = 0
		rifle.reserve = 0
		pistol.ammo = 0
		pistol.reserve = 0
		check(not supply.try_resupply(), "far player cannot use supply")
		game.player.global_position = supply.global_position
		paused = true
		check(not supply.try_resupply(), "pause blocks supply")
		paused = false
		check(gun.equip_weapon("grenade"), "supply can be approached with held prop")
		var event := InputEventKey.new()
		event.physical_keycode = KEY_E
		event.pressed = true
		root.push_input(event, true)
		check(rifle.ammo == 30 and rifle.reserve == 120 and pistol.ammo == 12 and pistol.reserve == 60, "actual E replenishes both energy guns")
		check(gun.get_weapon_id() == "grenade" and not supply.try_resupply(), "supply leaves held item equipped and avoids redundant refill")
		gun.equip_weapon("ar08")
	game.player.take_damage(10000)
	check(not gun.state.refill_energy() and not gun.try_shoot(), "death prevents supply and firing")
	check(supply == null or not supply.try_resupply(), "dead player cannot use supply point")
	game.free()
	await process_frame
	print("ENERGY WEAPONS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
