extends Node2D
## Drawn after the weapon, so its barrel cannot erase the gripping gloves.
var pose: Node2D
func _draw() -> void:
	if not is_instance_valid(pose) or not pose.is_holding():
		return
	for point in pose.get_hand_positions().values():
		var polygon := PackedVector2Array()
		for corner in [Vector2(-2,-2), Vector2(2,-2), Vector2(2,2), Vector2(-2,2)]:
			polygon.append(to_local(pose.actor.to_global(point + corner)))
		draw_colored_polygon(polygon, Color("10202a"))
		polygon.clear()
		for corner in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]:
			polygon.append(to_local(pose.actor.to_global(point + corner)))
		draw_colored_polygon(polygon, Color("718b94"))
