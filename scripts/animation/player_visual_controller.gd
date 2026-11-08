extends Node2D
## Observes gameplay only. All motion, firing, damage and reload remain owned by Player.
const ANIMATION = preload("res://scripts/animation/player_animation.gd")
const HOLD_POSE = preload("res://scripts/animation/player_hold_pose.gd")
const FRAME_OUTLINE = preload("res://scripts/animation/player_frame_outline.gd")
const ARMOR_EQUIPMENT = preload("res://scripts/equipment/player_armor.gd")
const PIXEL_DETAIL = preload("res://resources/animation/player_pixel_detail.tres")
const MIN_DISPLAY_SCALE := 0.85
const MAX_DISPLAY_SCALE := 1.4
const DISPLAY_SCALE_STEP := 0.1
@export_file("*.json") var manifest_path: String = ANIMATION.MANIFEST
var hold_pose: Node2D
var animation: Node2D
var actor: CharacterBody2D
var armor_equipment: Node
var _health: Node
var _weapon: Node2D
var _outline: Node2D
var _frame_outline: Node2D
var _health_value := 0.0
var _root_color: Color
var _outline_color: Color
var _weapon_visible := true
var _weapon_behind := false
var _active := false
var _display_scale := 1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	actor = get_parent() as CharacterBody2D
	if actor == null:
		set_process(false)
		return
	animation = ANIMATION.new()
	if not animation.configure_from_manifest(manifest_path):
		animation.free()
		animation = null
		set_process(false)
		return
	animation.name = "PlayerAnimation"
	add_child(animation)
	animation.set_process(false)
	animation.sprite.material = PIXEL_DETAIL
	_root_color = actor.self_modulate
	actor.self_modulate.a = 0
	_active = true
	if actor.is_node_ready():
		_bind_actor()
	else:
		actor.ready.connect(_bind_actor, CONNECT_ONE_SHOT)

func _bind_actor() -> void:
	if not _active or is_instance_valid(_weapon):
		return
	_health = actor.health
	_weapon = actor.weapon
	_health_value = _health.current
	_weapon_visible = _weapon.visible
	_weapon_behind = _weapon.show_behind_parent
	_health.changed.connect(_on_health_changed)
	_health.died.connect(_on_death)
	_weapon.shot_fired.connect(_on_shot)
	hold_pose = HOLD_POSE.new()
	hold_pose.name = "PlayerHoldPose"
	add_child(hold_pose)
	hold_pose.configure(actor, animation, _weapon)
	if is_instance_valid(hold_pose.body):
		hold_pose.body.material = PIXEL_DETAIL
	armor_equipment = ARMOR_EQUIPMENT.new()
	armor_equipment.name = "ArmorEquipment"
	add_child(armor_equipment)
	armor_equipment.configure(actor, animation, hold_pose)
	if _health.dead:
		_on_death()

func _process(delta: float) -> void:
	if not _active or not is_instance_valid(_weapon):
		return
	_attach_outline()
	var alive: bool = actor.is_alive()
	var motion: Vector2 = actor.get_real_velocity() if actor.is_physics_processing() and alive else Vector2.ZERO
	animation.set_motion(motion)
	animation.advance(delta)
	_weapon.show_behind_parent = sin(_weapon.rotation) < -0.01
	if not alive:
		_on_death()
		return
	if _weapon.state.disabled:
		animation.settle_motion()
		hold_pose.update_pose()
		return
	if actor.dash_remaining > 0:
		animation.play_action("dash", animation.get_facing())
	else:
		if animation.get_state() == "dash":
			animation.settle_motion()
	if actor.dash_remaining <= 0 and _weapon.state.reloading:
		if animation.play_action("reload", animation.get_facing()):
			var total: float = maxf(0.00001, _weapon.state.reload_total)
			animation.seek_normalized(1.0 - _weapon.state.reload_remaining / total)
	elif animation.get_state() == "reload":
		animation.settle_motion()

	hold_pose.update_pose()

func _on_shot() -> void:
	# Player ticks weapon state before firing, while visuals run later in the frame.
	# Expired authoritative actions must not mask this successful shot.
	var state: String = animation.get_state()
	if (state == "reload" and not _weapon.state.reloading) or (state == "dash" and actor.dash_remaining <= 0):
		animation.settle_motion()
	animation.play_action("shoot", animation.get_facing(), true)

func _on_health_changed(current: float, _maximum: float) -> void:
	if current < _health_value and current > 0:
		animation.play_action("hit", animation.get_facing(), true)
	_health_value = current

func _on_death() -> void:
	animation.play_action("death", animation.get_facing())
	_weapon.visible = false
	if is_instance_valid(hold_pose):
		hold_pose.update_pose()

func _attach_outline() -> void:
	if is_instance_valid(_outline):
		return
	_outline = actor.get_node_or_null("OcclusionOutline")
	if _outline == null:
		return
	_outline_color = _outline.self_modulate
	_outline.self_modulate.a = 0
	_frame_outline = FRAME_OUTLINE.new()
	_frame_outline.name = "PlayerFrameOutline"
	_frame_outline.animation = animation
	_frame_outline.pose_provider = hold_pose
	_frame_outline.scale = Vector2.ONE * _display_scale
	_outline.add_child(_frame_outline)

func get_display_scale() -> float:
	return _display_scale

func set_display_scale(value: float) -> bool:
	if not is_finite(value) or value < MIN_DISPLAY_SCALE or value > MAX_DISPLAY_SCALE:
		return false
	if not _active or not is_inside_tree() or get_tree().paused or not is_instance_valid(_weapon) or not actor.is_alive() or _weapon.state.disabled:
		return false
	_display_scale = value
	_weapon.set_visual_body_scale(value)
	animation.sprite.scale = Vector2.ONE * value
	hold_pose.set_display_scale(value)
	if is_instance_valid(_frame_outline):
		_frame_outline.scale = Vector2.ONE * value
	return true

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var code: Key = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	var target := _display_scale
	match code:
		KEY_EQUAL, KEY_KP_ADD: target += DISPLAY_SCALE_STEP
		KEY_MINUS, KEY_KP_SUBTRACT: target -= DISPLAY_SCALE_STEP
		KEY_0: target = 1.0
		_: return
	if set_display_scale(clampf(target, MIN_DISPLAY_SCALE, MAX_DISPLAY_SCALE)):
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if not _active:
		return
	if is_instance_valid(armor_equipment):
		armor_equipment.free()
	if is_instance_valid(hold_pose):
		hold_pose.free()
	if is_instance_valid(actor):
		actor.self_modulate = _root_color
	if is_instance_valid(_outline):
		_outline.self_modulate = _outline_color
	if is_instance_valid(_frame_outline):
		_frame_outline.queue_free()
	if is_instance_valid(_weapon):
		_weapon.set_visual_body_scale(1.0)
		_weapon.visible = _weapon_visible
		_weapon.show_behind_parent = _weapon_behind
		if _weapon.shot_fired.is_connected(_on_shot):
			_weapon.shot_fired.disconnect(_on_shot)
	if is_instance_valid(_health):
		if _health.changed.is_connected(_on_health_changed):
			_health.changed.disconnect(_on_health_changed)
		if _health.died.is_connected(_on_death):
			_health.died.disconnect(_on_death)
