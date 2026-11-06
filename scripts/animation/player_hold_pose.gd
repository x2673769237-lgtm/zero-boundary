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
	if profile == "one_handed":
		support = Vector2(-8 if heading.x >= 0 else 8, -7 + swing)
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
	var next_key := "%s:%d:%s:%s:%s:%s:%d:%s:%s" % [animation.sprite.animation, animation.sprite.frame, _upper_face, profile, primary, support, bob, leg_texture.atlas.get_instance_id(), leg_texture.region]
	if next_key != _key:
		_key = next_key
		_image.fill(Color.TRANSPARENT)
		var legs := _frame_image()
		if legs != null:
			# Side gloves in the old atlas are deliberately excluded from the leg mask.
			_image.blit_rect(legs, Rect2i(17, 28, 15, 6), Vector2i(17, 28))
			_image.blit_rect(legs, Rect2i(0, 34, 48, 14), Vector2i(0, 34))
		var row: int = ["south", "north", "west", "east"].find(_upper_face)
		if _upper_face == "north":
			_draw_arms(primary, support, profile, Vector2(upper_shift))
		_image.blend_rect(_torso, Rect2i(row * 48, 0, 48, 48), upper_shift)
		if _upper_face != "north":
			_draw_arms(primary, support, profile, Vector2(upper_shift))
		_texture.update(_image)
	animation.sprite.self_modulate.a = 0
	hand_overlay.queue_redraw()

func _draw_arms(primary: Vector2, support: Vector2, profile: String, shift: Vector2) -> void:
	var left := Vector2(-7, -17)
	var right := Vector2(7, -17)
	if _upper_face in ["west", "east"]:
		left.x = -4
		right.x = 4
	left += shift
	right += shift
	var dominant := right if _upper_face != "west" else left
	var other := left if _upper_face != "west" else right
	# Compact armor stance: rifle rear elbow down, support arm below the fore-end;
	# pistol forearms converge in front of the chest, utility off-hand hangs free.
	var elbow := dominant.lerp(primary, 0.55) + Vector2(0, 4 if profile == "rifle" else (1 if profile == "pistol" else 3))
	_arm(dominant, elbow, primary)
	elbow = other.lerp(support, 0.5) + Vector2(0, 4 if profile in ["one_handed", "rifle"] else 1)
	_arm(other, elbow, support)

func _arm(shoulder: Vector2, elbow: Vector2, hand: Vector2) -> void:
	_line(shoulder, elbow, 2, Color("101d28"))
	_line(elbow, hand, 2, Color("101d28"))
	_line(shoulder, elbow, 1, Color("526c7d"))
	_line(elbow, hand, 1, Color("354d61"))
	_dot(hand, 1, Color("101d28"))
	_dot(hand, 0, Color("718b94"))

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

func _restore_sprite() -> void:
	_holding = false
	if is_instance_valid(animation) and is_instance_valid(animation.sprite):
		animation.sprite.self_modulate = _original_color

func _exit_tree() -> void:
	_restore_sprite()
	if is_instance_valid(hand_overlay):
		hand_overlay.queue_free()
