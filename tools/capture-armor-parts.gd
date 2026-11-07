extends SceneTree

const SLOTS := ["head", "torso", "arms", "legs"]
const NAMES := ["头部", "躯干", "手臂", "腿脚"]
const FACES := ["向下", "向上", "向左", "向右", "倒地"]
const SIZE := Vector2i(240,256)
const OUTPUT := "res://reports/armor-parts/gpu"
var game: Node

func _initialize() -> void:
	call_deferred("run")

func save_board(pictures: Array[Image], labels: Array[String], name: String) -> bool:
	var board := SubViewport.new()
	board.size = Vector2i(SIZE.x * 5, SIZE.y * ceili(float(pictures.size()) / 5))
	board.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(board)
	for index in pictures.size():
		var origin := Vector2(index % 5, floori(float(index) / 5)) * Vector2(SIZE)
		var background := ColorRect.new()
		background.position = origin
		background.size = Vector2(SIZE)
		background.color = Color("20323d")
		board.add_child(background)
		var label := Label.new()
		label.position = origin + Vector2(12,4)
		label.text = labels[index]
		label.add_theme_font_size_override("font_size",19)
		board.add_child(label)
		var photo := TextureRect.new()
		photo.position = origin + Vector2(0,30)
		photo.size = Vector2(240,226)
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		photo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		photo.texture = ImageTexture.create_from_image(pictures[index])
		board.add_child(photo)
	await RenderingServer.frame_post_draw
	var result := board.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUTPUT.path_join(name))) == OK
	board.queue_free()
	return result

func show_layers() -> bool:
	var original: Texture2D = load("res://art/protagonist/animations/actions.png")
	var death: Texture2D = load("res://art/protagonist/animations/death.png")
	var pictures: Array[Image] = []
	var labels: Array[String] = []
	for row in 5:
		var region := Rect2i(144,0,48,48) if row == 4 else Rect2i(0,row*48,48,48)
		pictures.append((death if row == 4 else original).get_image().get_region(region))
		labels.append("原图 · " + FACES[row])
		for slot in SLOTS.size():
			var template: Resource = load("res://resources/armor/parts/scout_%s.tres" % SLOTS[slot])
			pictures.append(template.get_texture("death" if row == 4 else "actions").get_image().get_region(region))
			labels.append(NAMES[slot])
	return await save_board(pictures,labels,"part-layers.png")

func capture_body() -> Image:
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var camera: Camera2D = game.player.get_node("Camera2D")
	var scale_factor := Vector2(frame.get_size()) / Vector2(960,540)
	var foot: Vector2 = (game.player.global_position - camera.get_screen_center_position()) * scale_factor + Vector2(frame.get_size()) * 0.5
	return frame.get_region(Rect2i(Vector2i(foot.round()) + Vector2i(-32,-51),Vector2i(72,66)))

func show_swaps() -> bool:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.player.set_physics_process(false)
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	var visual: Node = game.player.get_node("VisualController")
	visual.set_process(false)
	game.player.global_position = Vector2(544,480)
	await process_frame
	await process_frame
	var equipment: Node = visual.armor_equipment
	var pictures: Array[Image] = []
	var labels: Array[String] = []
	for id in ["ar08", "grenade"]:
		var gun: Node2D = game.player.weapon
		if not gun.equip_weapon(id):
			return false
		visual.animation.reset_animation()
		gun.aim_at(game.player.global_position + Vector2(150,-9))
		gun.show_behind_parent = false
		visual.hold_pose.update_pose()
		pictures.append(await capture_body())
		labels.append("巡行基底 · " + ("步枪" if id == "ar08" else "手雷"))
		for index in SLOTS.size():
			if not equipment.equip_armor_part(SLOTS[index], "urban"):
				return false
			pictures.append(await capture_body())
			labels.append("仅替换" + NAMES[index])
			if not equipment.clear_armor_part(SLOTS[index]):
				return false
	var result := await save_board(pictures,labels,"part-swaps.png")
	game.queue_free()
	await process_frame
	return result

func run() -> void:
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT)) != OK:
		quit(1)
		return
	var valid := await show_layers()
	valid = await show_swaps() and valid
	print("ARMOR PARTS GPU: %s" % ("2 boards saved" if valid else "capture failed"))
	quit(0 if valid else 1)
