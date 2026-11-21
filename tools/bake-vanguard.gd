extends SceneTree
## Transfer the generated turntable's artwork onto the original pose and slot masks.
const LAYERS := preload("res://scripts/equipment/armor_part_layers.gd")
const REFERENCE := "res://art/protagonist/vanguard/source/turntable.png"
const OUTPUT := "res://art/protagonist/vanguard"
const SOURCES := {
	"walk": "res://art/protagonist/animations/walk.png",
	"actions": "res://art/protagonist/animations/actions.png",
	"death": "res://art/protagonist/animations/death.png",
	"aim": "res://art/protagonist/holding/torso.png"
}
# Coordinates were measured on the 1261x1247 transparent source, in the same
# south, north, west, east order as the game's animation frames.
const PANELS := [
	{"head":[Rect2i(244,98,184,182)], "torso":[Rect2i(265,283,140,141)], "arms":[Rect2i(211,248,76,182),Rect2i(386,250,72,180)], "legs":[Rect2i(251,414,76,138),Rect2i(343,414,76,138)]},
	{"head":[Rect2i(830,98,184,176)], "torso":[Rect2i(851,270,147,155)], "arms":[Rect2i(803,251,79,181),Rect2i(975,248,76,184)], "legs":[Rect2i(842,412,78,138),Rect2i(931,412,76,138)]},
	{"head":[Rect2i(247,699,178,173)], "torso":[Rect2i(273,870,96,153)], "arms":[Rect2i(273,876,45,136),Rect2i(324,861,82,155)], "legs":[Rect2i(285,1016,53,136),Rect2i(321,1016,66,136)]},
	{"head":[Rect2i(834,699,178,173)], "torso":[Rect2i(896,872,84,154)], "arms":[Rect2i(846,861,82,155),Rect2i(940,876,42,136)], "legs":[Rect2i(865,1016,58,136),Rect2i(911,1016,61,136)]}
]

var reference: Image
var density := 1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	density = 3 if "--detail" in OS.get_cmdline_user_args() else 1
	var output := OUTPUT.path_join("detail") if density == 3 else OUTPUT
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output)) != OK:
		quit(1)
		return
	reference = Image.load_from_file(ProjectSettings.globalize_path(REFERENCE))
	if reference == null or reference.get_size() != Vector2i(1261,1247):
		push_error("Vanguard reference size does not match the authored crop map")
		quit(1)
		return
	reference.convert(Image.FORMAT_RGBA8)
	var count := 0
	for key: String in SOURCES:
		var texture: Texture2D = load(SOURCES[key])
		var original := texture.get_image()
		var parts := LAYERS.split(original,key)
		if parts.size() != 4:
			push_error("Cannot load the source frame masks for " + key)
			quit(1)
			return
		var result := original.duplicate() as Image
		result.convert(Image.FORMAT_RGBA8)
		if density > 1:
			result.resize(original.get_width()*density, original.get_height()*density, Image.INTERPOLATE_NEAREST)
		var grid: Vector2i = LAYERS.GRIDS[key]
		for row in grid.y:
			for column in grid.x:
				var frame := Rect2i(column*48,row*48,48,48)
				var face := column if key == "aim" else row
				var lying := key == "death" and column == 3
				if lying:
					face = 3
				var torso: Image = parts.torso.get_region(frame)
				var center := torso.get_used_rect().get_center()
				for slot in LAYERS.SLOTS:
					var layer: Image = parts[slot].get_region(frame)
					stamp_part(result, frame.position, layer, center, PANELS[face][slot], key == "aim" and slot == "arms", lying)
				count += 1
		var path := ProjectSettings.globalize_path(output.path_join(key + ".png"))
		if FileAccess.file_exists(path) and "--replace" not in OS.get_cmdline_user_args():
			var existing := Image.load_from_file(path)
			if existing == null or existing.get_data() != result.get_data():
				push_error("Refusing to overwrite different artwork: " + path)
				quit(1)
				return
		elif result.save_png(path) != OK:
			push_error("Cannot save " + path)
			quit(1)
			return
	print("VANGUARD BAKE: %d aligned %dx%d frames in four replacement atlases" % [count,48*density,48*density])
	quit()

func stamp_part(result: Image, origin: Vector2i, layer: Image, center: Vector2i, panels: Array, shoulder_only: bool, lying: bool) -> void:
	var points: Array[PackedVector2Array] = [PackedVector2Array(),PackedVector2Array()]
	var bounds := layer.get_used_rect()
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			if layer.get_pixel(x,y).a == 0.0:
				continue
			var side := 0
			if panels.size() > 1:
				side = int(y >= center.y) if lying else int(x >= center.x)
			points[side].append(Vector2(x,y))
	for side in panels.size():
		if points[side].is_empty():
			continue
		var min_point := points[side][0]
		var max_point := min_point
		for point in points[side]:
			min_point = min_point.min(point)
			max_point = max_point.max(point)
		var target_size := max_point - min_point + Vector2.ONE
		var source: Rect2i = panels[side]
		if shoulder_only:
			source.size.y = mini(source.size.y,70)
		for point in points[side]:
			var original := layer.get_pixelv(Vector2i(point))
			var luminance := original.get_luminance()
			var weight := 0.84 if luminance > 0.12 else 0.30
			var shading := 0.82 + luminance * 0.34
			for y in density:
				for x in density:
					# Sample the turntable separately for each pixel in the new grid.
					var subpixel := Vector2(x+0.5,y+0.5) / density
					var uv := (point-min_point+subpixel)/target_size
					if lying:
						uv = Vector2(uv.y,1.0-uv.x)
					var art := sample_panel(source,uv,original)
					var color := original.lerp(Color(minf(art.r*shading,1.0),minf(art.g*shading,1.0),minf(art.b*shading,1.0),original.a),weight)
					color.a = original.a
					result.set_pixelv((origin+Vector2i(point))*density+Vector2i(x,y),color)

func sample_panel(rect: Rect2i, uv: Vector2, fallback: Color) -> Color:
	var point := rect.position + Vector2i(uv*Vector2(rect.size))
	var color := reference.get_pixelv(point)
	if color.a > 0.8:
		return color
	for radius in [4,8,12,16,24]:
		for step in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN,Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]:
			var candidate: Vector2i = point + step * radius
			if rect.has_point(candidate):
				color = reference.get_pixelv(candidate)
				if color.a > 0.8:
					return color
	return fallback
