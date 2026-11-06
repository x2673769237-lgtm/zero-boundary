extends Node2D
## CPU composition only. Gameplay state, muzzle transforms and the locomotion clock are read-only.
const TORSO := "res://art/protagonist/holding/torso.png"
const OVERLAY := preload("res://scripts/animation/weapon_hand_overlay.gd")
const OFFSET := Vector2(-24, -36)
var torso_path := TORSO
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
var _free_arm_pixels: Dictionary = {}
var _record_free_arm := false
var _free_forearm_pixels: Dictionary = {}
var _record_forearm := false
var _blocked_prop_pixels: Dictionary = {}
var _prop_mask_key := ""
var _torso_shift := Vector2i.ZERO
var _torso_row := 0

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
	return _hands.duplicate()

func get_arm_points() -> Dictionary:
	return _arms.duplicate(true)

func get_free_arm_pixels() -> PackedVector2Array:
	return PackedVector2Array(_free_arm_pixels.keys())

func get_free_forearm_pixels() -> PackedVector2Array:
	return PackedVector2Array(_free_forearm_pixels.keys())

func get_composed_image() -> Image:
	return _image if _holding else null

func get_composition_key() -> String:
	return _key if _holding else ""

func _frame_image() -> Image:
	var frame := animation.get_locomotion_texture() as AtlasTexture
	if frame == null:
		return null
	var id := frame.atlas.get_instance_id()
	if not _sources.has(id):
		_sources[id] = frame.atlas.get_image()
	var source: Image = _sources[id]
	return source.get_region(Rect2i(frame.region)) if source != null else null

func update_pose() -> void:
	if _torso == null or not is_instance_valid(animation) or not is_instance_valid(weapon):
		_restore_sprite()
		return
	_holding = animation.get_state() != "death"
	body.visible = _holding
	hand_overlay.visible = _holding
	if not _holding:
		_restore_sprite()
		_hands.clear()
		_arms.clear()
		_free_arm_pixels.clear()
		_free_forearm_pixels.clear()
		return
	var heading := Vector2.RIGHT.rotated(weapon.rotation)
	_upper_face = ("east" if heading.x >= 0 else "west") if absf(heading.x) > absf(heading.y) else ("south" if heading.y >= 0 else "north")
	var profile: String = weapon.get_grip_profile()
	var grips: Dictionary = weapon.get_grip_points()
	var primary: Vector2 = actor.to_local(weapon.to_global(grips.primary))
	var support: Vector2 = actor.to_local(weapon.to_global(grips.support))
	var phase: float = animation.get_locomotion_phase()
	var moving: bool = animation.is_locomoting()
	var leg_frame: int = animation.get_locomotion_frame()
	var leg_texture: AtlasTexture = animation.get_locomotion_texture()
	var bob := 1 if moving and leg_frame % 2 == 1 else 0
	var upper_shift := Vector2i((-heading * clampf(float(weapon.recoil) * 0.3, 0.0, 1.0)).round()) + Vector2i(0, bob)
	var swing := sin(phase * 14.0) * 2.0 if moving else 0.0
	_torso_shift = upper_shift
	_torso_row = ["south", "north", "west", "east"].find(_upper_face)
	var shoulder_span := 4.0 if _upper_face in ["west", "east"] else 7.0
	var dominant := Vector2(-shoulder_span if _upper_face == "west" else shoulder_span, -17) + Vector2(upper_shift)
	var other := Vector2(shoulder_span if _upper_face == "west" else -shoulder_span, -17) + Vector2(upper_shift)
	var free_elbow := Vector2.ZERO
	if profile == "one_handed":
		# The torso owns shoulder identity. Heading.x changes sign within north/
		# south facings, so it must never select or flip the free shoulder.
		_cache_prop_clearance()
		# Start beneath the existing shoulder armor, rather than painting a
		# five-pixel cap outside it. A relaxed sleeve is three pixels wide.
		other.x -= signf(other.x) * 3.0
		var free_arm := _free_arm_pose(other, swing)
		free_elbow = free_arm.elbow
		support = free_arm.hand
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
	var elbow := dominant.lerp(primary, 0.55) + Vector2(0, 4 if profile == "rifle" else (1 if profile == "pistol" else 3))
	var support_elbow := free_elbow if profile == "one_handed" else other.lerp(support, 0.5) + Vector2(0, 4 if profile == "rifle" else 1)
	_arms = {"primary": {"shoulder": dominant, "elbow": elbow, "hand": primary}, "support": {"shoulder": other, "elbow": support_elbow, "hand": support}}
	var next_key := "%s:%d:%s:%s:%s:%s:%s:%d:%s:%s" % [animation.sprite.animation, animation.sprite.frame, _upper_face, profile, primary, support, support_elbow, bob, leg_texture.atlas.get_instance_id(), leg_texture.region]
	if next_key != _key:
		_key = next_key
		_image.fill(Color.TRANSPARENT)
		_free_arm_pixels.clear()
		_free_forearm_pixels.clear()
		var legs := _frame_image()
		if legs != null:
			# Side gloves in the old atlas are deliberately excluded from the leg mask.
			_image.blit_rect(legs, Rect2i(17, 28, 15, 6), Vector2i(17, 28))
			_image.blit_rect(legs, Rect2i(0, 34, 48, 14), Vector2i(0, 34))
		# A relaxed utility arm belongs to the body layer, behind its armor and
		# behind the held item. Only the gripping glove gets the weapon overlay.
		if profile == "one_handed":
			_record_free_arm = true
			_arm(other, support_elbow, support, 1)
			_record_free_arm = false
		if _upper_face == "north":
			_draw_arms(profile)
		_image.blend_rect(_torso, Rect2i(_torso_row * 48, 0, 48, 48), upper_shift)
		if _upper_face != "north":
			_draw_arms(profile)
		_texture.update(_image)
	animation.sprite.self_modulate.a = 0
	hand_overlay.queue_redraw()

func _draw_arms(profile: String) -> void:
	var primary: Dictionary = _arms.primary
	_arm(primary.shoulder, primary.elbow, primary.hand)
	if profile != "one_handed":
		var support: Dictionary = _arms.support
		_arm(support.shoulder, support.elbow, support.hand)

func _torso_covers(pixel: Vector2i) -> bool:
	var local := pixel - Vector2i(OFFSET) - _torso_shift
	return Rect2i(0, 0, 48, 48).has_point(local) and _torso.get_pixel(local.x + _torso_row * 48, local.y).a > 0.1

func _cache_prop_clearance() -> void:
	var texture: Texture2D = weapon.config.weapon_texture
	var relative := actor.global_transform.affine_inverse() * weapon.global_transform
	var offset: Vector2 = weapon.get_visual_offset() - Vector2(weapon.recoil, 0)
	var scale_factor: float = weapon.get_visual_scale()
	var key := "%s:%s:%s:%s:%s" % [texture.get_instance_id() if texture != null else 0, relative, offset, scale_factor, weapon.config.texture_pivot]
	if key == _prop_mask_key:
		return
	_prop_mask_key = key
	_blocked_prop_pixels.clear()
	if texture == null:
		return
	var source: Image = texture.get_image()
	if source == null:
		return
	# Reserve two full actor-space pixels around every rotated opaque texel.
	# Pixel-center distance includes the arm cell's sqrt(0.5) circumradius;
	# exact texel polygons avoid false collisions from expanded rotated AABBs.
	for y in source.get_height():
		for x in source.get_width():
			if source.get_pixel(x, y).a <= 0.1:
				continue
			var low := Vector2(INF, INF)
			var high := Vector2(-INF, -INF)
			var polygon := PackedVector2Array()
			for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				var point: Vector2 = relative * ((Vector2(x, y) + corner - weapon.config.texture_pivot) * scale_factor + offset)
				polygon.append(point)
				low = low.min(point)
				high = high.max(point)
			for py in range(floori(low.y) - 3, ceili(high.y) + 3):
				for px in range(floori(low.x) - 3, ceili(high.x) + 3):
					var pixel := Vector2i(px, py)
					if _blocked_prop_pixels.has(pixel):
						continue
					var center := Vector2(pixel) + Vector2(0.5, 0.5)
					var blocked := Geometry2D.is_point_in_polygon(center, polygon)
					for edge in 4:
						var nearest := Geometry2D.get_closest_point_to_segment(center, polygon[edge], polygon[(edge + 1) % 4])
						if center.distance_to(nearest) < 2.708:
							blocked = true
							break
					if blocked:
						_blocked_prop_pixels[pixel] = true

func _free_arm_pose(shoulder: Vector2, swing: float) -> Dictionary:
	var side := 1.0 if _upper_face == "west" else -1.0
	var result: Dictionary = {}
	# Keep a bent elbow beside the ribs and wrist at waist/upper-thigh height.
	# Clearance moves the relaxed arm outward, never down toward the boots.
	for outward in 5:
		var reach := maxf(6.0, 10.0 - absf(shoulder.x)) + outward
		var hand := Vector2(shoulder.x + side * reach, clampf(shoulder.y + 10 + swing, -9, -4))
		for bend: Vector2 in [Vector2(3, 5), Vector2(4, 5), Vector2(2, 5), Vector2(5, 5), Vector2(6, 4), Vector2(7, 4), Vector2(8, 3), Vector2(9, 3), Vector2(10, 3), Vector2(1, 5), Vector2(2, 6), Vector2(1, 6), Vector2(3, 6), Vector2(4, 6)]:
			var elbow := shoulder + Vector2(side * bend.x, bend.y + swing * 0.25)
			if elbow.y < -15 or elbow.y > -10 or shoulder.distance_to(elbow) > 12 or elbow.distance_to(hand) > 12:
				continue
			result = {"elbow": elbow, "hand": hand}
			if _free_arm_clear(shoulder, elbow, hand):
				return result
	return result

func _free_arm_clear(shoulder: Vector2, elbow: Vector2, hand: Vector2) -> bool:
	# The upper sleeve roots under shoulder armor and may project behind the
	# item. The entire visible forearm and gripping-size glove must stay clear.
	for segment in [[elbow, hand]]:
		var count := maxi(1, ceili(segment[0].distance_to(segment[1]) * 2))
		for index in range(count + 1):
			# Match the CPU renderer exactly, including half-pixel rounding after
			# the atlas offset (rounding actor-space negatives differs at .5).
			var point: Vector2 = segment[0].lerp(segment[1], float(index) / count)
			var center := Vector2i((point - OFFSET).round()) + Vector2i(OFFSET)
			for y in range(center.y - 1, center.y + 2):
				for x in range(center.x - 1, center.x + 2):
					var pixel := Vector2i(x, y)
					if (index == count or not _torso_covers(pixel)) and _blocked_prop_pixels.has(pixel):
						return false
	return true

func _arm(shoulder: Vector2, elbow: Vector2, hand: Vector2, radius: int = 2) -> void:
	_line(shoulder, elbow, radius, Color("101d28"))
	_record_forearm = _record_free_arm
	_line(elbow, hand, radius, Color("101d28"))
	_record_forearm = false
	_line(shoulder, elbow, radius - 1, Color("526c7d"))
	_record_forearm = _record_free_arm
	_line(elbow, hand, radius - 1, Color("354d61"))
	_dot(hand, 1, Color("101d28"))
	_dot(hand, 0, Color("718b94"))
	_record_forearm = false

func _line(a: Vector2, b: Vector2, radius: int, color: Color) -> void:
	var count := maxi(1, ceili(a.distance_to(b) * 2))
	for i in range(count + 1):
		_dot(a.lerp(b, float(i) / count), radius, color)

func _dot(point: Vector2, radius: int, color: Color) -> void:
	var center := Vector2i((point - OFFSET).round())
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			if x >= 0 and x < 48 and y >= 0 and y < 48:
				_image.set_pixel(x, y, color)
				if _record_free_arm:
					var pixel := Vector2i(x, y) + Vector2i(OFFSET)
					if not _torso_covers(pixel):
						_free_arm_pixels[Vector2(pixel)] = true
						if _record_forearm:
							_free_forearm_pixels[Vector2(pixel)] = true
				else:
					# The dominant arm may legitimately occlude this body-layer arm.
					_free_arm_pixels.erase(Vector2(Vector2i(x, y) + Vector2i(OFFSET)))
					_free_forearm_pixels.erase(Vector2(Vector2i(x, y) + Vector2i(OFFSET)))

func _restore_sprite() -> void:
	_holding = false
	if is_instance_valid(animation) and is_instance_valid(animation.sprite):
		animation.sprite.self_modulate = _original_color

func _exit_tree() -> void:
	_restore_sprite()
	if is_instance_valid(hand_overlay):
		hand_overlay.queue_free()
