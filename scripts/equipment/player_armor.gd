extends Node
## Per-player appearance inventory. Animation clocks and combat state remain owned elsewhere.
signal armor_changed(armor_id: String)
const BLUEPRINTS := [preload("res://resources/armor/scout_armor.tres"), preload("res://resources/armor/urban_armor.tres")]
var actor: CharacterBody2D
var animation: Node2D
var pose: Node2D
var _base_frames: SpriteFrames
var _appearances: Dictionary = {}
var _frame_cache: Dictionary = {}
var _armor_id := ""

func configure(owner_actor: CharacterBody2D, player_animation: Node2D, hold_pose: Node2D) -> bool:
	if not is_instance_valid(owner_actor) or not is_instance_valid(player_animation) or not is_instance_valid(hold_pose) or not hold_pose.has_method("set_armor_appearance"):
		return false
	actor = owner_actor
	animation = player_animation
	pose = hold_pose
	_base_frames = animation.sprite.sprite_frames
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for blueprint: Resource in BLUEPRINTS:
		if not register_armor(blueprint):
			return false
	return _apply_armor("scout")

func register_armor(appearance: Resource) -> bool:
	if appearance == null or not appearance.has_method("is_valid") or not appearance.is_valid() or _appearances.has(appearance.armor_id):
		return false
	var owned := appearance.duplicate() as Resource
	# Packed arrays are shared by Resource.duplicate(); each wearer owns tuning.
	owned.palette_from = appearance.palette_from.duplicate()
	owned.palette_to = appearance.palette_to.duplicate()
	owned.shoulder_regions = appearance.shoulder_regions.duplicate()
	_appearances[owned.armor_id] = owned
	return true

func get_armor_id() -> String:
	return _armor_id

func get_appearance() -> Resource:
	return _appearances.get(_armor_id)

func get_display_name() -> String:
	var appearance := get_appearance()
	return appearance.display_name if appearance != null else ""

func list_armor_ids() -> Array:
	return _appearances.keys()

func equip_armor(id: String) -> bool:
	if not is_inside_tree() or get_tree().paused or not is_instance_valid(actor) or not actor.is_alive() or not is_instance_valid(pose) or actor.weapon.state.disabled or actor.weapon._terminal:
		return false
	return _apply_armor(id)

func _make_frames(appearance: Resource) -> SpriteFrames:
	if appearance.palette_from.is_empty() and not appearance.has_atlas_overrides():
		return _base_frames
	var result := SpriteFrames.new()
	result.remove_animation("default")
	var atlases := {}
	for clip in _base_frames.get_animation_names():
		result.add_animation(clip)
		result.set_animation_speed(clip, _base_frames.get_animation_speed(clip))
		result.set_animation_loop(clip, _base_frames.get_animation_loop(clip))
		for index in _base_frames.get_frame_count(clip):
			var original := _base_frames.get_frame_texture(clip,index) as AtlasTexture
			if original == null or original.atlas == null:
				return null
			var atlas_id := original.atlas.get_instance_id()
			if not atlases.has(atlas_id):
				var source: Texture2D = appearance.get_atlas_override(original.atlas.resource_path)
				if source == null:
					source = original.atlas
				var image: Image = appearance.remap_image(source.get_image())
				if image == null:
					return null
				atlases[atlas_id] = ImageTexture.create_from_image(image)
			var frame := original.duplicate() as AtlasTexture
			frame.atlas = atlases[atlas_id]
			result.add_frame(clip, frame, _base_frames.get_frame_duration(clip,index))
	return result

func _apply_armor(id: String) -> bool:
	if not _appearances.has(id) or not is_instance_valid(animation) or not is_instance_valid(animation.sprite) or not is_instance_valid(pose):
		return false
	var appearance: Resource = _appearances[id]
	if not appearance.is_valid():
		return false
	if _armor_id == id:
		return true
	var frames: SpriteFrames = _frame_cache.get(id)
	if frames == null:
		frames = _make_frames(appearance)
	if frames == null:
		return false
	var sprite: AnimatedSprite2D = animation.sprite
	var previous_frames := sprite.sprite_frames
	var clip := sprite.animation
	var frame := sprite.frame
	var progress := sprite.frame_progress
	sprite.sprite_frames = frames
	sprite.animation = clip
	sprite.set_frame_and_progress(frame,progress)
	if not pose.set_armor_appearance(appearance):
		sprite.sprite_frames = previous_frames
		sprite.animation = clip
		sprite.set_frame_and_progress(frame,progress)
		return false
	_frame_cache[id] = frames
	_armor_id = id
	armor_changed.emit(_armor_id)
	return true

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var code: Key = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if code != KEY_4:
		return
	var ids := list_armor_ids()
	if ids.is_empty():
		return
	var index := ids.find(_armor_id)
	if equip_armor(ids[(index+1)%ids.size()]):
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if is_instance_valid(animation) and is_instance_valid(animation.sprite) and _base_frames != null:
		var sprite: AnimatedSprite2D = animation.sprite
		var clip := sprite.animation
		var frame := sprite.frame
		var progress := sprite.frame_progress
		sprite.sprite_frames = _base_frames
		sprite.animation = clip
		sprite.set_frame_and_progress(frame,progress)
		if is_instance_valid(pose) and _appearances.has("scout"):
			pose.set_armor_appearance(_appearances.scout)
	_frame_cache.clear()
