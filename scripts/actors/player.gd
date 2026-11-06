extends CharacterBody2D

const DEPTH: Script = preload("res://scripts/visual/depth.gd")
const SHADOW: Script = preload("res://scripts/visual/actor_shadow.gd")

@export var move_speed: float = 170.0
@export var dash_speed: float = 460.0
@export var dash_duration: float = 0.14
@export var dash_cooldown: float = 1.1
var health: Node
var weapon: Node2D
var dash_cooldown_remaining: float = 0.0
var dash_remaining: float = 0.0
var dash_direction: Vector2 = Vector2.RIGHT
var last_move: Vector2 = Vector2.RIGHT
var gait: float = 0.0
var hit_flash: float = 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	DEPTH.apply(self, global_position.y)
	var ground_shadow: Node2D = SHADOW.new()
	ground_shadow.name = "GroundShadow"
	add_child(ground_shadow)
	add_to_group("player")
	collision_layer = 2
	collision_mask = 5
	health = preload("res://scripts/core/health.gd").new()
	health.name = "Health"
	add_child(health)
	health.died.connect(_on_death)
	weapon = preload("res://scripts/combat/weapon.gd").new()
	weapon.name = "Weapon"
	weapon.position = DEPTH.HAND_OFFSET
	add_child(weapon)
	var camera := Camera2D.new()
	camera.name = "Camera2D"
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = 1536
	camera.limit_bottom = 960
	camera.position_smoothing_enabled = false
	add_child(camera)

func _physics_process(delta: float) -> void:
	hit_flash = maxf(0.0, hit_flash - delta)
	if not is_alive():
		velocity = Vector2.ZERO
		queue_redraw()
		return
	weapon.aim_at(get_global_mouse_position())
	weapon.tick(delta)
	dash_cooldown_remaining = maxf(0.0, dash_cooldown_remaining - delta)
	var movement: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if movement != Vector2.ZERO:
		last_move = movement
	if Input.is_action_just_pressed("dash") and dash_cooldown_remaining <= 0.0:
		dash_direction = movement if movement != Vector2.ZERO else last_move
		dash_remaining = dash_duration
		dash_cooldown_remaining = dash_cooldown
	if dash_remaining > 0.0:
		velocity = dash_direction * dash_speed
		dash_remaining = maxf(0.0, dash_remaining - delta)
	else:
		velocity = movement * move_speed
	move_and_slide()
	DEPTH.apply(self, global_position.y)
	gait += delta * velocity.length() * 0.09
	if Input.is_action_just_pressed("reload"):
		weapon.state.start_reload()
	if Input.is_action_pressed("shoot"):
		weapon.try_shoot()
	queue_redraw()

func take_damage(amount: float) -> void:
	if health.damage(amount):
		hit_flash = 0.12

func is_alive() -> bool:
	return is_instance_valid(health) and not health.dead

func _on_death() -> void:
	velocity = Vector2.ZERO
	dash_remaining = 0.0
	weapon.state.cancel()
	collision_layer = 0
	collision_mask = 0
	queue_redraw()

func _draw() -> void:
	var armor: Color = Color("d8f7ef") if hit_flash > 0.0 else Color("597783")
	var highlight: Color = Color("f2fff6") if hit_flash > 0.0 else Color("9eb5ba")
	if not is_alive():
		armor = Color("354350")
		highlight = Color("62717a")
	var step: float = roundf(sin(gait) * 2.0) if velocity.length() > 1 else 0.0
	# Feet touch the unchanged physics origin; the body rises above that plane.
	draw_rect(Rect2(-7, -8 + step, 5, 9), Color("1b2b36"))
	draw_rect(Rect2(2, -8 - step, 5, 9), Color("263a49"))
	draw_rect(Rect2(-8, -1 + step, 6, 3), Color("121e29"))
	draw_rect(Rect2(2, -1 - step, 6, 3), Color("121e29"))
	draw_rect(Rect2(-7, -2 + step, 4, 1), Color("748e96"))
	draw_rect(Rect2(3, -2 - step, 4, 1), Color("748e96"))
	# Torso front and right edge carry distinct lighting instead of a flat square.
	draw_rect(Rect2(-11, -20, 22, 17), Color("142630"))
	draw_rect(Rect2(-9, -19, 18, 14), armor)
	draw_rect(Rect2(-8, -19, 14, 2), highlight)
	draw_rect(Rect2(7, -16, 2, 11), Color("344c5b"))
	draw_rect(Rect2(-6, -13, 12, 7), Color("263c49"))
	draw_rect(Rect2(-4, -12, 3, 4), Color("72d7c7"))
	draw_rect(Rect2(1, -12, 3, 4), Color("496873"))
	draw_rect(Rect2(-6, -5, 12, 3), Color("1b2b36"))
	draw_rect(Rect2(-2, -5, 4, 2), Color("a0b0ac"))
	# Shoulder caps and helmet rise toward the top of the screen, never rotating.
	draw_rect(Rect2(-13, -18, 5, 9), Color("344c59"))
	draw_rect(Rect2(-12, -18, 4, 3), highlight)
	draw_rect(Rect2(8, -18, 5, 9), Color("344c59"))
	draw_rect(Rect2(8, -18, 4, 3), armor)
	draw_rect(Rect2(-6, -28, 12, 11), Color("132532"))
	draw_rect(Rect2(-5, -27, 10, 8), Color("597c89"))
	draw_rect(Rect2(-4, -27, 8, 2), highlight)
	draw_rect(Rect2(-5, -23, 10, 4), Color("172d39"))
	draw_rect(Rect2(-4, -23, 8, 2), Color("7bf0db") if is_alive() else Color("47646a"))
	draw_rect(Rect2(4, -25, 2, 6), Color("253b48"))
	if dash_remaining > 0.0:
		draw_line(DEPTH.HAND_OFFSET - dash_direction * 15, DEPTH.HAND_OFFSET - dash_direction * 30, Color("74ddcf"), 3.0)
