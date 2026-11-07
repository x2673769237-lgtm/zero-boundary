extends Resource
## Transparent component atlases share the character's existing 48px frame grid.
@export var part_id: String
@export var display_name: String
@export_enum("head", "torso", "arms", "legs") var slot: String = "head"
@export var walk_texture: Texture2D
@export var actions_texture: Texture2D
@export var death_texture: Texture2D
@export var aim_texture: Texture2D
@export var sleeve_outline := Color("101d28")
@export var sleeve_shadow := Color("354d61")
@export var sleeve_light := Color("526c7d")
@export var joint_color := Color("1b2d3c")
@export var glove_color := Color("718b94")
@export var shoulder_regions: Array[Rect2i] = [Rect2i(14,18,6,7), Rect2i(28,18,6,7), Rect2i(14,18,6,7), Rect2i(28,18,6,7), Rect2i(16,19,4,5), Rect2i(24,18,8,7), Rect2i(16,18,8,7), Rect2i(28,19,4,5)]

func is_valid() -> bool:
	if part_id.strip_edges().is_empty() or display_name.strip_edges().is_empty() or slot not in ["head", "torso", "arms", "legs"]:
		return false
	for entry in [[walk_texture,Vector2(192,192)], [actions_texture,Vector2(288,192)], [death_texture,Vector2(192,48)]]:
		if entry[0] == null or entry[0].get_size() != entry[1]:
			return false
	if slot == "legs":
		return aim_texture == null
	if aim_texture == null or aim_texture.get_size() != Vector2(192,48):
		return false
	if slot == "arms":
		if shoulder_regions.size() != 8:
			return false
		for region in shoulder_regions:
			if not region.has_area() or not Rect2i(0,0,48,48).encloses(region):
				return false
		for color in [sleeve_outline, sleeve_shadow, sleeve_light, joint_color, glove_color]:
			if color.a != 1.0 or not Vector3(color.r,color.g,color.b).is_finite():
				return false
	return true

func get_texture(atlas_key: String) -> Texture2D:
	match atlas_key:
		"walk": return walk_texture
		"actions": return actions_texture
		"death": return death_texture
		"aim": return aim_texture
	return null

func map_color(color: Color) -> Color:
	return color
