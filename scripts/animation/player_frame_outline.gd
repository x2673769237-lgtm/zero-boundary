extends Node2D
## One-pixel outer alpha contour only; parent's original visibility owns occlusion.
var animation: Node2D
var _images: Dictionary = {}
var _contours: Dictionary = {}
var _last_key := ""

func get_outline_frame() -> AtlasTexture:
	if not is_instance_valid(animation) or not is_instance_valid(animation.sprite):
		return null
	var sprite: AnimatedSprite2D = animation.sprite
	return sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame) as AtlasTexture

func _key(frame: AtlasTexture) -> String:
	return str(frame.atlas.get_instance_id()) + ":" + str(frame.region)

func get_frame_outline_pixels() -> PackedVector2Array:
	var frame := get_outline_frame()
	if frame == null:
		return PackedVector2Array()
	var key := _key(frame)
	if _contours.has(key):
		return _contours[key]
	var atlas_id := frame.atlas.get_instance_id()
	if not _images.has(atlas_id):
		_images[atlas_id] = frame.atlas.get_image()
	var source: Image = _images[atlas_id]
	var pixels := PackedVector2Array()
	if source == null:
		return pixels
	var region := Rect2i(frame.region)
	for y in range(-1, region.size.y + 1):
		for x in range(-1, region.size.x + 1):
			var p := Vector2i(x, y)
			if _opaque(source, region, p):
				continue
			for offset in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if _opaque(source, region, p + offset):
					pixels.append(Vector2(p) + animation.sprite.offset)
					break
	_contours[key] = pixels
	return pixels

func _opaque(source: Image, region: Rect2i, p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < region.size.x and p.y < region.size.y and source.get_pixelv(region.position + p).a > 0.1

func _process(_delta: float) -> void:
	var frame := get_outline_frame()
	if frame != null and _key(frame) != _last_key:
		_last_key = _key(frame)
		queue_redraw()

func _draw() -> void:
	for pixel in get_frame_outline_pixels():
		draw_rect(Rect2(pixel, Vector2.ONE), Color("7bdfcf"))
