extends SceneTree

const OUTPUT := "res://reports/player-detail/gpu"
var game: Node
var visual: Node
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL: " + label)

func source_render(texture: Texture2D, material: Material) -> Image:
	var view := SubViewport.new()
	view.size = Vector2i(96,96)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var picture := Sprite2D.new()
	picture.centered = false
	picture.scale = Vector2(2,2)
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.texture = texture
	picture.material = material
	view.add_child(picture)
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	view.queue_free()
	return image

func body_capture() -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var camera: Camera2D = game.player.get_node("Camera2D")
	var zoom := Vector2(image.get_size()) / Vector2(960,540)
	var foot: Vector2 = (game.player.global_position-camera.get_screen_center_position()) * zoom + Vector2(image.get_size()) * 0.5
	return image.get_region(Rect2i(Vector2i(foot.round()) + Vector2i(-40,-65),Vector2i(96,82)))

func save_board(images: Array[Image], labels: Array[String], name: String, columns: int) -> bool:
	var viewport := SubViewport.new()
	var tile := Vector2i(300,278)
	viewport.size = Vector2i(tile.x * columns, tile.y * ceili(float(images.size()) / columns))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for index in images.size():
		var origin := Vector2(index % columns, floori(float(index)/columns)) * Vector2(tile)
		var background := ColorRect.new()
		background.color = Color("20313c")
		background.position = origin
		background.size = Vector2(tile)
		viewport.add_child(background)
		var label := Label.new()
		label.position = origin + Vector2(12,5)
		label.text = labels[index]
		label.add_theme_font_size_override("font_size",19)
		viewport.add_child(label)
		var picture := TextureRect.new()
		picture.position = origin + Vector2(0,32)
		picture.size = Vector2(300,246)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.texture = ImageTexture.create_from_image(images[index])
		viewport.add_child(picture)
	await RenderingServer.frame_post_draw
	var saved := viewport.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUTPUT.path_join(name))) == OK
	viewport.queue_free()
	return saved

func run() -> void:
	check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT)) == OK,"create output directory")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.player.set_physics_process(false)
	for enemy in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	visual = game.player.get_node("VisualController")
	visual.set_process(false)
	var gun: Node2D = game.player.weapon
	game.player.global_position = Vector2(544,480)
	await process_frame
	await process_frame
	gun.aim_at(game.player.global_position + Vector2(160,-10))
	visual.hold_pose.update_pose()
	var body: Sprite2D = visual.hold_pose.body
	var material: Material = body.material
	check(material != null,"production body uses the detail shader")
	var normal := await source_render(body.texture,null)
	var detailed := await source_render(body.texture,material)
	var without_reference := material.duplicate() as ShaderMaterial
	without_reference.set_shader_parameter("use_material_sample", false)
	var no_reference := await source_render(body.texture,without_reference)
	check(detailed.get_data() != no_reference.get_data(), "generated armor reference contributes to the rendered pixels")
	var same_alpha := true
	var micro_details := 0
	for y in range(0,96,2):
		for x in range(0,96,2):
			var top := detailed.get_pixel(x,y)
			var distinct := false
			for point in [Vector2i(x,y),Vector2i(x+1,y),Vector2i(x,y+1),Vector2i(x+1,y+1)]:
				var px := detailed.get_pixelv(point)
				same_alpha = same_alpha and px.a == normal.get_pixelv(point).a
				distinct = distinct or px != top
			if top.a > 0.0 and distinct:
				micro_details += 1
	check(same_alpha and micro_details > 20,"new detail cells without changing silhouette alpha")
	var frames: SpriteFrames = visual.animation.sprite.sprite_frames
	for clip in ["walk_east","death_south"]:
		var sample: AtlasTexture = frames.get_frame_texture(clip,3)
		var isolated := ImageTexture.create_from_image(sample.atlas.get_image().get_region(Rect2i(sample.region)))
		var atlas_detail := await source_render(sample,material)
		var isolated_detail := await source_render(isolated,material)
		check(atlas_detail.get_data() == isolated_detail.get_data(), clip + " atlas renders identically to an isolated frame")
	check(await save_board([normal,detailed],["原 48 网格", "96 网格细节"],"pixel-detail.png",2),"save native detail comparison")
	var images: Array[Image] = []
	var labels: Array[String] = []
	for id in ["ar08","grenade"]:
		check(gun.equip_weapon(id),"equip " + id)
		visual.animation.reset_animation()
		for ratio in [0.85,1.0,1.4]:
			check(visual.set_display_scale(ratio),"set body size %s" % ratio)
			images.append(await body_capture())
			labels.append(("步枪" if id == "ar08" else "手雷") + " · %d%%" % roundi(ratio*100))
	check(await save_board(images,labels,"size-comparison.png",3),"save actual game size comparison")
	game.queue_free()
	await process_frame
	print("PLAYER DETAIL GPU: %d checks, %d failures, %d refined source pixels" % [checks,failures,micro_details])
	quit(1 if failures else 0)
