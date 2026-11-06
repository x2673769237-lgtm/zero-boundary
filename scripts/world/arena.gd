extends Node2D
## Deterministic 32-pixel factory floor. Physics and AStar use the same rectangles.

const SIZE: Vector2 = Vector2(1536, 960)
const CELL_SIZE: int = 32
const DEPTH: Script = preload("res://scripts/visual/depth.gd")
const CARGO_VISUAL: Script = preload("res://scripts/world/cargo_visual.gd")
const CRATES: Array[Rect2] = [
	Rect2(352, 256, 128, 160),
	Rect2(352, 544, 128, 128),
	Rect2(672, 384, 192, 128),
	Rect2(960, 256, 96, 192),
	Rect2(1120, 576, 192, 96),
	Rect2(640, 96, 128, 96),
	Rect2(896, 704, 96, 128),
]

var player_spawn: Vector2 = Vector2(176, 480)
var enemy_spawns: Array[Vector2] = [
	Vector2(608, 224), Vector2(1088, 192), Vector2(1344, 416),
	Vector2(736, 736), Vector2(1216, 800), Vector2(496, 800),
]
var _grid: AStarGrid2D = AStarGrid2D.new()
var _built: bool = false
var cargo_visuals: Array[Node2D] = []


func setup() -> void:
	if _built:
		return
	_built = true
	z_as_relative = false
	z_index = DEPTH.FLOOR
	_grid.region = Rect2i(0, 0, 48, 30)
	_grid.cell_size = Vector2(CELL_SIZE, CELL_SIZE)
	_grid.offset = Vector2(16, 16)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	var walls: Array[Rect2] = [
		Rect2(0, 0, SIZE.x, 32), Rect2(0, SIZE.y - 32, SIZE.x, 32),
		Rect2(0, 32, 32, SIZE.y - 64), Rect2(SIZE.x - 32, 32, 32, SIZE.y - 64),
	]
	for rectangle: Rect2 in walls:
		_add_solid(rectangle, "Boundary")
	for rectangle: Rect2 in CRATES:
		_add_solid(rectangle, "Cargo")
	_build_visuals()
	queue_redraw()


func _build_visuals() -> void:
	var shadows: FactoryShadows = FactoryShadows.new()
	shadows.name = "FactoryGroundShadows"
	shadows.z_as_relative = false
	shadows.z_index = DEPTH.SHADOW
	shadows.footprints = CRATES.duplicate()
	add_child(shadows)
	var heights: Array[float] = [32.0, 38.0, 34.0, 42.0, 32.0, 36.0, 40.0]
	for index: int in range(CRATES.size()):
		var rectangle: Rect2 = CRATES[index]
		var cargo: Node2D = CARGO_VISUAL.new() as Node2D
		cargo.name = "CargoVolume%02d" % (index + 1)
		cargo.set("footprint", rectangle)
		cargo.set("height", heights[index])
		cargo.set("cargo_index", index)
		cargo.position = Vector2(rectangle.get_center().x, rectangle.end.y)
		add_child(cargo)
		cargo_visuals.append(cargo)
	for x: int in range(32, 1504, 64):
		_add_wall_visual(Rect2(x, 0, 64, 32), 34.0, &"north")
		_add_wall_visual(Rect2(x, 928, 64, 32), 20.0, &"south")
	for y: int in range(32, 928, 64):
		_add_wall_visual(Rect2(0, y, 32, 64), 28.0, &"west")
		_add_wall_visual(Rect2(1504, y, 32, 64), 28.0, &"east")


func _add_wall_visual(rectangle: Rect2, wall_height: float, orientation: StringName) -> void:
	var wall: FactoryWall = FactoryWall.new()
	wall.footprint = rectangle
	wall.height = wall_height
	wall.side = orientation
	wall.position = Vector2(rectangle.get_center().x, rectangle.end.y)
	add_child(wall)
	DEPTH.apply(wall, rectangle.end.y)


func _add_solid(rectangle: Rect2, label: String) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.name = label
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group("world")
	body.position = rectangle.get_center()
	var shape_node: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = rectangle.size
	shape_node.shape = shape
	body.add_child(shape_node)
	add_child(body)
	var first: Vector2i = Vector2i(rectangle.position / float(CELL_SIZE))
	var last: Vector2i = Vector2i((rectangle.end - Vector2.ONE) / float(CELL_SIZE))
	for y: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			_grid.set_point_solid(Vector2i(x, y))


func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	if not _built:
		setup()
	var start: Vector2i = _nearest_walkable(from)
	var goal: Vector2i = _nearest_walkable(to)
	var result: PackedVector2Array = _grid.get_point_path(start, goal)
	return result


func _nearest_walkable(point: Vector2) -> Vector2i:
	var cell: Vector2i = Vector2i(floori(point.x / CELL_SIZE), floori(point.y / CELL_SIZE))
	cell.x = clampi(cell.x, 1, 46)
	cell.y = clampi(cell.y, 1, 28)
	if not _grid.is_point_solid(cell):
		return cell
	for radius: int in range(1, 48):
		for y: int in range(-radius, radius + 1):
			for x: int in range(-radius, radius + 1):
				if absi(x) != radius and absi(y) != radius:
					continue
				var candidate: Vector2i = cell + Vector2i(x, y)
				if _grid.is_in_boundsv(candidate) and not _grid.is_point_solid(candidate):
					return candidate
	return Vector2i(1, 1)


func _draw() -> void:
	# Powder-coated floor plates, with deterministic scuffs and recessed seams.
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("1c2a34"))
	for y: int in range(1, 29):
		for x: int in range(1, 47):
			var shade: int = (x * 17 + y * 29) % 7
			var base: Color = Color("202e37").lightened(float(shade) * 0.003)
			var plate: Rect2 = Rect2(x * 32 + 1, y * 32 + 1, 30, 30)
			draw_rect(plate, base)
			if (x * 7 + y * 13) % 23 == 0:
				draw_rect(Rect2(plate.position + Vector2(6, 8), Vector2(13, 1)), Color("34414a"))
			if x % 4 == 0 and y % 3 == 0:
				draw_rect(Rect2(plate.position + Vector2(3, 3), Vector2(2, 2)), Color("43515a"))
	# The service lanes lead the eye through the playable spaces.
	draw_rect(Rect2(64, 448, 1408, 96), Color("23353b"))
	draw_rect(Rect2(512, 64, 64, 832), Color("24333c"))
	draw_rect(Rect2(64, 452, 1408, 2), Color("56736c"))
	draw_rect(Rect2(64, 538, 1408, 2), Color("56736c"))
	for x: int in range(80, 1460, 64):
		draw_rect(Rect2(x, 492, 26, 3), Color("a69154").darkened(0.32))
	for y: int in range(72, 888, 64):
		draw_rect(Rect2(516, y, 2, 28), Color("637b75"))
	# Marked arrival pad and three cargo bays.
	_draw_bay(Rect2(96, 384, 160, 192), "01 / ENTRY", Color("71b0ac"))
	_draw_bay(Rect2(320, 224, 192, 224), "02 / CARGO", Color("b59962"))
	_draw_bay(Rect2(640, 352, 256, 192), "03 / POWER", Color("b59962"))
	_draw_bay(Rect2(1088, 544, 256, 160), "04 / HOLD", Color("b59962"))
	# Flush maintenance hatches and drains are floor details, never hidden walls.
	for location: Vector2 in [Vector2(192, 192), Vector2(800, 608), Vector2(1376, 192)]:
		draw_rect(Rect2(location, Vector2(64, 40)), Color("17232c"))
		draw_rect(Rect2(location + Vector2(2, 2), Vector2(60, 36)), Color("2f3d47"), false, 2)
		for line: int in range(5):
			draw_rect(Rect2(location + Vector2(7, 7 + line * 6), Vector2(50, 2)), Color("121d26"))
	draw_string(ThemeDB.fallback_font, Vector2(1192, 905), "ZERO // BOUNDARY     Z-07", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("5b737b"))
	# Soft pools of emergency light are layered transparent pixels, not assets.
	for location: Vector2 in [Vector2(176, 64), Vector2(544, 64), Vector2(1200, 64), Vector2(64, 752), Vector2(1472, 464)]:
		for ring: int in range(4, 0, -1):
			draw_circle(location, float(ring * 19), Color(0.35, 0.83, 0.79, 0.013))


func _draw_bay(rectangle: Rect2, label: String, color: Color) -> void:
	var ink: Color = color.darkened(0.38)
	draw_rect(rectangle, ink, false, 2)
	for corner: Vector2 in [rectangle.position, rectangle.position + Vector2(rectangle.size.x - 18, 0), rectangle.end - Vector2(18, 2), rectangle.position + Vector2(0, rectangle.size.y - 2)]:
		draw_rect(Rect2(corner, Vector2(18, 2)), color)
	draw_string(ThemeDB.fallback_font, rectangle.position + Vector2(4, -8), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color.darkened(0.08))


class FactoryShadows extends Node2D:
	var footprints: Array[Rect2] = []

	func _draw() -> void:
		for rectangle: Rect2 in footprints:
			var south_west: Vector2 = Vector2(rectangle.position.x, rectangle.end.y)
			var north_east: Vector2 = Vector2(rectangle.end.x, rectangle.position.y)
			draw_colored_polygon(PackedVector2Array([
				south_west + Vector2(1, -1), rectangle.end + Vector2(-1, -1), north_east + Vector2(-1, 2),
				north_east + Vector2(29, 19), rectangle.end + Vector2(29, 23), south_west + Vector2(20, 21),
			]), Color(0.015, 0.035, 0.055, 0.16))
			draw_colored_polygon(PackedVector2Array([
				south_west, rectangle.end, north_east,
				north_east + Vector2(19, 13), rectangle.end + Vector2(19, 16), south_west + Vector2(14, 14),
			]), Color(0.015, 0.025, 0.045, 0.23))
			draw_rect(Rect2(rectangle.position + Vector2(3, 5), rectangle.size + Vector2(4, 3)), Color(0.01, 0.025, 0.04, 0.3))
		# Wall contact shade stays below every actor, even along the south boundary.
		draw_rect(Rect2(32, 32, 1472, 9), Color(0.01, 0.025, 0.04, 0.24))
		draw_rect(Rect2(32, 32, 8, 896), Color(0.01, 0.025, 0.04, 0.22))
		draw_rect(Rect2(1497, 32, 7, 896), Color(0.01, 0.025, 0.04, 0.18))


class FactoryWall extends Node2D:
	var footprint: Rect2
	var height: float = 28.0
	var side: StringName = &"north"

	func _draw() -> void:
		var width: float = footprint.size.x
		var length: float = footprint.size.y
		var left: float = -width * 0.5
		var top: float = -length - height
		# Wall crown, recessed front panel and bright sill form a closed volume.
		draw_rect(Rect2(left, -height, width, height), Color("172b39"))
		draw_rect(Rect2(left + 2, -height + 3, width - 4, height - 6), Color("354e60"))
		draw_rect(Rect2(left + 4, -height + 5, width - 8, maxf(3.0, height - 15)), Color("294353"))
		draw_rect(Rect2(left, -4, width, 4), Color("101f2b"))
		draw_rect(Rect2(left + 3, -height + 2, width - 6, 2), Color("718996"))
		draw_rect(Rect2(left, top, width, length), Color("152b38"))
		draw_rect(Rect2(left + 2, top + 2, width - 4, length - 4), Color("4e6573"))
		draw_rect(Rect2(left + 4, top + 4, width - 8, length - 8), Color("394f60"))
		draw_rect(Rect2(left + 2, top + 2, width - 4, 2), Color("80959c"))
		draw_rect(Rect2(left + 2, -height - 3, width - 4, 3), Color("66808d"))
		if side == &"north" or side == &"south":
			# The north crown projects outside the camera limits; its service pipe
			# runs across the visible front panel rather than disappearing offscreen.
			var pipe_y: float = -height + 18 if side == &"north" else top + 11
			draw_rect(Rect2(left + 3, pipe_y, width - 6, 5), Color("8f694c"))
			draw_rect(Rect2(left + 3, pipe_y, width - 6, 1), Color("c89968"))
			draw_rect(Rect2(left + 14, pipe_y - 3, 5, 11), Color("203542"))
			if int(footprint.position.x) % 192 == 32:
				draw_rect(Rect2(left + 18, -height + 7, 28, 8), Color("0b2330"))
				draw_rect(Rect2(left + 20, -height + 8, 24, 3), Color("8bd8ce"))
		else:
			draw_rect(Rect2(left + 10, top + 3, 5, length - 6), Color("8f694c"))
			draw_rect(Rect2(left + 10, top + 3, 1, length - 6), Color("c89968"))
			draw_rect(Rect2(left + 7, top + 16, 11, 5), Color("203542"))
			if int(footprint.position.y) % 192 == 32:
				draw_rect(Rect2(left + 20, top + 18, 5, 28), Color("0b2330"))
				draw_rect(Rect2(left + 21, top + 20, 2, 24), Color("80c7c4"))
