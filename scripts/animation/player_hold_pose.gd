extends Node2D
## Firearms compose aiming arms; held items use the untouched authored full-body frame.
const TORSO := "res://art/protagonist/holding/torso.png"
const HAND_SOCKETS := "res://resources/animation/original_hand_sockets.json"
const FACES := ["south", "north", "west", "east"]
const OVERLAY := preload("res://scripts/animation/weapon_hand_overlay.gd")
const OFFSET := Vector2(-24, -36)
const SHOULDER_REGIONS := [Rect2i(14,18,6,7), Rect2i(28,18,6,7), Rect2i(14,18,6,7), Rect2i(28,18,6,7), Rect2i(16,19,4,5), Rect2i(24,18,8,7), Rect2i(16,18,8,7), Rect2i(28,19,4,5)]
var torso_path := TORSO
var hand_sockets_path := HAND_SOCKETS
var _hand_sockets: Dictionary = {}
var actor: CharacterBody2D
var animation: Node2D
var weapon: Node2D
var body: Sprite2D
var hand_overlay: Node2D
var _torso: Image
var _image: Image
var _texture: ImageTexture
var _sources: Dictionary = {}
var _hands: Dictionary = {}
var _key := ""
var _original_color := Color.WHITE
var _holding := false
var _upper_face := "south"
var _arms: Dictionary = {}
var _arm_appearance: Resource
var _gun_lower_frames: SpriteFrames
var _armor_revision := 0
var _display_scale := 1.0
var _detail_sources: Dictionary = {}
var _detail_image: Image
var _detail_texture: ImageTexture
var _detail_key := ""
var _native_material_active := false
var _fallback_material: Material
const DETAIL_SCALE := 3

func configure(owner_actor: CharacterBody2D, player_animation: Node2D, equipped: Node2D) -> bool:
	actor = owner_actor
	animation = player_animation
	weapon = equipped
	_original_color = animation.sprite.self_modulate
	if not weapon.has_method("get_grip_points"):
		return false
	if not ResourceLoader.exists(torso_path):
		return false
	var texture := load(torso_path) as Texture2D
	if texture == null:
		return false
	_torso = texture.get_image()
	if _torso == null or _torso.get_size() != Vector2i(192, 48):
		_torso = null
		return false
	_torso.convert(Image.FORMAT_RGBA8)
	_load_hand_sockets()
	_image = Image.create(48, 48, false, Image.FORMAT_RGBA8)
	_texture = ImageTexture.create_from_image(_image)
	body = Sprite2D.new()
	body.name = "ComposedBody"
	body.texture = _texture
	body.centered = false
	body.offset = OFFSET
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(body)
	hand_overlay = OVERLAY.new()
	hand_overlay.name = "HoldingHandOverlay"
	hand_overlay.pose = self
	weapon.add_child(hand_overlay)
	update_pose()
	return true

func is_holding() -> bool:
	return _holding

func get_upper_facing() -> String:
	return _upper_face

func get_hand_positions() -> Dictionary:
	var positions := _hands.duplicate()
	for side in positions:
		positions[side] *= _display_scale
	return positions

func get_arm_points() -> Dictionary:
	var points := _arms.duplicate(true)
	for arm in points.values():
		for point in arm:
			arm[point] *= _display_scale
	return points

func get_display_scale() -> float:
	return _display_scale

func set_display_scale(value: float) -> void:
	_display_scale = value
	_sync_display_surface()
	update_pose()

func get_display_raster_scale() -> int:
	return DETAIL_SCALE if not _detail_sources.is_empty() else 1

func get_detail_image() -> Image:
	return _detail_image if not _detail_sources.is_empty() and is_instance_valid(body) and body.visible else null

func _sync_display_surface() -> void:
	if not is_instance_valid(body):
		return
	var native := not _detail_sources.is_empty()
	if native:
		if not _native_material_active:
			_fallback_material = body.material
			_native_material_active = true
		body.material = null
		body.texture = _detail_texture
	else:
		if _native_material_active:
			body.material = _fallback_material
			_native_material_active = false
		body.texture = _texture
	var density := get_display_raster_scale()
	body.offset = OFFSET * density
	body.scale = Vector2.ONE * _display_scale / density

func get_composed_image() -> Image:
	return _image if _holding else null

func get_composition_key() -> String:
	return _key if _holding else ""

func set_armor_appearance(appearance: Resource, aim_override: Image = null, arms_override: Resource = null, lower_frames: SpriteFrames = null, use_detail: bool = true) -> bool:
	if not is_instance_valid(body) or not is_instance_valid(hand_overlay) or appearance == null or not appearance.has_method("is_valid") or not appearance.is_valid():
		return false
	var torso: Image = aim_override if aim_override != null else appearance.get_torso_image()
	if torso == null or torso.get_size() != Vector2i(192,48):
		return false
	var detail_sources: Dictionary = appearance.get_detail_images() if use_detail and appearance.has_method("get_detail_images") else {}
	for source: Image in detail_sources.values():
		if source == null:
			return false
	_detail_sources = detail_sources
	_detail_key = ""
	if not _detail_sources.is_empty() and _detail_image == null:
		_detail_image = Image.create(48 * DETAIL_SCALE,48 * DETAIL_SCALE,false,Image.FORMAT_RGBA8)
		_detail_texture = ImageTexture.create_from_image(_detail_image)
	_sync_display_surface()
	_arm_appearance = arms_override if arms_override != null else appearance
	_gun_lower_frames = lower_frames
	_armor_revision += 1
	_torso = torso
	_sources.clear()
	_key = ""
	update_pose()
	return true

func get_material_color(material_name: String) -> Color:
	var defaults := {"sleeve_outline": Color("101d28"), "sleeve_shadow": Color("354d61"), "sleeve_light": Color("526c7d"), "joint_color": Color("1b2d3c"), "glove_color": Color("718b94")}
	if is_instance_valid(_arm_appearance):
		return _arm_appearance.map_color(_arm_appearance.get(material_name))
	return defaults.get(material_name, Color.WHITE)

func get_shoulder_regions() -> Array:
	return _arm_appearance.shoulder_regions if is_instance_valid(_arm_appearance) else SHOULDER_REGIONS

func _armor_key() -> String:
	return str(_armor_revision)

func _load_hand_sockets() -> void:
	_hand_sockets.clear()
	if not FileAccess.file_exists(hand_sockets_path):
		return
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(hand_sockets_path)) != OK:
		return
	var data = parser.data
	if not data is Dictionary or data.get("schema_version") != 1 or data.get("frame_size") != [48.0, 48.0] or data.get("anchor") != [24.0, 36.0] or data.get("coordinate_space") != "source_frame_pixels" or not data.get("frames") is Dictionary:
		return
	for state: String in ["idle", "walk", "hit", "dash"]:
		for face: String in FACES:
			var clip := state + "_" + face
			var entries = data.frames.get(clip)
			if not entries is Array or entries.size() != (4 if state == "walk" else 1):
				return
			for entry in entries:
				if not entry is Dictionary:
					return
				for hand: String in ["primary", "support"]:
					var point = entry.get(hand)
					if not point is Array or point.size() != 2:
						return
					for coordinate in point:
						if not (coordinate is int or coordinate is float) or not is_finite(float(coordinate)) or coordinate != floorf(float(coordinate)) or coordinate < 0 or coordinate >= 48:
							return
	_hand_sockets = data.frames

func _frame_image(frame: AtlasTexture = null) -> Image:
	if frame == null:
		frame = animation.get_locomotion_texture() as AtlasTexture
	if frame == null or frame.atlas == null:
		return null
	var id := frame.atlas.get_instance_id()
	if not _sources.has(id):
		var source := frame.atlas.get_image()
		if source == null:
			return null
		source.convert(Image.FORMAT_RGBA8)
		_sources[id] = source
	return (_sources[id] as Image).get_region(Rect2i(frame.region))

func _detail_frame(frame: AtlasTexture) -> Image:
	if _detail_sources.is_empty() or frame == null or frame.atlas == null:
		return null
	var atlas_key := "death"
	match Vector2i(frame.atlas.get_size()):
		Vector2i(192,192): atlas_key = "walk"
		Vector2i(288,192): atlas_key = "actions"
	var region := Rect2i(Vector2i(frame.region.position) * DETAIL_SCALE,Vector2i(frame.region.size) * DETAIL_SCALE)
	return (_detail_sources[atlas_key] as Image).get_region(region)

func _upload_composite() -> void:
	_texture.update(_image)
	if not _detail_sources.is_empty():
		_detail_texture.update(_detail_image)

func _show_detail_death() -> void:
	var frame: AtlasTexture = animation.sprite.sprite_frames.get_frame_texture(animation.sprite.animation,animation.sprite.frame)
	var key := "death:%s:%s" % [frame.region,_armor_revision]
	if key != _detail_key:
		_detail_key = key
		_detail_image.copy_from(_detail_frame(frame))
		_detail_texture.update(_detail_image)
	body.visible = true
	animation.sprite.self_modulate.a = 0

func _original_item_sample() -> Dictionary:
	var sprite: AnimatedSprite2D = animation.sprite
	if animation.get_state() in ["hit", "dash"]:
		return {"frame": sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame) as AtlasTexture, "clip": str(sprite.animation), "index": sprite.frame, "face": animation.get_facing()}
	# A gun action may outlive an equipment switch; use its independent original locomotion.
	var frame: AtlasTexture = animation.get_locomotion_texture()
	var index: int = animation.get_locomotion_frame()
	var state := "walk" if animation.is_locomoting() else "idle"
	if frame != null:
		for face: String in FACES:
			var clip := state + "_" + face
			var candidate := sprite.sprite_frames.get_frame_texture(clip, index) as AtlasTexture
			if candidate != null and candidate.atlas == frame.atlas and candidate.region == frame.region:
				return {"frame": frame, "clip": clip, "index": index, "face": face}
	return {}

func _update_original_item_pose() -> void:
	var sample := _original_item_sample()
	if sample.is_empty() or not _hand_sockets.has(sample.clip) or sample.index >= _hand_sockets[sample.clip].size():
		_restore_sprite()
		return
	var original := _frame_image(sample.frame)
	if original == null:
		_restore_sprite()
		return
	var sockets: Dictionary = _hand_sockets[sample.clip][sample.index]
	var primary := Vector2(sockets.primary[0], sockets.primary[1])
	var support := Vector2(sockets.support[0], sockets.support[1])
	if original.get_pixelv(Vector2i(primary)).a <= 0.1 or original.get_pixelv(Vector2i(support)).a <= 0.1:
		_restore_sprite()
		return
	_hands = {"primary": primary + OFFSET, "support": support + OFFSET}
	_arms.clear()
	_upper_face = sample.face
	weapon.set_held_item_anchor(_hands.primary)
	weapon.show_behind_parent = _upper_face == "north"
	var next_key := "original:%s:%d:%s:%s" % [sample.clip, sample.index, sample.frame.atlas.get_instance_id(), sample.frame.region]
	if next_key != _key:
		_key = next_key
		_image.copy_from(original)
		if not _detail_sources.is_empty():
			_detail_image.copy_from(_detail_frame(sample.frame))
		_upload_composite()
	animation.sprite.self_modulate.a = 0
	hand_overlay.visible = false
	hand_overlay.queue_redraw()

func update_pose() -> void:
	if is_instance_valid(weapon):
		var direction := Vector2.RIGHT.rotated(weapon.rotation)
		_upper_face = ("east" if direction.x >= 0 else "west") if absf(direction.x) > absf(direction.y) else ("south" if direction.y >= 0 else "north")
		weapon.show_behind_parent = _upper_face == "north"
	if _torso == null or not is_instance_valid(animation) or not is_instance_valid(weapon):
		_restore_sprite()
		return
	_holding = animation.get_state() != "death"
	body.visible = _holding
	hand_overlay.visible = _holding
	if not _holding:
		_restore_sprite()
		if not _detail_sources.is_empty():
			_show_detail_death()
		return
	if weapon.get_grip_profile() == "one_handed":
		_update_original_item_pose()
		return
	var heading := Vector2.RIGHT.rotated(weapon.rotation)
	var profile: String = weapon.get_grip_profile()
	var grips: Dictionary = weapon.get_grip_points()
	var primary: Vector2 = actor.to_local(weapon.to_global(grips.primary)) / _display_scale
	var support: Vector2 = actor.to_local(weapon.to_global(grips.support)) / _display_scale
	var moving: bool = animation.is_locomoting()
	var leg_frame: int = animation.get_locomotion_frame()
	var leg_texture: AtlasTexture = animation.get_locomotion_texture(_gun_lower_frames)
	var bob := 1 if moving and leg_frame % 2 == 1 else 0
	var upper_shift := Vector2i((-heading * clampf(float(weapon.recoil) * 0.3, 0.0, 1.0)).round()) + Vector2i(0, bob)
	# Place the sleeves under the actual equipped shoulder plates. In profile
	# the near sleeve starts behind the grip and the far sleeve reaches ahead.
	var side_view := _upper_face in ["west", "east"]
	var row := FACES.find(_upper_face) * 2
	var shoulders := get_shoulder_regions()
	var near_index := 1 if _upper_face in ["west", "north"] else 0
	var near_plate: Rect2i = shoulders[row + near_index]
	var far_plate: Rect2i = shoulders[row + 1 - near_index]
	var dominant := Vector2(near_plate.get_center() + upper_shift) + OFFSET
	var other := Vector2(far_plate.get_center() + upper_shift) + OFFSET
	if weapon.state.reloading:
		var progress := clampf(1.0 - float(weapon.state.reload_remaining) / maxf(0.00001, weapon.state.reload_total), 0.0, 1.0)
		# Withdraw to the belt, visit magazine well, return to the exact support grip.
		var belt := Vector2(-7 if heading.x >= 0 else 7, -5)
		var magazine := primary + Vector2(0, 5)
		if progress < 0.35:
			support = support.lerp(belt, progress / 0.35)
		elif progress < 0.7:
			support = belt.lerp(magazine, (progress - 0.35) / 0.35)
		else:
			support = magazine.lerp(support, (progress - 0.7) / 0.3)
	_hands = {"primary": primary, "support": support}
	var elbow := dominant.lerp(primary, 0.33)
	var support_elbow := other.lerp(support, 0.36)
	if side_view:
		# Offset elbows vertically to expose the two forearms below the side of
		# the gun even when the cursor is slightly above shoulder height.
		elbow.y = maxf(dominant.y, elbow.y) + (5.5 if profile == "rifle" else 3.0)
		support_elbow.y = maxf(other.y, support_elbow.y) + (4.0 if profile == "rifle" else 2.0)
	else:
		elbow += Vector2(signf(dominant.x) * 1.5, 3.5)
		support_elbow += Vector2(signf(other.x) * 1.5, 3.0)
	_arms = {"primary": {"shoulder": dominant, "elbow": elbow, "hand": primary}, "support": {"shoulder": other, "elbow": support_elbow, "hand": support}}
	var next_key := "%s:%d:%s:%s:%s:%s:%s:%d:%s:%s:%s" % [animation.sprite.animation, animation.sprite.frame, _upper_face, profile, primary, support, support_elbow, bob, leg_texture.atlas.get_instance_id(), leg_texture.region, _armor_key()]
	if next_key != _key:
		_key = next_key
		_image.fill(Color.TRANSPARENT)
		if not _detail_sources.is_empty():
			_detail_image.fill(Color.TRANSPARENT)
		var legs := _frame_image(leg_texture)
		if legs != null:
			# Side gloves in the old atlas are deliberately excluded from the leg mask.
			_image.blit_rect(legs, Rect2i(17, 28, 15, 6), Vector2i(17, 28))
			_image.blit_rect(legs, Rect2i(0, 34, 48, 14), Vector2i(0, 34))
			if not _detail_sources.is_empty():
				var detail_legs := _detail_frame(leg_texture)
				_detail_image.blit_rect(detail_legs, Rect2i(51,84,45,18),Vector2i(51,84))
				_detail_image.blit_rect(detail_legs, Rect2i(0,102,144,42),Vector2i(0,102))
		# Sleeves start beneath the chest/shoulder armor. Forearms reach forward
		# over the vest, while back-facing arms are naturally hidden by the torso.
		_draw_upper_arms()
		if side_view or _upper_face == "north":
			_draw_forearm(_arms.support)
		if _upper_face == "north":
			_draw_forearm(_arms.primary)
		_image.blend_rect(_torso, Rect2i(FACES.find(_upper_face) * 48, 0, 48, 48), upper_shift)
		if not _detail_sources.is_empty():
			_detail_image.blend_rect(_detail_sources.aim,Rect2i(FACES.find(_upper_face)*144,0,144,144),upper_shift*DETAIL_SCALE)
		if _upper_face != "north":
			_draw_forearm(_arms.primary)
		if _upper_face == "south":
			_draw_forearm(_arms.support)
		_draw_shoulder_plates(upper_shift)
		_upload_composite()
	animation.sprite.self_modulate.a = 0
	hand_overlay.queue_redraw()

func _draw_upper_arms() -> void:
	for arm: Dictionary in _arms.values():
		# Tapered upper sleeve; one-pixel rim, distinct lit fabric and elbow seam.
		_tapered_segment(arm.shoulder, arm.elbow, 2, 1, get_material_color("sleeve_light"))
		_dot(arm.elbow, 1, get_material_color("joint_color"))

func _draw_forearm(arm: Dictionary) -> void:
	_tapered_segment(arm.elbow, arm.hand, 1, 1, get_material_color("sleeve_shadow"))
	var cuff: Vector2 = arm.hand.lerp(arm.elbow, 0.22)
	_dot(cuff, 1, get_material_color("joint_color"))
	_dot(arm.hand, 1, get_material_color("sleeve_outline"))
	_dot(arm.hand, 0, get_material_color("glove_color"))

func _tapered_segment(a: Vector2, b: Vector2, start_radius: int, end_radius: int, fabric: Color) -> void:
	var count := maxi(1, ceili(a.distance_to(b) * 2))
	var outline := get_material_color("sleeve_outline")
	for i in range(count+1):
		var weight := float(i)/count
		_dot(a.lerp(b,weight), roundi(lerpf(start_radius,end_radius,weight)), outline)
	for i in range(count+1):
		var weight := float(i)/count
		_dot(a.lerp(b,weight), maxi(0,roundi(lerpf(start_radius,end_radius,weight))-1), fabric)

func _draw_shoulder_plates(shift: Vector2i) -> void:
	var row := FACES.find(_upper_face)
	var regions := get_shoulder_regions()
	for side in 2:
		var region: Rect2i = regions[row*2+side]
		# Reuse current armor's authored pixels, not a hard-coded shoulder blob.
		_image.blend_rect(_torso, Rect2i(region.position+Vector2i(row*48,0),region.size), region.position+shift)
		if not _detail_sources.is_empty():
			_detail_image.blend_rect(_detail_sources.aim,Rect2i((region.position+Vector2i(row*48,0))*DETAIL_SCALE,region.size*DETAIL_SCALE),(region.position+shift)*DETAIL_SCALE)

func _dot(point: Vector2, radius: int, color: Color) -> void:
	var center := Vector2i((point - OFFSET).round())
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			if x >= 0 and x < 48 and y >= 0 and y < 48:
				_image.set_pixel(x, y, color)
				if not _detail_sources.is_empty():
					_detail_image.fill_rect(Rect2i(x*DETAIL_SCALE,y*DETAIL_SCALE,DETAIL_SCALE,DETAIL_SCALE),color)

func _restore_sprite() -> void:
	_holding = false
	_key = ""
	_hands.clear()
	_arms.clear()
	if is_instance_valid(body):
		body.visible = false
	if is_instance_valid(hand_overlay):
		hand_overlay.visible = false
	if is_instance_valid(weapon) and weapon.has_method("clear_held_item_anchor"):
		weapon.clear_held_item_anchor()
	if is_instance_valid(animation) and is_instance_valid(animation.sprite):
		animation.sprite.self_modulate = _original_color

func _exit_tree() -> void:
	_restore_sprite()
	if is_instance_valid(hand_overlay):
		hand_overlay.queue_free()
