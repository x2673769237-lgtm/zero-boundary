extends SceneTree

const DENSITY := 3
const OUTPUT := "res://art/weapons/detail"
const WEAPONS := [
	{"id":"ar08", "base":"res://art/weapons/ar08-rift-rifle.png", "source":"res://art/weapons/source/ar08-rift-source.png", "box":Rect2i(4,4,24,9), "glow":Rect2i(16,6,3,2)},
	{"id":"k9", "base":"res://art/weapons/k9-pulse-pistol.png", "source":"res://art/weapons/source/k9-source.png", "box":Rect2i(8,3,20,10), "glow":Rect2i(19,7,7,1)}
]

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT)) != OK:
		quit(1)
		return
	for weapon in WEAPONS:
		if not bake(weapon):
			quit(1)
			return
	quit()

func bake(weapon: Dictionary) -> bool:
	var base := Image.load_from_file(ProjectSettings.globalize_path(weapon.base))
	var source := Image.load_from_file(ProjectSettings.globalize_path(weapon.source))
	if base == null or source == null or source.get_used_rect().size == Vector2i.ZERO:
		push_error("Cannot load weapon art for " + weapon.id)
		return false
	var original := base.get_size()
	var used := source.get_used_rect()
	var box: Rect2i = weapon.box
	var output := Image.create(original.x*DENSITY,original.y*DENSITY,false,Image.FORMAT_RGBA8)
	for y in original.y:
		for x in original.x:
			var point := Vector2i(x,y)
			var pixel := base.get_pixelv(point)
			if pixel.a == 0.0:
				continue
			for sy in DENSITY:
				for sx in DENSITY:
					var uv := (Vector2(point-box.position)+Vector2(sx+0.5,sy+0.5)/DENSITY)/Vector2(box.size)
					var sample_point := used.position + Vector2i(uv.clamp(Vector2.ZERO,Vector2(0.999,0.999))*Vector2(used.size))
					var sample := source.get_pixelv(sample_point)
					var color := pixel
					if sample.a >= 0.5:
						color = pixel.lerp(sample,0.86)
					if weapon.glow.has_point(point):
						# Keep the existing state lamp in its calibrated location.
						color = pixel.lerp(color,0.32)
					elif color.g - color.r > 0.15 and color.b - color.r > 0.10:
						# The state lamp is the only saturated energy indicator.
						var value := color.get_luminance()
						color = Color(value*0.56,value*0.67,value*0.75)
					color.a = pixel.a
					output.set_pixelv(point*DENSITY+Vector2i(sx,sy),color)
	var path := ProjectSettings.globalize_path(OUTPUT.path_join(weapon.id+".png"))
	if FileAccess.file_exists(path) and "--replace" not in OS.get_cmdline_user_args():
		var existing := Image.load_from_file(path)
		if existing == null or existing.get_data() != output.get_data():
			push_error("Refusing to overwrite different artwork: " + path)
			return false
	elif output.save_png(path) != OK:
		return false
	print("WEAPON DETAIL BAKE: %s %dx%d" % [weapon.id,output.get_width(),output.get_height()])
	return true
