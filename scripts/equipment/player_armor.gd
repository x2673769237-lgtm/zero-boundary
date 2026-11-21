extends Node
## Per-player appearance inventory. Animation clocks and combat state remain owned elsewhere.
signal armor_changed(armor_id: String)
signal armor_parts_changed
const BLUEPRINTS := [preload("res://resources/armor/scout_armor.tres"), preload("res://resources/armor/urban_armor.tres")]
const VANGUARD_PATH := "res://resources/armor/vanguard_armor.tres"
const VANGUARD_ID := "vanguard"
const PART := preload("res://scripts/equipment/armor_part.gd")
const LAYERS := preload("res://scripts/equipment/armor_part_layers.gd")
var actor: CharacterBody2D
var animation: Node2D
var pose: Node2D
var _base_frames: SpriteFrames
var _appearances: Dictionary = {}
var _frame_cache: Dictionary = {}
var _armor_id := ""
var _part_catalog: Dictionary = {}
var _part_overrides: Dictionary = {}
var _tryout_previous: Dictionary = {}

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
	if ResourceLoader.exists(VANGUARD_PATH):
		register_armor(load(VANGUARD_PATH))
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
	return _can_equip() and _apply_armor(id)

func has_vanguard_tryout() -> bool:
	return _appearances.has(VANGUARD_ID)

func is_vanguard_tryout_active() -> bool:
	return not _tryout_previous.is_empty()

func toggle_vanguard_tryout() -> bool:
	if not _can_equip() or not has_vanguard_tryout():
		return false
	if is_vanguard_tryout_active():
		return _apply_armor(_tryout_previous.id, _tryout_previous.parts)
	if _armor_id == VANGUARD_ID and _part_overrides.is_empty():
		return false
	var previous := {"id": _armor_id, "parts": _part_overrides.duplicate()}
	return _apply_armor(VANGUARD_ID, {}, previous)

func _can_equip() -> bool:
	return is_inside_tree() and not get_tree().paused and is_instance_valid(actor) and actor.is_alive() and is_instance_valid(pose) and not actor.weapon.state.disabled and not actor.weapon._terminal

func register_armor_part(part: Resource) -> bool:
	if not part is PART or not part.is_valid() or _part_catalog.has(part.part_id):
		return false
	var owned := part.duplicate() as Resource
	owned.shoulder_regions = part.shoulder_regions.duplicate()
	_part_catalog[owned.part_id] = owned
	return true

func equip_part(part_id: String) -> bool:
	var part: Resource = _part_catalog.get(part_id)
	return _can_equip() and part != null and _set_part(part.slot, part)

func equip_armor_part(slot: String, armor_id: String) -> bool:
	if not _can_equip() or not LAYERS.SLOTS.has(slot) or not _appearances.has(armor_id):
		return false
	if armor_id == _armor_id:
		return clear_armor_part(slot)
	return _set_part(slot, _appearances[armor_id])

func clear_armor_part(slot: String) -> bool:
	if not _can_equip() or not LAYERS.SLOTS.has(slot):
		return false
	return _set_part(slot, null)

func get_armor_part_id(slot: String) -> String:
	if not LAYERS.SLOTS.has(slot):
		return ""
	var part: Resource = _part_overrides.get(slot)
	if part == null:
		return _armor_id
	return part.part_id if part is PART else part.armor_id

func _set_part(slot: String, part: Resource) -> bool:
	if _part_overrides.get(slot) == part:
		return true
	var next := _part_overrides.duplicate()
	if part == null:
		next.erase(slot)
	else:
		next[slot] = part
	var appearance := get_appearance()
	var base_frames: SpriteFrames = _frame_cache.get(_armor_id)
	if base_frames == null or not _apply_loadout_visual(appearance, base_frames, next):
		return false
	_part_overrides = next
	armor_parts_changed.emit()
	return true

func _apply_loadout_visual(appearance: Resource, base_frames: SpriteFrames, parts: Dictionary) -> bool:
	if parts.is_empty():
		return _apply_visual(appearance, base_frames)
	for part: Resource in parts.values():
		if part == null or not part.is_valid():
			return false
	var frames := _make_frames(appearance, parts)
	if frames == null:
		return false
	var lower_parts := parts.duplicate()
	lower_parts.erase("head")
	lower_parts.erase("arms")
	var lower_frames: SpriteFrames = base_frames if lower_parts.is_empty() else _make_frames(appearance, lower_parts)
	if lower_frames == null:
		return false
	var aim := LAYERS.compose(appearance.get_torso_image(), _part_images(parts, "aim", null), "aim")
	return aim != null and _apply_visual(appearance, frames, aim, parts.get("arms"), lower_frames)

func _part_images(parts: Dictionary, atlas_key: String, original: Texture2D) -> Dictionary:
	var images := {}
	for slot in parts:
		if atlas_key == "aim" and slot == "legs":
			continue
		var part: Resource = parts[slot]
		var image: Image
		var isolated := part is PART
		if isolated:
			image = part.get_texture(atlas_key).get_image()
		elif atlas_key == "aim":
			image = part.get_torso_image()
		else:
			var texture: Texture2D = part.get_atlas_override(original.resource_path)
			image = part.remap_image((texture if texture != null else original).get_image())
		images[slot] = {"image": image, "replace": isolated}
	return images

func _make_frames(appearance: Resource, parts: Dictionary = {}) -> SpriteFrames:
	if parts.is_empty() and appearance.palette_from.is_empty() and not appearance.has_atlas_overrides():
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
				if not parts.is_empty():
					var atlas_key := original.atlas.resource_path.get_file().get_basename()
					image = LAYERS.compose(image, _part_images(parts, atlas_key, original.atlas), atlas_key)
				if image == null:
					return null
				atlases[atlas_id] = ImageTexture.create_from_image(image)
			var frame := original.duplicate() as AtlasTexture
			frame.atlas = atlases[atlas_id]
			result.add_frame(clip, frame, _base_frames.get_frame_duration(clip,index))
	return result

func _apply_armor(id: String, parts: Dictionary = {}, tryout_previous: Dictionary = {}) -> bool:
	if not _appearances.has(id) or not is_instance_valid(animation) or not is_instance_valid(animation.sprite) or not is_instance_valid(pose):
		return false
	var appearance: Resource = _appearances[id]
	if not appearance.is_valid():
		return false
	if _armor_id == id and _part_overrides == parts:
		_tryout_previous = tryout_previous
		return true
	var frames: SpriteFrames = _frame_cache.get(id)
	if frames == null:
		frames = _make_frames(appearance)
	if frames == null or not _apply_loadout_visual(appearance, frames, parts):
		return false
	_frame_cache[id] = frames
	_armor_id = id
	var parts_changed := _part_overrides != parts
	_part_overrides = parts
	_tryout_previous = tryout_previous
	armor_changed.emit(_armor_id)
	if parts_changed:
		armor_parts_changed.emit()
	return true

func _apply_visual(appearance: Resource, frames: SpriteFrames, aim: Image = null, arms: Resource = null, lower: SpriteFrames = null) -> bool:
	var sprite: AnimatedSprite2D = animation.sprite
	var previous_frames := sprite.sprite_frames
	var clip := sprite.animation
	var frame := sprite.frame
	var progress := sprite.frame_progress
	sprite.sprite_frames = frames
	sprite.animation = clip
	sprite.set_frame_and_progress(frame,progress)
	# Mixed slots retain their existing 48px composition and detail shader. A full
	# native set can only be shown when all visible parts come from that set.
	if not pose.set_armor_appearance(appearance, aim, arms, lower, aim == null and arms == null and lower == null):
		sprite.sprite_frames = previous_frames
		sprite.animation = clip
		sprite.set_frame_and_progress(frame,progress)
		return false
	return true

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var code: Key = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if code == KEY_5:
		if toggle_vanguard_tryout():
			get_viewport().set_input_as_handled()
		return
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
