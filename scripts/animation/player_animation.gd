class_name PlayerAnimation
extends Node2D
## Visual-only deterministic sprite player. Call set_motion each tick and play_action for impulses.
const MANIFEST := "res://art/protagonist/animations/manifest.json"
const FACES := ["south", "north", "west", "east"]
const PRIORITY := {"idle": 0, "walk": 0, "shoot": 1, "reload": 2, "dash": 3, "hit": 4, "death": 5}
var sprite: AnimatedSprite2D
var _definitions: Dictionary = {}
var _state := "idle"
var _face := "south"
var _motion := Vector2.ZERO
var _time := 0.0
var _locomotion_time := 0.0
var _locomotion_face := "south"
var _configured := false

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not _configured:
		configure_from_manifest()

func configure_from_manifest(path: String = MANIFEST) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		return false
	var data = parser.data
	if not data is Dictionary or data.get("schema_version") != 1 or data.get("frame_size") != [48.0, 48.0] or data.get("anchor") != [24.0, 36.0] or data.get("directions") != FACES:
		return false
	if not data.get("states") is Dictionary or not data.get("atlases") is Dictionary:
		return false
	var definitions: Dictionary = data.states
	var atlases: Dictionary = data.get("atlases", {})
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for state in PRIORITY:
		if not definitions.has(state) or not definitions[state] is Dictionary:
			return false
		var entry: Dictionary = definitions[state]
		if not (entry.get("fps") is float or entry.get("fps") is int) or not entry.get("columns", null) is Array or not entry.get("loop", null) is bool or not entry.get("atlas", null) is String:
			return false
		var fps: float = entry.fps
		var columns = entry.get("columns", [])
		if not is_finite(fps) or fps <= 0 or columns.is_empty():
			return false
		if not atlases.get(entry.atlas, null) is String:
			return false
		if entry.has("shared_direction") and not entry.shared_direction is bool:
			return false
		if entry.has("row") and (not (entry.row is int or entry.row is float) or not is_finite(float(entry.row)) or float(entry.row) != floorf(float(entry.row)) or float(entry.row) < 0):
			return false
		for column in columns:
			if not (column is int or column is float) or not is_finite(float(column)) or float(column) < 0 or float(column) != floorf(float(column)):
				return false
		var atlas_path: String = atlases.get(entry.get("atlas", ""), "")
		if not ResourceLoader.exists(atlas_path):
			return false
		var texture = load(atlas_path)
		if not texture is Texture2D:
			return false
		for row in FACES.size():
			var name: String = state + "_" + FACES[row]
			frames.add_animation(name)
			frames.set_animation_speed(name, fps)
			frames.set_animation_loop(name, entry.get("loop", false))
			var atlas_row := int(entry.get("row", 0)) if entry.get("shared_direction", false) else row
			for column in columns:
				var region := Rect2(int(column) * 48, atlas_row * 48, 48, 48)
				if not Rect2(Vector2.ZERO, texture.get_size()).encloses(region):
					return false
				var frame := AtlasTexture.new()
				frame.atlas = texture
				frame.region = region
				frames.add_frame(name, frame)
	if not is_instance_valid(sprite):
		sprite = AnimatedSprite2D.new()
		sprite.name = "Body"
		sprite.centered = false
		sprite.offset = Vector2(-24, -36)
		add_child(sprite)
	sprite.sprite_frames = frames
	sprite.stop()
	_definitions = definitions
	_configured = true
	reset_animation()
	return true

func _process(delta: float) -> void:
	advance(delta)

func set_motion(motion: Vector2) -> void:
	if not _configured or not motion.is_finite() or _state == "death":
		return
	_motion = motion
	if absf(motion.x) > absf(motion.y):
		_face = "east" if motion.x > 0 else "west"
		_locomotion_face = _face
	elif absf(motion.y) > absf(motion.x):
		_face = "south" if motion.y > 0 else "north"
		_locomotion_face = _face
	if PRIORITY[_state] == 0:
		var next := "idle" if motion.is_zero_approx() else "walk"
		if next != _state:
			_state = next
			_time = 0.0
	_sync_frame()

func play_action(state: String, face: String = "south", force: bool = false) -> bool:
	if not _configured or not PRIORITY.has(state) or not FACES.has(face):
		return false
	if _state == "death" or PRIORITY[state] < PRIORITY[_state]:
		return false
	if state == _state and not force:
		_face = face
		_sync_frame()
		return true
	_state = state
	_face = face
	_time = 0.0
	_sync_frame()
	return true

func advance(delta: float) -> void:
	if not _configured or not is_finite(delta) or delta < 0:
		return
	if is_locomoting():
		var walk: Dictionary = _definitions.walk
		var walk_duration := float(walk.columns.size()) / float(walk.fps)
		if walk.loop:
			_locomotion_time = fposmod(_locomotion_time + fposmod(delta, walk_duration), walk_duration)
		else:
			_locomotion_time = minf(_locomotion_time + minf(delta, walk_duration), walk_duration)
	var entry: Dictionary = _definitions[_state]
	var duration := float(entry.columns.size()) / float(entry.fps)
	# Reduce loop deltas before addition to avoid overflow from large finite inputs.
	if entry.loop:
		_time = fposmod(_time + fposmod(delta, duration), duration)
	else:
		_time = minf(_time + minf(delta, duration), duration)
		if _time >= duration and _state != "death":
			_state = "idle" if _motion.is_zero_approx() else "walk"
			_time = 0.0
	_sync_frame()

func _sync_frame() -> void:
	if not _configured:
		return
	var name := _state + "_" + _face
	sprite.animation = name
	var fps := float(_definitions[_state].fps)
	var count := sprite.sprite_frames.get_frame_count(name)
	sprite.set_frame_and_progress(mini(int(_time * fps), count - 1), fposmod(_time * fps, 1.0))

func reset_animation() -> void:
	_state = "idle"
	_face = "south"
	_motion = Vector2.ZERO
	_time = 0.0
	_locomotion_time = 0.0
	_locomotion_face = "south"
	_sync_frame()

func get_state() -> String:
	return _state

## Bind a non-looping pose to an external authoritative clock (e.g. reload).
func seek_normalized(progress: float) -> void:
	if not _configured or not is_finite(progress):
		return
	var entry: Dictionary = _definitions[_state]
	_time = clampf(progress, 0.0, 1.0) * float(entry.columns.size()) / float(entry.fps)
	_sync_frame()

## Cancel transient visuals without unlocking death or changing facing.
func settle_motion() -> void:
	if not _configured or _state == "death":
		return
	_state = "idle" if _motion.is_zero_approx() else "walk"
	_time = 0.0
	_sync_frame()

func get_facing() -> String:
	return _face

func get_phase() -> float:
	return _time

## Lower-body sampling follows actual movement, independently of upper-body actions.
func is_locomoting() -> bool:
	return _configured and _state != "death" and not _motion.is_zero_approx()

## Seconds within the configured walk cycle; idle and death preserve the last phase.
func get_locomotion_phase() -> float:
	return _locomotion_time

func get_locomotion_frame() -> int:
	if not _configured or not is_instance_valid(sprite):
		return 0
	if _state == "death":
		return sprite.frame
	if not is_locomoting():
		return 0
	return mini(int(_locomotion_time * float(_definitions.walk.fps)), _definitions.walk.columns.size() - 1)

func get_locomotion_texture(frames: SpriteFrames = null) -> AtlasTexture:
	if not _configured or not is_instance_valid(sprite):
		return null
	var name: String = str(sprite.animation) if _state == "death" else ("walk" if is_locomoting() else "idle") + "_" + _locomotion_face
	var source := frames if frames != null else sprite.sprite_frames
	return source.get_frame_texture(name, get_locomotion_frame()) as AtlasTexture


func is_configured() -> bool:
	return _configured
