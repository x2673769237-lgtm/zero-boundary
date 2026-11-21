extends Node2D
## Independent visual sandbox. No gameplay scene or combat dependency.
const Animator = preload("res://scripts/animation/player_animation.gd")
const FACES := ["south", "north", "west", "east"]
const ACTIONS := ["idle", "walk", "shoot", "reload", "dash", "hit", "death"]
const INK := Color("c5d4da")
const MUTED := Color("70858f")
const TEAL := Color("49dfc4")
@export_file("*.json") var manifest_path: String = Animator.MANIFEST
var _load_error := ""
var actor: Node2D
var _samples: Array[Node2D] = []
var _ghosts: Array[Dictionary] = []
var _aim := Vector2.RIGHT
var _flash := 0.0
var _hit_flash := 0.0
var _clock := 0.0
var _dash_remaining := 0.0
var _font: Font = ThemeDB.fallback_font
var _demo_motion := Vector2.ZERO
var _demo_locked := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in FACES.size():
		for factor in [1, 4]:
			var sample = Animator.new()
			if not sample.configure_from_manifest(manifest_path):
				sample.free()
				_fail_resources()
				return
			sample.process_mode = Node.PROCESS_MODE_PAUSABLE
			sample.position = Vector2(55 + (i % 2) * 166 if factor == 1 else 132 + (i % 2) * 166, 254 + (i / 2 as int) * 175)
			sample.scale = Vector2.ONE * factor
			add_child(sample)
			sample.play_action("walk", FACES[i])
			_samples.append(sample)
	actor = Animator.new()
	if not actor.configure_from_manifest(manifest_path):
		actor.free()
		actor = null
		_fail_resources()
		return
	actor.name = "InteractiveActor"
	actor.process_mode = Node.PROCESS_MODE_PAUSABLE
	actor.position = Vector2(646, 300)
	actor.scale = Vector2.ONE * 3
	add_child(actor)
	queue_redraw()

func _process(delta: float) -> void:
	if not _load_error.is_empty():
		return
	if not get_tree().paused:
		_clock += delta
		_flash = maxf(0, _flash - delta)
		_hit_flash = maxf(0, _hit_flash - delta)
		_dash_remaining = maxf(0, _dash_remaining - delta)
		for ghost in _ghosts:
			ghost.life -= delta
		_ghosts = _ghosts.filter(func(g: Dictionary) -> bool: return g.life > 0)
		if not _demo_locked and actor.get_state() != "death":
			var motion := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).normalized()
			actor.set_motion(motion)
			if not motion.is_zero_approx():
				actor.position += motion * delta * (430 if _dash_remaining > 0 else 115)
				actor.position.x = clampf(actor.position.x, 420, 888)
				actor.position.y = clampf(actor.position.y, 212, 429)
			var pointer := get_global_mouse_position() - actor.position + Vector2(0, 42)
			if not pointer.is_zero_approx():
				_aim = pointer.normalized()
		if _dash_remaining > 0:
			_ghosts.append({"position": actor.position, "texture": actor.sprite.sprite_frames.get_frame_texture(actor.sprite.animation, actor.sprite.frame), "life": 0.16})
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not _load_error.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_W, KEY_A, KEY_S, KEY_D] and actor.get_state() != "death":
			_demo_locked = false
			actor.set_process(true)
		match event.physical_keycode:
			KEY_P:
				get_tree().paused = not get_tree().paused
			KEY_ENTER:
				_reset()
			KEY_R:
				set_demo_action("reload", false)
			KEY_SPACE:
				set_demo_action("dash", false)
			KEY_H:
				set_demo_action("hit", false)
			KEY_K:
				set_demo_action("death", false)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point := get_global_mouse_position()
		for i in ACTIONS.size():
			if Rect2(385 + i * 76, 112, 69, 27).has_point(point):
				set_demo_action(ACTIONS[i])
				return
		for i in FACES.size():
			if Rect2(385 + i * 109, 151, 101, 25).has_point(point):
				set_demo_facing(FACES[i])
				return
		if Rect2(833, 151, 80, 25).has_point(point):
			_reset()
			return
		if Rect2(382, 190, 538, 261).has_point(point):
			set_demo_action("shoot", false)

func set_demo_action(state: String, hold_demo: bool = true) -> void:
	if not _load_error.is_empty() or not is_instance_valid(actor) or get_tree().paused or actor.get_state() == "death":
		return
	if not ACTIONS.has(state):
		return
	_demo_locked = hold_demo
	if state in ["idle", "walk"]:
		if state == "idle":
			actor.set_motion(Vector2.ZERO)
		else:
			actor.set_motion(_facing_vector(actor.get_facing()))
		return
	if actor.play_action(state, actor.get_facing(), true):
		if state == "shoot":
			_flash = 0.09
		elif state == "hit":
			_hit_flash = 0.12
		elif state == "dash":
			_dash_remaining = 0.14

func set_demo_facing(face: String) -> void:
	if not _load_error.is_empty() or not is_instance_valid(actor) or not FACES.has(face) or get_tree().paused or actor.get_state() == "death":
		return
	_demo_locked = true
	if actor.get_state() in ["walk", "idle"]:
		var moving: bool = actor.get_state() == "walk"
		actor.set_motion(_facing_vector(face))
		if not moving:
			actor.set_motion(Vector2.ZERO)
	else:
		actor.play_action(actor.get_state(), face)

func _facing_vector(face: String) -> Vector2:
	return {"south": Vector2.DOWN, "north": Vector2.UP, "west": Vector2.LEFT, "east": Vector2.RIGHT}[face]

func _reset() -> void:
	if not _load_error.is_empty() or not is_instance_valid(actor):
		return
	get_tree().paused = false
	actor.reset_animation()
	actor.set_process(true)
	actor.position = Vector2(646, 300)
	_demo_locked = false
	_dash_remaining = 0
	_flash = 0
	_hit_flash = 0
	_ghosts.clear()

func _exit_tree() -> void:
	if get_tree():
		get_tree().paused = false

func _text(at: Vector2, text: String, size: int = 13, color: Color = INK) -> void:
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 960, 540), Color("10191f"))
	draw_rect(Rect2(24, 24, 4, 35), TEAL)
	_text(Vector2(40, 42), "ZERO BOUNDARY / MOTION LAB", 24)
	_text(Vector2(40, 63), "PROTAGONIST 01    /    DIRECTIONAL SPRITE STUDY", 11, MUTED)
	draw_line(Vector2(24, 82), Vector2(936, 82), Color("31444d"))
	if not _load_error.is_empty():
		_text(Vector2(40, 133), "ANIMATION ASSETS UNAVAILABLE", 22, Color("f19383"))
		_text(Vector2(40, 170), _load_error, 13)
		_text(Vector2(40, 200), "Restore the complete animation folder, then reopen this preview.", 13, MUTED)
		return
	_text(Vector2(30, 108), "01 / LOCOMOTION", 14, TEAL)
	for i in 4:
		var x := 28 + (i % 2) * 166
		var y := 137 + (i / 2 as int) * 175
		draw_rect(Rect2(x, y, 157, 167), Color("17252c"))
		_text(Vector2(x + 9, y + 20), FACES[i].to_upper(), 11, TEAL)
		_text(Vector2(x + 17, y + 149), "1x", 11, MUTED)
		_text(Vector2(x + 90, y + 149), "4x", 11, MUTED)
		draw_line(Vector2(x + 8, y + 118), Vector2(x + 150, y + 118), Color("263b43"))
	_text(Vector2(383, 108), "02 / INTERACTIVE SANDBOX", 14, TEAL)
	for i in ACTIONS.size():
		var selected: bool = is_instance_valid(actor) and actor.get_state() == ACTIONS[i]
		draw_rect(Rect2(385 + i * 76, 112, 69, 27), Color("235047") if selected else Color("24343d"))
		_text(Vector2(394 + i * 76, 130), ACTIONS[i].to_upper(), 11, TEAL if selected else INK)
	for i in FACES.size():
		draw_rect(Rect2(385 + i * 109, 151, 101, 25), Color("24343d"))
		_text(Vector2(399 + i * 109, 168), FACES[i].to_upper(), 11)
	draw_rect(Rect2(833, 151, 80, 25), Color("24343d"))
	_text(Vector2(846, 168), "RESET", 11, TEAL)
	draw_rect(Rect2(382, 190, 538, 261), Color("19292d"))
	for x in range(384, 920, 32):
		draw_line(Vector2(x, 191), Vector2(x, 450), Color("223438"))
	for y in range(194, 450, 32):
		draw_line(Vector2(383, y), Vector2(919, y), Color("223438"))
	for corner in [Vector2(394, 203), Vector2(899, 203), Vector2(394, 437), Vector2(899, 437)]:
		draw_line(corner - Vector2(5, 0), corner + Vector2(5, 0), MUTED)
		draw_line(corner - Vector2(0, 5), corner + Vector2(0, 5), MUTED)
	for ghost in _ghosts:
		draw_texture_rect(ghost.texture, Rect2(ghost.position - Vector2(72, 108), Vector2(144, 144)), false, Color(0.3, 1, 0.82, ghost.life * 1.6))
	if is_instance_valid(actor):
		draw_set_transform(actor.position, 0, Vector2(35, 9))
		draw_circle(Vector2.ZERO, 1, Color(0, 0, 0, 0.38))
		draw_set_transform(Vector2.ZERO)
		# This small independent weapon is drawn above the body using a child canvas.
		var weapon := get_node_or_null("WeaponVisual")
		if weapon == null:
			weapon = Node2D.new()
			weapon.name = "WeaponVisual"
			weapon.z_index = 5
			weapon.draw.connect(_draw_weapon.bind(weapon))
			add_child(weapon)
		weapon.queue_redraw()
		_text(Vector2(396, 473), "%s   /   %s   /   FRAME %02d" % [actor.get_state().to_upper(), actor.get_facing().to_upper(), actor.sprite.frame + 1], 13, TEAL)
		_text(Vector2(396, 493), "WASD move  /  mouse aim + fire  /  R reload  /  Space dash", 12)
		_text(Vector2(396, 513), "H hit   K down   Enter reset   P pause  |  Visual demo only", 12, MUTED)
	if get_tree().paused:
		draw_rect(Rect2(536, 222, 230, 43), Color(0.03, 0.07, 0.09, 0.95))
		_text(Vector2(559, 250), "PAUSED  /  P TO RESUME", 16, TEAL)

func _draw_weapon(canvas: Node2D) -> void:
	if actor.get_state() == "death":
		return
	var origin := actor.position + Vector2(0, -39)
	canvas.draw_set_transform(origin, _aim.angle())
	canvas.draw_rect(Rect2(13, -4, 29, 8), Color("a1afb2"))
	canvas.draw_rect(Rect2(19, -3, 18, 5), Color("30454b"))
	canvas.draw_rect(Rect2(39, -2, 9, 4), TEAL)
	canvas.draw_rect(Rect2(18, 4, 5, 9), Color("72868a"))
	if _flash > 0:
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(47, 0), Vector2(63, -8), Vector2(57, 0), Vector2(63, 7)]), Color("f5e7a3"))
	canvas.draw_set_transform(Vector2.ZERO)
	if _hit_flash > 0:
		canvas.draw_arc(actor.position + Vector2(0, -42), 49, 0, TAU, 24, Color("f19383"), 2)
	var target := origin + _aim * 88
	canvas.draw_line(target - Vector2(4, 0), target + Vector2(4, 0), TEAL)
	canvas.draw_line(target - Vector2(0, 4), target + Vector2(0, 4), TEAL)

## Capture API: use -1 for a live animation, otherwise freeze the requested atlas frame.
func set_demo_state(action: String, direction: String, frame_index: int = -1) -> void:
	if not _load_error.is_empty() or not is_instance_valid(actor) or not ACTIONS.has(action) or not FACES.has(direction):
		return
	actor.reset_animation()
	actor.play_action(action, direction)
	actor.set_process(frame_index < 0)
	_demo_locked = true
	if frame_index >= 0:
		var count: int = actor.sprite.sprite_frames.get_frame_count(action + "_" + direction)
		var fps: float = actor.sprite.sprite_frames.get_animation_speed(action + "_" + direction)
		actor.advance(float(clampi(frame_index, 0, count - 1)) / fps + 0.00001)
	queue_redraw()



func _fail_resources() -> void:
	_load_error = "Missing or invalid manifest / atlas: " + manifest_path
	for sample in _samples:
		sample.free()
	_samples.clear()
	set_process(false)
	set_process_input(false)
	queue_redraw()

func get_load_error() -> String:
	return _load_error
