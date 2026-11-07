extends Node2D

const DEPTH := preload("res://scripts/visual/depth.gd")
const RANGE := 36.0
const BLUE := Color("62cfff")

var _game: Node
var _player: CharacterBody2D
var _nearby := false
var _confirmation_remaining := 0.0

func _ready() -> void:
	name = "EnergySupply"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_game = get_parent()
	_player = _game.get("player") as CharacterBody2D
	position = _player.position + Vector2(-48, -48)
	DEPTH.apply(self, global_position.y)

func _process(delta: float) -> void:
	var nearby := _can_resupply_here()
	var confirmed := _confirmation_remaining > 0.0
	_confirmation_remaining = maxf(0.0, _confirmation_remaining - delta)
	if _nearby != nearby or confirmed != (_confirmation_remaining > 0.0):
		_nearby = nearby
		queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if key == KEY_E and try_resupply():
		get_viewport().set_input_as_handled()

func try_resupply() -> bool:
	if not _can_resupply_here() or not _player.weapon.refill_energy():
		return false
	_confirmation_remaining = 1.2
	queue_redraw()
	return true

func _can_resupply_here() -> bool:
	return is_inside_tree() and not get_tree().paused and is_instance_valid(_game) and _game.get("status") == "active" and is_instance_valid(_player) and _player.is_alive() and global_position.distance_squared_to(_player.global_position) <= RANGE * RANGE

func _draw() -> void:
	var edge := BLUE if _nearby else Color("3c7b99")
	draw_arc(Vector2.ZERO, RANGE, 0.0, TAU, 36, Color(edge, 0.24 if _nearby else 0.12), 1.0)
	draw_rect(Rect2(-20, -10, 40, 20), Color("111e2a"))
	draw_rect(Rect2(-19, -9, 38, 18), edge, false, 1.0)
	draw_rect(Rect2(-13, -5, 26, 10), Color("274658"))
	for x in [-11, 7]:
		draw_rect(Rect2(x, -3, 4, 6), edge)
	var bolt := PackedVector2Array([Vector2(1, -7), Vector2(-5, 1), Vector2(-1, 1), Vector2(-2, 7), Vector2(5, -1), Vector2(1, -1)])
	draw_colored_polygon(bolt, BLUE)
	var caption := "能量已补满" if _confirmation_remaining > 0.0 else ("E  能量补给" if _nearby else "能量补给")
	var font := ThemeDB.fallback_font
	var text_width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var text_position := Vector2(roundf(-text_width * 0.5), -17)
	draw_string_outline(font, text_position, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 2, Color("0b1620"))
	draw_string(font, text_position, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, BLUE)
