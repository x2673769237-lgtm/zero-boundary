extends Node2D
## A projected metal volume. The ground footprint remains the physics authority.

const DEPTH: Script = preload("res://scripts/visual/depth.gd")
const ROOF_SKEW: float = 6.0

var footprint: Rect2 = Rect2()
var height: float = 36.0
var cargo_index: int = 0
var occlusion_alpha: float = 1.0
var _observer: Node2D


func _ready() -> void:
	DEPTH.apply(self, footprint.end.y)
	queue_redraw()


func roof_rect() -> Rect2:
	return Rect2(footprint.position + Vector2(-ROOF_SKEW, -height), footprint.size)


func set_observer(player: Node2D) -> void:
	_observer = player


func _process(delta: float) -> void:
	var target_alpha: float = 1.0
	if is_instance_valid(_observer):
		if occludes_actor(_observer.global_position):
			target_alpha = 0.48
	occlusion_alpha = move_toward(occlusion_alpha, target_alpha, maxf(0.0, delta) * 4.0)
	modulate.a = occlusion_alpha


func occludes_actor(feet: Vector2) -> bool:
	var silhouette: Rect2 = Rect2(feet + Vector2(-16, -34), Vector2(32, 42))
	return feet.y < footprint.end.y and silhouette.intersects(roof_rect().merge(footprint))


func _draw() -> void:
	var width: float = footprint.size.x
	var length: float = footprint.size.y
	var left: float = -width * 0.5
	var right: float = width * 0.5
	var roof: Rect2 = Rect2(left - ROOF_SKEW, -length - height, width, length)
	var warm: bool = cargo_index % 3 == 1
	var face: Color = Color("314553") if not warm else Color("4a4741")
	var roof_color: Color = Color("647985") if not warm else Color("79766b")
	var accent: Color = Color("70c7c4") if not warm else Color("deb16b")
	# Right-hand steel wall: no shadow is painted in this sorted foreground node.
	var side: PackedVector2Array = PackedVector2Array([
		Vector2(right - ROOF_SKEW, -length - height), Vector2(right, -length),
		Vector2(right, 0), Vector2(right - ROOF_SKEW, -height),
	])
	draw_colored_polygon(side, Color("172a36"))
	draw_line(Vector2(right - 1, -length + 2), Vector2(right - 1, -2), Color("3d5664"), 2)
	for offset: int in range(18, int(length) - 5, 28):
		var y: float = -float(offset)
		draw_line(Vector2(right - ROOF_SKEW + 1, y - height), Vector2(right - 1, y), Color("0d202c"), 2)
	# South-facing panel closes at y=0, exactly the collision footprint's front edge.
	var front: PackedVector2Array = PackedVector2Array([
		Vector2(left - ROOF_SKEW, -height), Vector2(right - ROOF_SKEW, -height),
		Vector2(right, 0), Vector2(left, 0),
	])
	draw_colored_polygon(front, face)
	draw_colored_polygon(PackedVector2Array([
		Vector2(left - ROOF_SKEW + 3, -height + 4), Vector2(right - ROOF_SKEW - 4, -height + 4),
		Vector2(right - 4, -6), Vector2(left + 2, -6),
	]), face.lightened(0.065))
	for x: int in range(int(left) + 17, int(right) - 8, 28):
		draw_line(Vector2(x - ROOF_SKEW, -height + 5), Vector2(x - 1, -6), face.darkened(0.43), 3)
		draw_line(Vector2(x - ROOF_SKEW + 2, -height + 5), Vector2(x + 1, -6), face.lightened(0.13), 1)
	draw_line(Vector2(left, -2), Vector2(right, -2), Color("0c1b26"), 4)
	draw_line(Vector2(left - ROOF_SKEW, -height), Vector2(right - ROOF_SKEW, -height), Color("9baaaa"), 2)
	# Recessed nameplate and a narrow status lamp make the front face readable.
	var front_mid: float = -ROOF_SKEW * 0.5
	draw_rect(Rect2(front_mid - 20, -height + 9, 40, maxf(14.0, height - 16.0)), Color("152a37"))
	draw_rect(Rect2(front_mid - 17, -height + 12, 3, maxf(8.0, height - 22.0)), accent)
	draw_string(ThemeDB.fallback_font, Vector2(front_mid - 9, -10), "C-%02d" % (cargo_index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("b7c8ca"))
	# Roof plate: broad, quiet panels with machined rim and restrained metal grain.
	draw_rect(roof, Color("162b38"))
	draw_rect(roof.grow(-2), roof_color)
	draw_rect(roof.grow(-6), roof_color.darkened(0.14))
	draw_rect(Rect2(roof.position + Vector2(3, 3), Vector2(width - 6, 3)), Color("b3c3c5"))
	draw_rect(Rect2(roof.position + Vector2(3, 6), Vector2(3, length - 11)), roof_color.lightened(0.15))
	draw_rect(Rect2(roof.position + Vector2(width - 6, 6), Vector2(3, length - 9)), Color("3c535f"))
	draw_rect(Rect2(roof.position + Vector2(4, length - 6), Vector2(width - 7, 4)), Color("233d4c"))
	for x: int in range(int(roof.position.x) + 18, int(roof.end.x) - 9, 28):
		draw_rect(Rect2(x, roof.position.y + 9, 2, length - 19), roof_color.darkened(0.32))
		draw_rect(Rect2(x + 2, roof.position.y + 9, 1, length - 19), roof_color.lightened(0.10))
	# Short diagonal safety livery is confined to the lid's front edge.
	var band: Rect2 = Rect2(roof.position + Vector2(8, length - 20), Vector2(width - 16, 10))
	draw_rect(band, Color("24333b"))
	for x: int in range(int(band.position.x) + 6, int(band.end.x) - 4, 14):
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, band.position.y), Vector2(x + 5, band.position.y),
			Vector2(x, band.end.y), Vector2(x - 5, band.end.y),
		]), Color("c9a45f"))
	var badge: Rect2 = Rect2(roof.get_center() + Vector2(-23, -13), Vector2(46, 28))
	draw_rect(badge, Color("203846"))
	draw_rect(badge.grow(-2), Color("405b68"), false, 1)
	draw_rect(Rect2(badge.position + Vector2(5, 5), Vector2(3, 18)), accent)
	draw_string(ThemeDB.fallback_font, badge.position + Vector2(14, 20), "%02d" % (cargo_index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("d5dedb"))
	for corner: Vector2 in [roof.position + Vector2(8, 8), roof.position + Vector2(width - 12, 8), roof.end - Vector2(12, 27), roof.position + Vector2(8, length - 27)]:
		draw_rect(Rect2(corner, Vector2(4, 4)), Color("263d49"))
		draw_rect(Rect2(corner, Vector2(3, 2)), Color("b3bdb8"))
	# The crown is the final shared edge, visually separating roof and vertical face.
	draw_line(Vector2(left - ROOF_SKEW + 1, -height + 1), Vector2(right - ROOF_SKEW - 1, -height + 1), Color("93a9ad"), 2)
