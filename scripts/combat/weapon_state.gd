extends RefCounted
signal cancelled

var config: Resource
var ammo: int
var reserve: int
var cooldown: float = 0.0
var reloading: bool = false
var reload_remaining: float = 0.0
var reload_total: float = 0.0
var charge_remaining: float = 0.0
var charge_total: float = 0.0
var disabled: bool = false

func _init(data: Resource = null) -> void:
	config = data if data != null else preload("res://scripts/combat/weapon_config.gd").new()
	ammo = maxi(1, config.magazine_size) if config.can_fire else 0
	reserve = maxi(0, config.starting_reserve) if config.can_fire else 0

func tick(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0 or disabled:
		return
	# 保留正常物理步的余量，避免8发/秒在60Hz下被量化成7.5发/秒。
	cooldown = cooldown - delta if cooldown > 0.0 else 0.0
	# 丢弃卡顿累积的一整发以上债务，不能在同一帧靠负冷却连发。
	if cooldown <= -_interval():
		cooldown = 0.0
	if config.uses_energy:
		_tick_charge(delta)
	elif reloading:
		reload_remaining = maxf(0.0, reload_remaining - delta)
		if reload_remaining <= 0.00001:
			var needed: int = mini(config.magazine_size - ammo, reserve)
			ammo += needed
			reserve -= needed
			reloading = false

func try_fire() -> bool:
	if not config.can_fire or disabled or reloading or cooldown > 0.00001 or ammo <= 0:
		return false
	ammo -= 1
	cooldown = maxf(0.00002, cooldown + _interval())
	if config.uses_energy and ammo == 0 and reserve > 0:
		_begin_charge()
	return true

func start_reload() -> bool:
	if not config.can_fire or config.uses_energy or disabled or reloading or reserve <= 0 or ammo >= config.magazine_size:
		return false
	reloading = true
	reload_total = maxf(0.01, config.reload_duration)
	reload_remaining = reload_total
	return true

func cancel_reload() -> void:
	reloading = false
	reload_remaining = 0.0
	reload_total = 0.0

func get_energy_status() -> String:
	if not config.can_fire or not config.uses_energy:
		return "none"
	if ammo > 0:
		return "ready"
	return "charging" if reserve > 0 else "empty"

func _begin_charge() -> void:
	var duration: float = config.reload_duration
	charge_total = maxf(0.01, duration) if is_finite(duration) else 1.4
	charge_remaining = charge_total

func _tick_charge(delta: float) -> void:
	if get_energy_status() != "charging":
		charge_remaining = 0.0
		charge_total = 0.0
		return
	if charge_remaining <= 0.0:
		_begin_charge()
	charge_remaining = maxf(0.0, charge_remaining - delta)
	if charge_remaining <= 0.00001:
		ammo = mini(maxi(1, config.magazine_size), reserve)
		reserve -= ammo
		charge_remaining = 0.0
		charge_total = 0.0

func refill_energy() -> bool:
	if disabled or get_energy_status() == "none":
		return false
	var full_cell := maxi(1, config.magazine_size)
	var full_reserve := maxi(0, config.starting_reserve)
	if ammo >= full_cell and reserve >= full_reserve:
		return false
	ammo = maxi(ammo, full_cell)
	reserve = maxi(reserve, full_reserve)
	charge_remaining = 0.0
	charge_total = 0.0
	return true

func cancel() -> void:
	if disabled:
		return
	disabled = true
	cancel_reload()
	charge_remaining = 0.0
	charge_total = 0.0
	cancelled.emit()

func _interval() -> float:
	return 1.0 / maxf(0.01, config.fire_rate)
