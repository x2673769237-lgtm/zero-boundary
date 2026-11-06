extends Node2D
## The actor owns the lifetime and transform, while the shadow keeps ground depth.

const DEPTH: Script = preload("res://scripts/visual/depth.gd")

@export var shadow_scale: Vector2 = Vector2.ONE

func _ready() -> void:
	z_as_relative = false
	z_index = DEPTH.SHADOW
	queue_redraw()

func _draw() -> void:
	# Soft stepped silhouette cast to the lower right, matching the factory light.
	draw_set_transform(Vector2.ZERO, 0.0, shadow_scale)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-10, 0), Vector2(-4, -2), Vector2(8, -1),
		Vector2(18, 4), Vector2(17, 7), Vector2(10, 9),
		Vector2(-2, 7), Vector2(-9, 4)
	]), Color(0.0, 0.015, 0.025, 0.20))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-8, 0), Vector2(6, -1), Vector2(13, 3),
		Vector2(10, 6), Vector2(-2, 5), Vector2(-8, 3)
	]), Color(0.0, 0.01, 0.02, 0.24))
	draw_rect(Rect2(-7, -1, 14, 4), Color(0.0, 0.01, 0.02, 0.26))
