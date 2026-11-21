extends Resource
## Visual equipment only: no health, resistance, ammo or movement tuning.
@export var armor_id := "scout"
@export var display_name := "巡行装甲"
@export var torso_texture: Texture2D
@export var walk_texture: Texture2D
@export var actions_texture: Texture2D
@export var death_texture: Texture2D
## Optional complete 3x raster set; gameplay frames and sockets remain 48px.
@export var detail_torso_texture: Texture2D
@export var detail_walk_texture: Texture2D
@export var detail_actions_texture: Texture2D
@export var detail_death_texture: Texture2D
@export var palette_from := PackedColorArray()
@export var palette_to := PackedColorArray()
@export var sleeve_outline := Color("101d28")
@export var sleeve_shadow := Color("354d61")
@export var sleeve_light := Color("526c7d")
@export var joint_color := Color("1b2d3c")
@export var glove_color := Color("718b94")
# Two source-frame regions per facing: south, north, west, east.
@export var shoulder_regions: Array[Rect2i] = [Rect2i(14,18,6,7), Rect2i(28,18,6,7), Rect2i(14,18,6,7), Rect2i(28,18,6,7), Rect2i(16,19,4,5), Rect2i(24,18,8,7), Rect2i(16,18,8,7), Rect2i(28,19,4,5)]

func _valid_color(color: Color) -> bool:
	for value in [color.r, color.g, color.b, color.a]:
		if not is_finite(value) or value < 0.0 or value > 1.0:
			return false
	return color.a == 1.0

func is_valid() -> bool:
	if armor_id.strip_edges().is_empty() or display_name.strip_edges().is_empty() or torso_texture == null or torso_texture.get_size() != Vector2(192,48):
		return false
	if palette_from.size() != palette_to.size() or shoulder_regions.size() != 8:
		return false
	for entry in [[walk_texture,Vector2(192,192)],[actions_texture,Vector2(288,192)],[death_texture,Vector2(192,48)]]:
		if entry[0] != null and entry[0].get_size() != entry[1]:
			return false
	var detail_count := 0
	for entry in [[detail_torso_texture,Vector2(576,144)],[detail_walk_texture,Vector2(576,576)],[detail_actions_texture,Vector2(864,576)],[detail_death_texture,Vector2(576,144)]]:
		if entry[0] != null:
			if entry[0].get_size() != entry[1]:
				return false
			detail_count += 1
	if detail_count != 0 and detail_count != 4:
		return false
	var seen := {}
	for index in palette_from.size():
		if not _valid_color(palette_from[index]) or not _valid_color(palette_to[index]) or seen.has(palette_from[index].to_rgba32()):
			return false
		seen[palette_from[index].to_rgba32()] = true
	for color in [sleeve_outline, sleeve_shadow, sleeve_light, joint_color, glove_color]:
		if not _valid_color(color):
			return false
	for region in shoulder_regions:
		if region.size.x <= 0 or region.size.y <= 0 or not Rect2i(0,0,48,48).encloses(region):
			return false
	return true

func map_color(color: Color) -> Color:
	for index in mini(palette_from.size(), palette_to.size()):
		if palette_from[index].to_rgba32() == color.to_rgba32():
			return Color.hex(palette_to[index].to_rgba32())
	return color

func remap_image(source: Image) -> Image:
	if source == null or not is_valid():
		return null
	var result := source.duplicate() as Image
	result.convert(Image.FORMAT_RGBA8)
	if palette_from.is_empty():
		return result
	var lookup := {}
	for index in palette_from.size():
		lookup[palette_from[index].to_rgba32()] = palette_to[index].to_rgba32()
	result.clear_mipmaps()
	var bytes := result.get_data()
	for offset in range(0,bytes.size(),4):
		var key := (int(bytes[offset]) << 24) | (int(bytes[offset+1]) << 16) | (int(bytes[offset+2]) << 8) | int(bytes[offset+3])
		if lookup.has(key):
			var replacement: int = lookup[key]
			for channel in 4:
				bytes[offset+channel] = (replacement >> ((3-channel)*8)) & 255
	return Image.create_from_data(result.get_width(),result.get_height(),false,Image.FORMAT_RGBA8,bytes)

func get_torso_image() -> Image:
	return remap_image(torso_texture.get_image()) if is_valid() else null

func get_atlas_override(path: String) -> Texture2D:
	match path.get_file():
		"walk.png": return walk_texture
		"actions.png": return actions_texture
		"death.png": return death_texture
	return null

func has_atlas_overrides() -> bool:
	return walk_texture != null or actions_texture != null or death_texture != null

func has_detail_textures() -> bool:
	return detail_torso_texture != null and detail_walk_texture != null and detail_actions_texture != null and detail_death_texture != null

func get_detail_images() -> Dictionary:
	if not has_detail_textures() or not is_valid():
		return {}
	return {"aim": remap_image(detail_torso_texture.get_image()), "walk": remap_image(detail_walk_texture.get_image()), "actions": remap_image(detail_actions_texture.get_image()), "death": remap_image(detail_death_texture.get_image())}
