extends SceneTree
## Extract native, transparent component atlases on the original frame grid.
const LAYERS := preload("res://scripts/equipment/armor_part_layers.gd")
const SOURCES := {
	"walk": "res://art/protagonist/animations/walk.png",
	"actions": "res://art/protagonist/animations/actions.png",
	"death": "res://art/protagonist/animations/death.png",
	"aim": "res://art/protagonist/holding/torso.png"
}
const DESTINATION := "res://art/protagonist/parts/scout"

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var saved := 0
	for atlas_key in SOURCES:
		var source: Texture2D = load(SOURCES[atlas_key])
		var image := source.get_image()
		var layers := LAYERS.split(image, atlas_key)
		if layers.size() != 4:
			push_error("Cannot split " + atlas_key)
			quit(1)
			return
		var combined := Image.create(image.get_width(),image.get_height(),false,Image.FORMAT_RGBA8)
		var bounds := Rect2i(Vector2i.ZERO,image.get_size())
		for slot in LAYERS.SLOTS:
			combined.blend_rect(layers[slot], bounds, Vector2i.ZERO)
		for y in image.get_height():
			for x in image.get_width():
				var expected := image.get_pixel(x,y)
				var actual := combined.get_pixel(x,y)
				if expected != actual and (expected.a != 0.0 or actual.a != 0.0):
					push_error("Layer mismatch in %s at %s" % [atlas_key,Vector2i(x,y)])
					quit(1)
					return
		for slot in LAYERS.SLOTS:
			if atlas_key == "aim" and slot == "legs":
				continue
			var directory := ProjectSettings.globalize_path(DESTINATION.path_join(slot))
			if DirAccess.make_dir_recursive_absolute(directory) != OK:
				quit(1)
				return
			var path := directory.path_join(atlas_key + ".png")
			if FileAccess.file_exists(path):
				var existing := Image.load_from_file(path)
				if existing == null or existing.get_data() != layers[slot].get_data():
					push_error("Existing artwork differs: " + path)
					quit(1)
					return
			elif layers[slot].save_png(path) != OK:
				push_error("Cannot save " + path)
				quit(1)
				return
			saved += 1
	print("ARMOR PART ATLASES: %d verified, four original atlases reconstructed at every visible pixel" % saved)
	quit()
