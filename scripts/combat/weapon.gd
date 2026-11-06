extends Node2D
signal shot_fired
signal attack_started(context: RefCounted)
signal equipped_changed(id: String, profile: String)

@export var config: Resource = preload("res://scripts/combat/weapon_config.gd").new()
var state: RefCounted
var wielder: CharacterBody2D
var flash: float = 0.0
var sound: AudioStreamPlayer2D
var recoil: float = 0.0
var _fallback_sound: AudioStreamWAV
var _sound_remaining: float = 0.0
var protocols: Node
var _inventory: Dictionary = {}
var _configs: Dictionary = {}
var _weapon_id: String = "ar08"
var _grip_profile: String = "rifle"
var _switch_remaining: float = 0.0
var _terminal: bool = false

func _ready() -> void:
	state = preload("res://scripts/combat/weapon_state.gd").new(config)
	state.cancelled.connect(_on_cancel)
	wielder = get_parent() as CharacterBody2D
	_weapon_id = config.weapon_id
	_grip_profile = config.grip_profile
	_inventory[_weapon_id] = state
	_configs[_weapon_id] = config
	# Enemy weapons keep their existing single configuration.
	if is_instance_valid(wielder) and wielder.is_in_group("player"):
		var pistol: Resource = preload("res://resources/weapons/k9_pulse_pistol.tres")
		_configs["k9"] = pistol
		_inventory["k9"] = preload("res://scripts/combat/weapon_state.gd").new(pistol)
		var grenade: Resource = preload("res://resources/weapons/held_grenade.tres")
		_configs["grenade"] = grenade
		_inventory["grenade"] = preload("res://scripts/combat/weapon_state.gd").new(grenade)
	protocols = preload("res://scripts/protocols/protocol_runtime.gd").new()
	protocols.name = "Protocols"
	add_child(protocols)
	sound = AudioStreamPlayer2D.new()
	_fallback_sound = _shot_sound()
	sound.stream = config.fire_sound if config.fire_sound != null else _fallback_sound
	sound.volume_db = config.fire_volume_db
	add_child(sound)
	if "--protocol-lab" in OS.get_cmdline_user_args():
		call_deferred("_open_protocol_lab")

func _open_protocol_lab() -> void:
	# Release模板禁止引擎级场景路径覆盖，使用应用自定义参数进入独立试验场。
	var scene: Node = get_tree().current_scene
	if is_instance_valid(scene) and scene.scene_file_path == "res://scenes/main.tscn":
		var result: Error = get_tree().change_scene_to_file("res://scenes/protocol_lab.tscn")
		if result != OK:
			push_error("协议试验入口加载失败：%s" % error_string(result))

func tick(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0 or get_tree().paused:
		return
	for stored: RefCounted in _inventory.values():
		stored.tick(delta)
	_switch_remaining = maxf(0.0, _switch_remaining - delta)
	flash = maxf(0.0, flash - delta)
	recoil = maxf(0.0, recoil - delta * maxf(1.0, config.recoil_recovery))
	_sound_remaining = maxf(0.0, _sound_remaining - delta)
	if _sound_remaining <= 0.0 and sound.playing:
		sound.stop()
	queue_redraw()

func aim_at(target: Vector2) -> void:
	# The raised sprite is cosmetic: aiming still uses the original ground plane.
	var aim_origin: Vector2 = wielder.global_position if is_instance_valid(wielder) else global_position
	var heading: Vector2 = target - aim_origin
	if heading.length_squared() > 1.0:
		rotation = heading.angle()
		# The shoulder lift is stored in draw commands in weapon-local coordinates.
		queue_redraw()

func try_shoot() -> bool:
	if _terminal or get_tree().paused or _switch_remaining > 0.00001 or not is_instance_valid(wielder) or not wielder.is_alive() or not state.try_fire():
		return false
	var bullet: Node2D = preload("res://scripts/combat/projectile.gd").new()
	# 从身体中心扫掠，避免枪口越过薄墙后在墙另一侧生成弹丸。
	var attack: RefCounted = protocols.create_attack()
	bullet.configure(wielder.global_position, Vector2.RIGHT.rotated(global_rotation), config.damage, config.projectile_speed, 5, [wielder.get_rid()] as Array[RID], config, attack)
	get_tree().current_scene.add_child(bullet)
	attack_started.emit(attack)
	flash = 0.055
	recoil = clampf(config.recoil_pixels, 0.0, 4.0)
	sound.stream = config.fire_sound if config.fire_sound != null else _fallback_sound
	sound.volume_db = clampf(config.fire_volume_db, -60.0, 0.0)
	sound.pitch_scale = randf_range(0.92, 1.06)
	sound.play()
	# 作为单次射击音效使用，不让循环或未知长度的资源永久播放。
	var length: float = sound.stream.get_length()
	_sound_remaining = clampf(length / sound.pitch_scale + 0.03, 0.05, 2.0) if length > 0.0 and is_finite(length) else 2.0
	shot_fired.emit()
	return true

func _on_cancel() -> void:
	if _terminal:
		return
	_terminal = true
	# Only the active state owns this callback; cancelling holstered states cannot recurse.
	for stored: RefCounted in _inventory.values():
		stored.cancel()
	protocols.reset()
	sound.stop()
	_sound_remaining = 0.0
	flash = 0.0
	recoil = 0.0
	queue_redraw()

func equip_weapon(id: String, profile: String = "") -> bool:
	if _terminal or not is_inside_tree() or get_tree().paused or not is_instance_valid(wielder) or not wielder.is_in_group("player") or not wielder.is_alive() or state.disabled:
		return false
	if not _configs.has(id):
		return false
	var next_config: Resource = _configs[id]
	var next_profile: String = next_config.grip_profile if profile.is_empty() else profile
	# A grip describes equipment classification, not an alternate firing stance.
	if next_profile != next_config.grip_profile:
		return false
	if id != _weapon_id:
		state.cancel_reload()
		state.cancelled.disconnect(_on_cancel)
		state = _inventory[id]
		state.cancelled.connect(_on_cancel)
		config = next_config
		_weapon_id = id
		_switch_remaining = 0.12
		flash = 0.0
		recoil = 0.0
	_grip_profile = next_profile
	equipped_changed.emit(_weapon_id, _grip_profile)
	queue_redraw()
	return true

func get_weapon_id() -> String:
	return _weapon_id

func get_grip_profile() -> String:
	return _grip_profile

func get_visual_scale() -> float:
	return 0.65 if config.equipment_kind == "firearm" and is_instance_valid(wielder) and wielder.is_in_group("player") else 1.0

func get_visual_offset() -> Vector2:
	if not is_instance_valid(wielder) or not wielder.is_in_group("player"):
		return Vector2.ZERO
	# Cosmetic actor-space anchors survive aim rotation and transformed parents.
	var actor_offset := Vector2(0, -9)
	if _weapon_id == "k9":
		actor_offset += Vector2.RIGHT.rotated(rotation) * 8.0
	elif config.equipment_kind == "held_prop":
		actor_offset = Vector2.RIGHT.rotated(rotation) * 3.0 + Vector2(0, -2)
	var anchor: Vector2 = wielder.to_local(global_position)
	return to_local(wielder.to_global(anchor + actor_offset))

func get_grip_points() -> Dictionary:
	var offset: Vector2 = get_visual_offset() - Vector2(recoil, 0)
	var visual_scale: float = get_visual_scale()
	return {"primary": config.primary_grip * visual_scale + offset, "support": config.support_grip * visual_scale + offset}

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var selected: bool = false
	var code: Key = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	match code:
		KEY_1: selected = equip_weapon("ar08", "rifle")
		KEY_2: selected = equip_weapon("k9", "pistol")
		KEY_3: selected = equip_weapon("grenade", "one_handed")
	if selected:
		get_viewport().set_input_as_handled()

func _draw() -> void:
	# 仅移动武器绘制，不移动节点、准星、玩家或Camera2D。
	draw_set_transform(get_visual_offset() - Vector2(recoil, 0), 0.0, Vector2.ONE * get_visual_scale())
	if config.weapon_texture != null:
		draw_texture(config.weapon_texture, -config.texture_pivot)
	elif _weapon_id == "ar08":
		_draw_rifle()
	if flash > 0.0:
		var muzzle: Vector2 = config.muzzle_offset
		draw_colored_polygon(PackedVector2Array([muzzle, muzzle + Vector2(6, -5), muzzle + Vector2(4, -1), muzzle + Vector2(12, 0), muzzle + Vector2(4, 2), muzzle + Vector2(6, 5)]), Color("ffe0a0"))

func _draw_rifle() -> void:
	draw_rect(Rect2(-4, -3, 7, 6), Color("344b58"))
	draw_rect(Rect2(4, -4, 22, 8), Color("101a24"))
	draw_rect(Rect2(2, -2, 6, 5), Color("405764"))
	draw_rect(Rect2(8, -3, 14, 5), Color("738992"))
	draw_rect(Rect2(8, 2, 10, 2), Color("344b58"))
	draw_rect(Rect2(14, -3, 8, 2), Color("c6d0ce"))
	draw_rect(Rect2(24, -2, 6, 3), Color("344b58"))
	draw_rect(Rect2(10, -5, 3, 2), Color("83f4df"))

func _shot_sound() -> AudioStreamWAV:
	var data := PackedByteArray()
	var samples: int = 2205
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i: int in range(samples):
		var t: float = float(i) / 22050.0
		var envelope: float = pow(1.0 - float(i) / samples, 3.0)
		var wave: float = (sin(t * 900.0 * TAU) * 0.35 + rng.randf_range(-0.6, 0.6)) * envelope
		data.encode_s16(i * 2, int(wave * 16000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	stream.data = data
	return stream
