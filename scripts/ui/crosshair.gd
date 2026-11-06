extends Node2D

func _ready() -> void:
	z_index = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_delta: float) -> void:
	visible = not get_tree().paused and get_parent().status == "active"
	queue_redraw()

func _draw() -> void:
	# 准星、枪管和弹丸采用同一显示高度；输入与物理仍使用地面坐标。
	var point: Vector2 = (get_global_mouse_position() + preload("res://scripts/visual/depth.gd").HAND_OFFSET).round()
	var cyan := Color("a8ffea")
	draw_line(point + Vector2(-9, 0), point + Vector2(-4, 0), cyan, 1)
	draw_line(point + Vector2(4, 0), point + Vector2(9, 0), cyan, 1)
	draw_line(point + Vector2(0, -9), point + Vector2(0, -4), cyan, 1)
	draw_line(point + Vector2(0, 4), point + Vector2(0, 9), cyan, 1)
	draw_rect(Rect2(point - Vector2.ONE, Vector2(2, 2)), Color("fff0c0"))
