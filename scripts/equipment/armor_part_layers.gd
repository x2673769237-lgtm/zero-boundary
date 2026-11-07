extends RefCounted
## The maps describe ownership in the original atlases. Custom component art
## supplies its own transparency and may extend beyond its original pixels.
const MASK_PATH := "res://resources/animation/armor_part_masks.json"
const SIZE := 48
const GRIDS := {"walk": Vector2i(4,4), "actions": Vector2i(6,4), "death": Vector2i(4,1), "aim": Vector2i(4,1)}
const SLOTS := ["legs", "torso", "head", "arms"]
const SYMBOLS := ".LTHA"
static var _maps: Dictionary = {}

static func compose(base: Image, overrides: Dictionary, atlas_key: String) -> Image:
	if overrides.is_empty():
		return base
	if base == null:
		return null
	var layers := split(base, atlas_key)
	if layers.is_empty():
		return null
	for slot in overrides:
		var item: Variant = overrides[slot]
		if not SLOTS.has(slot) or not item is Dictionary or not item.get("image") is Image or not item.get("replace") is bool:
			return null
		var source: Image = item.image
		if source.get_size() != base.get_size():
			return null
		if item.replace:
			layers[slot] = _rgba(source)
		else:
			var data := _rgba(source).get_data()
			layers[slot] = _extract(data, base.get_size(), _maps[atlas_key], SLOTS.find(slot) + 1)
	var result := Image.create(base.get_width(), base.get_height(), false, Image.FORMAT_RGBA8)
	var bounds := Rect2i(Vector2i.ZERO, base.get_size())
	for slot in SLOTS:
		result.blend_rect(layers[slot], bounds, Vector2i.ZERO)
	return result

static func split(source: Image, atlas_key: String) -> Dictionary:
	if source == null or not GRIDS.has(atlas_key) or source.get_size() != GRIDS[atlas_key] * SIZE or not _load_maps():
		return {}
	var owners: PackedByteArray = _maps[atlas_key]
	var data := _rgba(source).get_data()
	# Full-suit textures with a different silhouette need explicit part atlases.
	# Refuse to discard any pixels outside the original ownership map.
	for index in owners.size():
		if owners[index] == 0 and data[index * 4 + 3] != 0:
			return {}
	var layers := {}
	for index in SLOTS.size():
		layers[SLOTS[index]] = _extract(data, source.get_size(), owners, index + 1)
	return layers

static func _rgba(source: Image) -> Image:
	var image := source.duplicate() as Image
	image.convert(Image.FORMAT_RGBA8)
	image.clear_mipmaps()
	return image

static func _extract(data: PackedByteArray, dimensions: Vector2i, owners: PackedByteArray, part: int) -> Image:
	var layer := PackedByteArray()
	layer.resize(data.size())
	for index in owners.size():
		if owners[index] == part:
			for channel in 4:
				var offset := index * 4 + channel
				layer[offset] = data[offset]
	return Image.create_from_data(dimensions.x, dimensions.y, false, Image.FORMAT_RGBA8, layer)

static func _load_maps() -> bool:
	if not _maps.is_empty():
		return true
	if not FileAccess.file_exists(MASK_PATH):
		return false
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(MASK_PATH)) != OK:
		return false
	var data: Variant = parser.data
	if not data is Dictionary or data.get("schema_version") != 1 or data.get("frame_size") != [48.0,48.0] or not data.get("atlases") is Dictionary:
		return false
	var maps := {}
	for atlas_key in GRIDS:
		var grid: Vector2i = GRIDS[atlas_key]
		var frames: Variant = data.atlases.get(atlas_key)
		if not frames is Array or frames.size() != grid.x * grid.y:
			return false
		var width := grid.x * SIZE
		var owners := PackedByteArray()
		owners.resize(width * grid.y * SIZE)
		for index in frames.size():
			var frame: Variant = frames[index]
			if not frame is Dictionary or not frame.get("rows") is Array or not _valid_coordinate(frame.get("x")) or not _valid_coordinate(frame.get("y")):
				return false
			var x := int(frame.x)
			var y := int(frame.y)
			var rows: Array = frame.rows
			if rows.is_empty() or y + rows.size() > SIZE or not rows[0] is String:
				return false
			var row_width: int = rows[0].length()
			if row_width == 0 or x + row_width > SIZE:
				return false
			var start := Vector2i(index % grid.x * SIZE + x, floori(float(index) / grid.x) * SIZE + y)
			for row in rows.size():
				if not rows[row] is String or rows[row].length() != row_width:
					return false
				for col in row_width:
					var owner := SYMBOLS.find(rows[row][col])
					if owner < 0:
						return false
					owners[(start.y + row) * width + start.x + col] = owner
		maps[atlas_key] = owners
	_maps = maps
	return true

static func _valid_coordinate(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= 0 and value < SIZE and value == floorf(float(value))
