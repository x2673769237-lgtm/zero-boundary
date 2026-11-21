extends SceneTree
## Exercises the shipped Vanguard textures through the actual equipment keys.
const ARMOR_PATH := "res://resources/armor/vanguard_armor.tres"
const ART_PATH := "res://art/protagonist/vanguard/"
const FACES := ["south", "north", "west", "east"]
const DIRECTIONS := [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]
const SLOTS := ["legs", "torso", "head", "arms"]

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", label)

func run() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	var actor: CharacterBody2D = game.player
	actor.set_physics_process(false)
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var visual: Node = actor.get_node("VisualController")
	visual.set_process(false)
	var equipment: Node = visual.armor_equipment
	check(equipment.list_armor_ids() == ["scout", "urban", "vanguard"] and equipment.get_armor_id() == "scout", "Vanguard is third and Scout stays default")
	check(ResourceLoader.exists(ARMOR_PATH), "Vanguard has a shipped appearance resource")
	if failures == 0:
		exercise(game, actor, visual, equipment)
	game.free()
	await process_frame
	print("VANGUARD APPEARANCE: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func key(code: Key, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	event.echo = echo
	root.push_input(event, true)

func equip_ids(equipment: Node) -> Array:
	var result := []
	for slot in SLOTS:
		result.append(equipment.get_armor_part_id(slot))
	return result

func frame_image(sprite: AnimatedSprite2D, clip: String, index: int) -> Image:
	var frame: AtlasTexture = sprite.sprite_frames.get_frame_texture(clip, index)
	return frame.atlas.get_image().get_region(Rect2i(frame.region))

func exercise(game: Node, actor: CharacterBody2D, visual: Node, equipment: Node) -> void:
	var appearance: Resource = load(ARMOR_PATH)
	check(appearance.is_valid() and appearance.palette_from.is_empty(), "Vanguard uses authored atlases")
	check(appearance.walk_texture.resource_path == ART_PATH + "walk.png" and appearance.actions_texture.resource_path == ART_PATH + "actions.png" and appearance.death_texture.resource_path == ART_PATH + "death.png" and appearance.torso_texture.resource_path == ART_PATH + "aim.png", "walk, actions, death and aiming use new files")
	var gun: Node2D = actor.weapon
	var animation: Node2D = visual.animation
	var pose: Node2D = visual.hold_pose
	var sprite: AnimatedSprite2D = animation.sprite
	var scout_frames := sprite.sprite_frames
	var detail_material: Material = pose.body.material
	check(visual.set_display_scale(1.25), "custom body scale fixture")
	gun.state.ammo = 0
	gun.tick(0.2)
	var rifle_state: RefCounted = gun.state
	var energy := [rifle_state.ammo, rifle_state.reserve, rifle_state.charge_remaining]
	gun.equip_weapon("grenade")
	check(equipment.equip_armor_part("legs", "vanguard") and equipment.equip_armor_part("head", "vanguard"), "Vanguard legs and head can mix with Scout")
	check(equipment.equip_armor_part("torso", "urban") and equipment.equip_armor_part("arms", "urban"), "Urban torso and arms can mix with Vanguard parts")
	var previous_parts := equip_ids(equipment)
	check(previous_parts == ["vanguard", "urban", "vanguard", "urban"], "all four independent slot choices coexist")
	animation.set_motion(Vector2.RIGHT * 100)
	animation.advance(0.1875)
	pose.update_pose()
	var previous_image: PackedByteArray = pose.get_composed_image().get_data()
	var previous_hands: Dictionary = pose.get_hand_positions()
	var previous_progress := sprite.frame_progress
	var previous_phase: float = animation.get_locomotion_phase()
	key(KEY_5)
	check(equipment.get_armor_id() == "vanguard" and equip_ids(equipment) == ["vanguard", "vanguard", "vanguard", "vanguard"], "real 5 key tries complete Vanguard")
	if equipment.get_armor_id() != "vanguard":
		return
	check(sprite.animation == &"walk_east" and sprite.frame == 1 and sprite.frame_progress == previous_progress and animation.get_locomotion_phase() == previous_phase, "tryout preserves movement phase and frame")
	check(pose.get_hand_positions() == previous_hands and pose.get_composed_image().get_data() != previous_image, "new drawing preserves current sockets")
	check(detail_material != null and pose.body.material == null and pose.get_display_raster_scale() == 3 and visual.get_display_scale() == 1.25 and gun.get_visual_body_scale() == 1.25, "tryout selects native detail at the existing body and weapon scale")
	game.hud._process(0)
	var label: Label = game.hud.find_child("ArmorText", true, false)
	check(label.text.contains("锋卫试装") and label.text.contains("5 还原"), "HUD identifies tryout and restore key")
	var trial_frames := sprite.sprite_frames
	key(KEY_5, true)
	check(sprite.sprite_frames == trial_frames, "key repeat cannot undo tryout")
	paused = true
	key(KEY_5)
	check(sprite.sprite_frames == trial_frames, "pause prevents equipment changes")
	paused = false
	var body: Sprite2D = pose.body
	pose.body = null
	key(KEY_5)
	pose.body = body
	check(sprite.sprite_frames == trial_frames and sprite.frame_progress == previous_progress and equipment.get_armor_id() == "vanguard", "failed visual restore rolls back frames and armor")
	key(KEY_5)
	check(equipment.get_armor_id() == "scout" and equip_ids(equipment) == previous_parts and pose.get_composed_image().get_data() == previous_image, "successful retry restores exact prior four-slot outfit")
	check([rifle_state.ammo, rifle_state.reserve, rifle_state.charge_remaining] == energy and gun.get_weapon_id() == "grenade", "tryout and restore preserve active gear and rifle energy")
	key(KEY_4)
	check(equipment.get_armor_id() == "urban", "4 cycles from Scout to Urban")
	key(KEY_4)
	check(equipment.get_armor_id() == "vanguard" and sprite.sprite_frames == trial_frames, "4 cycles to Vanguard and reuses cached frames")
	key(KEY_4)
	check(equipment.get_armor_id() == "scout" and sprite.sprite_frames == scout_frames, "4 returns to Scout")
	key(KEY_5)
	key(KEY_4)
	key(KEY_5)
	check(equipment.get_armor_id() == "vanguard", "manual 4 selection supersedes trial backup")
	key(KEY_5)
	check(equipment.get_armor_id() == "scout", "new tryout restores its own previous armor")
	key(KEY_5)
	verify_art(appearance, actor, animation, sprite, pose, gun)

func verify_art(appearance: Resource, actor: CharacterBody2D, animation: Node2D, sprite: AnimatedSprite2D, pose: Node2D, gun: Node2D) -> void:
	var walk: Image = appearance.walk_texture.get_image()
	var actions: Image = appearance.actions_texture.get_image()
	var frame_size := Vector2i(48,48)
	for row in FACES.size():
		for state in ["idle", "walk", "hit", "dash"]:
			var clip: String = state + "_" + FACES[row]
			for index in (4 if state == "walk" else 1):
				animation.reset_animation()
				animation.set_motion(DIRECTIONS[row] * 100)
				if state == "walk":
					animation.advance(index / 8.0 + 0.01)
				else:
					animation.set_motion(Vector2.ZERO)
					if state != "idle":
						animation.play_action(state, FACES[row], true)
				pose.update_pose()
				var source := walk if state == "walk" else actions
				var column: int = index if state == "walk" else {"idle":0,"hit":4,"dash":5}[state]
				var expected := source.get_region(Rect2i(Vector2i(column,row) * frame_size, frame_size))
				var composed: Image = pose.get_composed_image()
				check(composed != null and composed.get_data() == expected.get_data() and pose.get_upper_facing() == FACES[row], "Vanguard held-item pixels for " + clip + str(index))
				var hands: Dictionary = pose.get_hand_positions()
				var grip: Vector2 = actor.to_local(gun.to_global(gun.get_grip_points().primary))
				check(hands.size() == 2 and hands.primary.distance_to(grip) < 0.001 and pose.get_arm_points().is_empty(), "real prop follows original socket in " + clip + str(index))
	gun.equip_weapon("ar08")
	pose.update_pose()
	check(pose._torso.get_data() == appearance.torso_texture.get_image().get_data() and pose.get_arm_points().size() == 2, "Vanguard aiming torso renders with both firearm arms")
	actor.take_damage(10000)
	var death: Image = appearance.death_texture.get_image()
	check(animation.get_state() == "death" and not pose.is_holding(), "death uses authored character frames")
	for index in 4:
		var expected := death.get_region(Rect2i(Vector2i(index * 48, 0), frame_size))
		check(frame_image(sprite, sprite.animation, index).get_data() == expected.get_data(), "Vanguard death image " + str(index))
