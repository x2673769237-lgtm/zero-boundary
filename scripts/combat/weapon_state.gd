extends RefCounted
signal cancelled

var config: Resource
var ammo: int
var reserve: int
var cooldown: float = 0.0
var reloading: bool = false
var reload_remaining: float = 0.0
var reload_total: float = 0.0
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
	if reloading:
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
	return true

func start_reload() -> bool:
	if not config.can_fire or disabled or reloading or reserve <= 0 or ammo >= config.magazine_size:
		return false
	reloading = true
	reload_total = maxf(0.01, config.reload_duration)
	reload_remaining = reload_total
	return true

func cancel_reload() -> void:
	reloading = false
	reload_remaining = 0.0
	reload_total = 0.0

func cancel() -> void:
	if disabled:
		return
	disabled = true
	cancel_reload()
	cancelled.emit()

func _interval() -> float:
	return 1.0 / maxf(0.01, config.fire_rate)
