extends Node2D
## 只对被箱体遮挡的玩家补一圈轮廓，不透视或标记敌人。
var occluders: Array[Node2D] = []

func _ready() -> void:
	z_as_relative = false
	z_index = 80
	visible = false

func _process(_delta: float) -> void:
	var actor: Node2D = get_parent() as Node2D
	visible = false
	if not is_instance_valid(actor) or not actor.is_alive():
		return
	for cargo: Node2D in occluders:
		if is_instance_valid(cargo) and cargo.occludes_actor(actor.global_position):
			visible = true
			break

func _draw() -> void:
	var silhouette := PackedVector2Array([
		Vector2(-6, -29), Vector2(6, -29), Vector2(6, -21),
		Vector2(14, -21), Vector2(14, -8), Vector2(9, -8),
		Vector2(9, 3), Vector2(1, 3), Vector2(0, -2),
		Vector2(-1, 3), Vector2(-9, 3), Vector2(-9, -8),
		Vector2(-14, -8), Vector2(-14, -21), Vector2(-6, -21), Vector2(-6, -29)
	])
	draw_polyline(silhouette, Color("0c3039"), 3.0)
	draw_polyline(silhouette, Color("7bdfcf"), 1.0)
