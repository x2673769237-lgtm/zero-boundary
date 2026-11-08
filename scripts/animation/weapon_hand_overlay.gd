extends Node2D
## Drawn after the weapon, so its barrel cannot erase the gripping gloves.
var pose: Node2D

func get_overlay_hand_positions() -> Array:
	if not is_instance_valid(pose) or not pose.is_holding():
		return []
	if pose.weapon.get_grip_profile() == "one_handed":
		return [] # Both existing gloves are already present in the original frame.
	var hands: Dictionary = pose.get_hand_positions()
	return hands.values()

func _draw() -> void:
	if not is_instance_valid(pose) or not pose.is_holding():
		return
	var size: float = pose.get_display_scale()
	for point: Vector2 in get_overlay_hand_positions():
		var polygon := PackedVector2Array()
		for corner in [Vector2(-1.5,-1.5), Vector2(1.5,-1.5), Vector2(1.5,1.5), Vector2(-1.5,1.5)]:
			polygon.append(to_local(pose.actor.to_global(point + corner * size)))
		draw_colored_polygon(polygon, pose.get_material_color("sleeve_outline"))
		polygon.clear()
		for corner in [Vector2(-0.5,-0.5), Vector2(0.5,-0.5), Vector2(0.5,0.5), Vector2(-0.5,0.5)]:
			polygon.append(to_local(pose.actor.to_global(point + corner * size)))
		draw_colored_polygon(polygon, pose.get_material_color("glove_color"))
