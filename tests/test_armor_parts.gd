extends SceneTree

const LAYERS := preload("res://scripts/equipment/armor_part_layers.gd")
const SOURCES := {
	"walk": "res://art/protagonist/animations/walk.png",
	"actions": "res://art/protagonist/animations/actions.png",
	"death": "res://art/protagonist/animations/death.png",
	"aim": "res://art/protagonist/holding/torso.png"
}
const TEMPLATES := {
	"head": preload("res://resources/armor/parts/scout_head.tres"),
	"torso": preload("res://resources/armor/parts/scout_torso.tres"),
	"arms": preload("res://resources/armor/parts/scout_arms.tres"),
	"legs": preload("res://resources/armor/parts/scout_legs.tres")
}

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)

func run() -> void:
	var templates := {}
	for slot in LAYERS.SLOTS:
		var part: Resource = TEMPLATES[slot]
		check(part != null and part.is_valid(), "complete standalone template for " + slot)
		templates[slot] = part
	for atlas_key in SOURCES:
		var original: Image = load(SOURCES[atlas_key]).get_image()
		var combined := Image.create(original.get_width(),original.get_height(),false,Image.FORMAT_RGBA8)
		var bounds := Rect2i(Vector2i.ZERO, original.get_size())
		for slot in LAYERS.SLOTS:
			if atlas_key != "aim" or slot != "legs":
				combined.blend_rect(templates[slot].get_texture(atlas_key).get_image(), bounds, Vector2i.ZERO)
		check(same_visible_pixels(original, combined), "standalone templates reconstruct " + atlas_key)
	var hand_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://resources/animation/original_hand_sockets.json"))
	var arm_walk: Image = templates.arms.walk_texture.get_image()
	var arm_actions: Image = templates.arms.actions_texture.get_image()
	var hand_count := 0
	for clip in hand_data.frames:
		var words: PackedStringArray = clip.split("_")
		var row := ["south","north","west","east"].find(words[1])
		var entries: Array = hand_data.frames[clip]
		for index in entries.size():
			var is_walk := words[0] == "walk"
			var column: int = index if is_walk else {"idle":0,"hit":4,"dash":5}[words[0]]
			var atlas := arm_walk if is_walk else arm_actions
			for hand in ["primary","support"]:
				var socket: Array = entries[index][hand]
				if atlas.get_pixel(column*48 + int(socket[0]), row*48 + int(socket[1])).a > 0.0:
					hand_count += 1
	check(hand_count == 56, "all original hand sockets are on the arm component")
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.player.set_physics_process(false)
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var visual: Node = game.player.get_node("VisualController")
	visual.set_process(false)
	var equipment: Node = visual.armor_equipment
	var animation: Node2D = visual.animation
	var gun: Node2D = game.player.weapon
	gun.state.ammo = 0
	gun.tick(0.2)
	var rifle_state: RefCounted = gun.state
	var charge: float = rifle_state.charge_remaining
	gun.equip_weapon("grenade")
	animation.set_motion(Vector2.RIGHT * 100)
	animation.advance(0.1875)
	visual.hold_pose.update_pose()
	var hands: Dictionary = visual.hold_pose.get_hand_positions()
	var phase: float = animation.get_locomotion_phase()
	var sprite: AnimatedSprite2D = animation.sprite
	var base_frames := sprite.sprite_frames
	var frame_index := sprite.frame
	var frame_progress := sprite.frame_progress
	var base_layers := LAYERS.split(get_walk_atlas(sprite), "walk")
	for slot in LAYERS.SLOTS:
		check(equipment.equip_armor_part(slot,"urban") and equipment.get_armor_part_id(slot) == "urban", "mix only " + slot)
		var layers := LAYERS.split(get_walk_atlas(sprite), "walk")
		for other in LAYERS.SLOTS:
			var same := same_visible_pixels(base_layers[other],layers[other])
			check(same == (other != slot), "%s swap isolation for %s" % [slot,other])
		check(visual.hold_pose.get_hand_positions() == hands and visual.hold_pose.get_arm_points().is_empty(), "original hands stay attached after " + slot)
		check(animation.get_locomotion_phase() == phase and sprite.frame == frame_index and sprite.frame_progress == frame_progress, "animation clock preserved for " + slot)
		check(equipment.clear_armor_part(slot) and sprite.sprite_frames == base_frames, "clear restores the original frames for " + slot)
	check(rifle_state.charge_remaining == charge and rifle_state.ammo == 0, "part swaps do not spend or reset weapon energy")
	gun.equip_weapon("ar08")
	gun.rotation = 0.0
	visual.hold_pose.update_pose()
	var muzzle: Vector2 = gun.get_muzzle_global_position()
	var glove: Color = visual.hold_pose.get_material_color("glove_color")
	check(equipment.equip_armor_part("arms","urban"), "firearms can independently equip arms")
	check(gun.get_muzzle_global_position() == muzzle and visual.hold_pose.get_material_color("glove_color") != glove, "arm material changes without moving muzzle")
	check(equipment.clear_armor_part("arms"), "restore original shoulder plates and gloves")
	gun.equip_weapon("grenade")
	check(equipment.equip_armor_part("head","urban") and equipment.equip_armor_part("arms","urban"), "two parts can coexist")
	check(equipment.clear_armor_part("head") and equipment.get_armor_part_id("arms") == "urban", "clearing one slot leaves another equipped")
	check(equipment.equip_armor("urban") and equipment.get_armor_part_id("arms") == "urban", "whole suit replaces slot overrides")
	var helmet: Resource = templates.head
	var invalid: Resource = helmet.duplicate()
	invalid.aim_texture = null
	check(not equipment.register_armor_part(invalid), "head piece missing aiming art is rejected")
	check(equipment.register_armor_part(helmet) and not equipment.register_armor_part(helmet), "standalone helmet registers once")
	check(equipment.equip_part("scout_head") and equipment.get_armor_part_id("head") == "scout_head", "equip standalone transparent helmet on urban armor")
	var mixed_frames := sprite.sprite_frames
	paused = true
	check(not equipment.clear_armor_part("head") and sprite.sprite_frames == mixed_frames, "pause blocks replacement")
	paused = false
	game.player.take_damage(10000)
	check(animation.get_state() == "death" and sprite.sprite_frames == mixed_frames and not equipment.equip_part("scout_head"), "death keeps mixed armor and blocks further replacement")
	game.free()
	await process_frame
	print("ARMOR PARTS: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func get_walk_atlas(sprite: AnimatedSprite2D) -> Image:
	var frame: AtlasTexture = sprite.sprite_frames.get_frame_texture("walk_east",0)
	return frame.atlas.get_image()

func same_visible_pixels(first: Image, second: Image) -> bool:
	if first.get_size() != second.get_size():
		return false
	for y in first.get_height():
		for x in first.get_width():
			var a := first.get_pixel(x,y)
			var b := second.get_pixel(x,y)
			if a != b and (a.a != 0.0 or b.a != 0.0):
				return false
	return true
