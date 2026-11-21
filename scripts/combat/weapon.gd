extends Node2D
signal shot_fired
signal attack_started(context: RefCounted)
signal equipped_changed(id: String, profile: String)

const ENERGY_CHARGING_COLOR := Color("ffad65")
const ENERGY_EMPTY_COLOR := Color("ff6a65")
const DETAIL_TEXTURE_FACTOR := 3

var _config_explicit: bool = false
@export var config: Resource = preload("res://scripts/combat/weapon_config.gd").new():
	set(value):
		config = value
		_config_explicit = true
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
var _aim_target: Vector2
var _has_aim_target: bool = false
var _aimed_rotation := 0.0
var _aimed_mirror_y := 1.0
var _held_item_anchor := Vector2.ZERO
var _has_held_item_anchor := false
var _visual_body_scale := 1.0
var _energy_glow_cache: Dictionary = {}

func _ready() -> void:
	wielder = get_parent() as CharacterBody2D
	# Only the unconfigured player default receives the player-specific artwork.
	# Explicit resources (including tiny test fixtures) retain their own statistics.
	# Clone cached blueprints shallowly: numeric overrides belong to this weapon,
	# while immutable imported textures/audio remain shared between rounds.
	if _is_player_weapon() and not _config_explicit and ResourceLoader.exists("res://resources/weapons/ar08_rift_rifle.tres"):
		config = load("res://resources/weapons/ar08_rift_rifle.tres").duplicate()
	state = preload("res://scripts/combat/weapon_state.gd").new(config)
	state.cancelled.connect(_on_cancel)
	_weapon_id = config.weapon_id
	_grip_profile = config.grip_profile
	_inventory[_weapon_id] = state
	_configs[_weapon_id] = config
	# Enemy weapons keep their existing single configuration.
	if is_instance_valid(wielder) and wielder.is_in_group("player"):
		var pistol: Resource = preload("res://resources/weapons/k9_pulse_pistol.tres").duplicate()
		_configs["k9"] = pistol
		_inventory["k9"] = preload("res://scripts/combat/weapon_state.gd").new(pistol)
		var grenade: Resource = preload("res://resources/weapons/held_grenade.tres").duplicate()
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
	if _is_player_weapon():
		_aim_target = target
		_has_aim_target = true
		# Solve in actor space: transformed parents must not turn a world-space
		# heading into an unrelated local rotation. The barrel begins at the shoulder.
		var barrel_base := (position + Vector2(0, -9)) * _visual_body_scale
		var heading: Vector2 = wielder.to_local(target) - barrel_base
		if heading.length_squared() > 1.0:
			_aimed_mirror_y = -1.0 if heading.x < 0.0 else 1.0
			# Nonzero model-space muzzle height needs a small analytic correction;
			# recoil/forward pistol placement only translate along the barrel axis.
			var muzzle_height: float = config.muzzle_offset.y * get_visual_scale() * scale.y * _visual_body_scale * _aimed_mirror_y
			rotation = heading.angle() - asin(clampf(muzzle_height / heading.length(), -1.0, 1.0))
			_aimed_rotation = rotation
			queue_redraw()
		return
	var aim_origin: Vector2 = wielder.global_position if is_instance_valid(wielder) else global_position
	var heading: Vector2 = target - aim_origin
	if heading.length_squared() > 1.0:
		global_rotation = heading.angle()
		queue_redraw()

func try_shoot() -> bool:
	if _terminal or get_tree().paused or _switch_remaining > 0.00001 or not is_instance_valid(wielder) or not wielder.is_alive() or not state.try_fire():
		return false
	# Player's unchanged loop calls aim before move_and_slide, then shoots after.
	# Refresh the cached cursor against the actor's final position for this shot.
	if _is_player_weapon() and _has_aim_target:
		aim_at(_aim_target)
	var bullet: Node2D = preload("res://scripts/combat/projectile.gd").new()
	# Recoil belongs to this shot's drawn transform, not the previous frame.
	flash = 0.055
	recoil = clampf(config.recoil_pixels, 0.0, 4.0)
	var attack: RefCounted = protocols.create_attack()
	var origin: Vector2 = get_muzzle_global_position() if _is_player_weapon() else wielder.global_position
	# Player projectiles already occupy the raised, drawn gun plane. They must not
	# inherit current_scene transforms or add another cosmetic HAND_OFFSET.
	if _is_player_weapon():
		bullet.top_level = true
		bullet.configure_muzzle_launch(wielder.global_position)
	bullet.configure(origin, global_transform.x.normalized(), config.damage, config.projectile_speed, 5, [wielder.get_rid()] as Array[RID], config, attack)
	# Observers may subscribe before an immediate prefix impact settles damage.
	attack_started.emit(attack)
	get_tree().current_scene.add_child(bullet)
	if bullet.consumed:
		flash = 0.0
	# A prefix kill can synchronously end the round and cancel every state.
	if not _terminal:
		sound.stream = config.fire_sound if config.fire_sound != null else _fallback_sound
		sound.volume_db = clampf(config.fire_volume_db, -60.0, 0.0)
		sound.pitch_scale = randf_range(0.92, 1.06)
		sound.play()
		# 作为单次射击音效使用，不让循环或未知长度的资源永久播放。
		var length: float = sound.stream.get_length()
		_sound_remaining = clampf(length / sound.pitch_scale + 0.03, 0.05, 2.0) if length > 0.0 and is_finite(length) else 2.0
	shot_fired.emit()
	queue_redraw()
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

func refill_energy() -> bool:
	if not is_inside_tree() or _terminal or get_tree().paused or not _is_player_weapon():
		return false
	if not wielder.is_alive() or state == null or state.disabled:
		return false
	var replenished := false
	for stored: RefCounted in _inventory.values():
		if stored.refill_energy():
			replenished = true
	if replenished:
		queue_redraw()
	return replenished

func get_grip_profile() -> String:
	return _grip_profile

func get_visual_scale() -> float:
	return config.visual_scale if config.equipment_kind == "firearm" and _is_player_weapon() else 1.0

func set_visual_body_scale(value: float) -> void:
	if not is_finite(value):
		return
	var next_scale := clampf(value, 0.85, 1.4)
	if next_scale == _visual_body_scale:
		return
	_visual_body_scale = next_scale
	if _has_aim_target and _is_player_weapon():
		aim_at(_aim_target)
	queue_redraw()

func get_visual_body_scale() -> float:
	return _visual_body_scale

func _is_player_weapon() -> bool:
	return is_instance_valid(wielder) and wielder.is_in_group("player")

func get_visual_offset() -> Vector2:
	if not is_instance_valid(wielder) or not wielder.is_in_group("player"):
		return Vector2.ZERO
	if config.equipment_kind == "held_prop" and _has_held_item_anchor:
		return to_local(wielder.to_global(_held_item_anchor - config.primary_grip))
	# Cosmetic actor-space anchors survive aim rotation and transformed parents.
	var actor_offset := Vector2(0, -9)
	if _weapon_id == "k9":
		actor_offset += Vector2.RIGHT.rotated(rotation) * 8.0
	var anchor: Vector2 = wielder.to_local(global_position)
	return to_local(wielder.to_global(anchor + actor_offset))

## Authored full-body frames supply this actor-local point; no gameplay node moves.
func set_held_item_anchor(point: Vector2) -> void:
	if not point.is_finite():
		return
	_held_item_anchor = point
	_has_held_item_anchor = true
	queue_redraw()

func clear_held_item_anchor() -> void:
	_has_held_item_anchor = false
	queue_redraw()

func get_grip_points() -> Dictionary:
	var drawn: Transform2D = get_draw_transform()
	return {"primary": drawn * config.primary_grip, "support": drawn * config.support_grip}

func get_artwork_mirror_y() -> float:
	if not _is_player_weapon() or config.equipment_kind != "firearm":
		return 1.0
	# Near a vertical cursor, the muzzle-height correction can put the barrel
	# across the facing boundary. Keep the cursor's chosen side for that solve.
	if _has_aim_target and absf(angle_difference(rotation, _aimed_rotation)) < 0.00001:
		return _aimed_mirror_y
	return -1.0 if cos(rotation) < -0.00001 else 1.0

func get_draw_transform() -> Transform2D:
	var drawn: Transform2D
	if config.equipment_kind == "held_prop" and _is_player_weapon() and _has_held_item_anchor:
		# Cancel the gameplay aim/scale only for item artwork. In actor space its
		# original upright pixels follow the existing glove's authored socket.
		var item_in_actor := Transform2D(0.0, _held_item_anchor - config.primary_grip)
		drawn = global_transform.affine_inverse() * wielder.global_transform * item_in_actor
	else:
		var artwork_scale := Vector2(1.0, get_artwork_mirror_y()) * get_visual_scale()
		drawn = Transform2D(0.0, artwork_scale, 0.0, get_visual_offset() - Vector2(recoil, 0))
	if _visual_body_scale == 1.0 or not _is_player_weapon():
		return drawn
	# Uniform scale around the actor's feet, expressed in weapon-local space.
	var feet := to_local(wielder.global_position)
	var size_from_feet := Transform2D(0.0, Vector2.ONE * _visual_body_scale, 0.0, feet * (1.0 - _visual_body_scale))
	return size_from_feet * drawn

func get_muzzle_global_position() -> Vector2:
	return to_global(get_draw_transform() * config.muzzle_offset)

## The original-resolution artwork and its energy state.
func get_draw_texture() -> Texture2D:
	return _get_energy_texture(config.weapon_texture, 1)

## The authored display pixels. The original model dimensions still set the draw size.
func get_display_texture() -> Texture2D:
	var original: Texture2D = config.weapon_texture
	var detail: Texture2D = config.detail_texture
	if original != null and detail != null and detail.get_size() == original.get_size() * DETAIL_TEXTURE_FACTOR:
		return _get_energy_texture(detail, DETAIL_TEXTURE_FACTOR)
	return get_draw_texture()

func _get_energy_texture(source: Texture2D, pixel_factor: int) -> Texture2D:
	if source == null or state == null or not _is_player_weapon() or not config.uses_energy:
		return source
	var logical_region: Rect2i = config.energy_glow_region
	var region := Rect2i(logical_region.position * pixel_factor, logical_region.size * pixel_factor)
	if not region.has_area():
		return source
	var status: String = state.get_energy_status()
	var tint: Color
	match status:
		"ready": tint = config.energy_ready_color
		"charging": tint = ENERGY_CHARGING_COLOR
		"empty": tint = ENERGY_EMPTY_COLOR
		_: return source
	if tint.a == 0.0:
		return source
	var cache_key := "%s:%d:%s" % [_weapon_id, pixel_factor, status]
	var cached: Dictionary = _energy_glow_cache.get(cache_key, {})
	if cached.get("source") == source and cached.get("region") == region and cached.get("tint") == tint:
		return cached.texture
	var texture := _recolor_energy_region(source, region, tint)
	_energy_glow_cache[cache_key] = {"source": source, "region": region, "tint": tint, "texture": texture}
	return texture

func _recolor_energy_region(source: Texture2D, region: Rect2i, tint: Color) -> Texture2D:
	var original := source.get_image()
	if original == null or not Rect2i(Vector2i.ZERO, original.get_size()).encloses(region):
		return source
	var image := original.duplicate() as Image
	if image.is_compressed() and image.decompress() != OK:
		return source
	var peak := 0.0
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.0:
				peak = maxf(peak, pixel.get_luminance())
	if peak <= 0.0:
		return source
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.0:
				var light := pixel.get_luminance() / peak
				image.set_pixel(x, y, Color(tint.r * light, tint.g * light, tint.b * light, pixel.a))
	return ImageTexture.create_from_image(image)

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
	# Missing original hand metadata leaves the original body visible; do not
	# invent a floating item at the firearm's fallback anchor.
	if config.equipment_kind == "held_prop" and _is_player_weapon() and not _has_held_item_anchor:
		return
	# 仅移动武器绘制，不移动节点、准星、玩家或Camera2D。
	draw_set_transform_matrix(get_draw_transform())
	var texture := get_display_texture()
	if texture != null:
		draw_texture_rect(texture, Rect2(-config.texture_pivot, config.weapon_texture.get_size()), false)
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
