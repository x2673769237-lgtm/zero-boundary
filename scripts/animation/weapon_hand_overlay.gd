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
	if get_overlay_hand_positions().is_empty():
		return
	var weapon: Node2D = pose.weapon
	var drawn: Transform2D = weapon.get_draw_transform()
	# Use the model's upright side for both palms. Glove size belongs to the
	# person, so a compact sidearm does not shrink their fingers.
	var size: float = pose.get_display_scale()
	var in_actor: Transform2D = pose.actor.global_transform.affine_inverse() * global_transform
	var model_axes := in_actor * drawn
	var from_actor := in_actor.affine_inverse()
	var along := from_actor.basis_xform(model_axes.x.normalized() * size)
	var down := from_actor.basis_xform(model_axes.y.normalized() * size)
	var hands: Dictionary = pose.get_hand_positions()
	var outline: Color = pose.get_material_color("sleeve_outline")
	var leather: Color = pose.get_material_color("glove_color")
	var shadow: Color = pose.get_material_color("sleeve_shadow")
	var rifle: bool = weapon.get_grip_profile() == "rifle"
	var support := to_local(pose.actor.to_global(hands.support))
	draw_set_transform_matrix(Transform2D(along, down, support))
	if rifle:
		# A cupped palm meets the underside of the fore-end. The upper rail stays visible.
		draw_colored_polygon(PackedVector2Array([Vector2(-2,0),Vector2(1,-1),Vector2(2,-0.5),Vector2(1.5,1.5),Vector2(-1,2),Vector2(-2,1)]), outline)
		draw_rect(Rect2(-1,0,2.5,1), leather)
		draw_rect(Rect2(-1,1,1.5,0.7), shadow)
	else:
		# Heel of the support palm cups the near hand at the base of the pistol grip.
		draw_rect(Rect2(-1.5,-0.5,2.8,2), outline)
		draw_rect(Rect2(-0.8,0.3,1.8,0.8), leather)
	var primary := to_local(pose.actor.to_global(hands.primary))
	draw_set_transform_matrix(Transform2D(along, down, primary))
	draw_colored_polygon(PackedVector2Array([Vector2(-1.5,-1),Vector2(0,-1.5),Vector2(1.4,-0.8),Vector2(1,1),Vector2(0,1.8),Vector2(-1.5,1)]), outline)
	draw_rect(Rect2(-0.9,-0.6,1.9,1.1), leather)
	draw_rect(Rect2(-1,0.5,1.3,0.7), shadow)
