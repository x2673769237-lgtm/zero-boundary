extends SceneTree
## The authored shoulder plates must survive the firearm arm compositor.
const REGIONS := [Rect2i(14,18,6,7), Rect2i(28,18,6,7), Rect2i(14,18,6,7), Rect2i(28,18,6,7), Rect2i(16,19,4,5), Rect2i(24,18,8,7), Rect2i(16,18,8,7), Rect2i(28,19,4,5)]
const FACES := ["south","north","west","east"]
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
	var player: CharacterBody2D = load("res://scenes/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	var visual: Node = player.get_node("VisualController")
	visual.set_process(false)
	var pose: Node = visual.hold_pose
	var weapon: Node = player.weapon
	var equipment: Node = visual.armor_equipment
	for armor_id in equipment.list_armor_ids():
		check(equipment.equip_armor(armor_id),"equip current armor "+armor_id)
		var appearance: Resource = equipment.get_appearance()
		var torso: Image = appearance.get_torso_image()
		check(pose.get_material_color("glove_color") == appearance.map_color(appearance.glove_color),"gloves use current armor material")
		for id in ["ar08","k9"]:
			weapon.equip_weapon(id)
			for sample in 8:
				for state in ["idle","walk","reload","shoot"]:
					weapon.state.cancel_reload()
					weapon.config.uses_energy = state != "reload"
					visual.animation.reset_animation()
					var moving: bool = state in ["walk","reload"]
					visual.animation.set_motion(Vector2.LEFT*100 if moving else Vector2.ZERO)
					visual.animation.advance(0.125)
					weapon.rotation = sample * TAU / 8.0
					weapon.recoil = 4.0 if state == "shoot" else 0.0
					if state == "reload":
						# Dedicated legacy manual reload shoulder-layer fixture.
						weapon.state.ammo = 0
						weapon.state.start_reload()
						weapon.state.reload_remaining = weapon.state.reload_total*0.5
					var node_transform: Transform2D = weapon.transform
					pose.update_pose()
					var row: int = FACES.find(pose.get_upper_facing())
					var actual: Image = pose.get_composed_image()
					var visible := 0
					var expected := 0
					var shift := Vector2i((-Vector2.RIGHT.rotated(weapon.rotation)*minf(weapon.recoil*0.3,1.0)).round()) + Vector2i(0,1 if moving else 0)
					for side in 2:
						var region: Rect2i = REGIONS[row*2+side]
						for y in range(region.position.y,region.end.y):
							for x in range(region.position.x,region.end.x):
								var source := torso.get_pixel(row*48+x,y)
								if source.a > 0.1:
									expected += 1
									if actual.get_pixelv(Vector2i(x,y)+shift) == source:
										visible += 1
					var label: String = "%s/%s/%s angle %d"%[armor_id,id,state,sample]
					check(visible == expected and expected > 0,label+" retains both textured shoulder plates")
					var hands: Dictionary = pose.get_hand_positions()
					check(hands.primary.distance_to(player.to_local(weapon.to_global(weapon.get_grip_points().primary)))<0.001,label+" primary remains on gun grip")
					check(weapon.transform == node_transform,label+" no gameplay transform change")
					var original: AtlasTexture = visual.animation.get_locomotion_texture()
					var legs: Image = original.atlas.get_image().get_region(Rect2i(original.region))
					check(actual.get_region(Rect2i(0,34,48,14)).get_data() == legs.get_region(Rect2i(0,34,48,14)).get_data(),label+" original current-armor boot pixels")
	weapon.state.cancel_reload()
	weapon.recoil = 0
	visual.animation.reset_animation()
	# A replacement armor texture must reach the visible plate pixels as well.
	var replacement: Resource = equipment.get_appearance().duplicate()
	var replacement_image: Image = replacement.torso_texture.get_image().duplicate()
	replacement_image.convert(Image.FORMAT_RGBA8)
	replacement_image.set_pixel(48*3+18,20,Color("ef7654"))
	replacement.torso_texture = ImageTexture.create_from_image(replacement_image)
	weapon.rotation = 0
	check(pose.set_armor_appearance(replacement),"different armor torso texture accepted")
	check(pose.get_composed_image().get_pixel(18,20) == Color("ef7654"),"shoulder reads replacement armor art rather than hard-coded plate")
	check(pose.set_armor_appearance(equipment.get_appearance()),"restore equipped armor")
	player.free()
	await process_frame
	print("ARMORED POSE: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
