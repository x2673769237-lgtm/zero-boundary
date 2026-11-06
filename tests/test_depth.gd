extends SceneTree

var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func _run() -> void:
	for path: String in ["res://scripts/visual/depth.gd", "res://scripts/world/cargo_visual.gd"]:
		check(ResourceLoader.exists(path), "纵深组件存在: " + path)
	if failures > 0:
		_finish()
		return
	var depth: Script = load("res://scripts/visual/depth.gd")
	check(depth.at_y(200.0) < depth.at_y(300.0), "靠南的地面接触点排序在前")
	check(depth.at_y(0.0) > -2990 and depth.at_y(960.0) < 100, "角色深度在地面投影与准星之间")
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	for enemy: Node in get_nodes_in_group("enemies"):
		enemy.set_physics_process(false)
	await physics_frame
	await physics_frame
	check(game.arena.z_index == -3000, "地面固定底层")
	check(game.arena.cargo_visuals.size() == 7, "七箱体独立前景节点")
	var cargo: Node2D = game.arena.cargo_visuals[0]
	var footprint: Rect2 = cargo.footprint
	check(cargo.height >= 24.0 and cargo.roof_rect().position.y < footprint.position.y, "箱顶上抬具有可读高度")
	check(is_equal_approx(cargo.global_position.y, footprint.end.y), "箱体落地边对齐原物理足迹")
	check(not cargo.z_as_relative and cargo.z_index == depth.at_y(footprint.end.y), "箱体使用统一绝对深度")
	game.player.global_position = Vector2(footprint.get_center().x, footprint.position.y - 10.0)
	await physics_frame
	await physics_frame
	check(game.player.z_index < cargo.z_index, "角色在箱北侧时由箱体遮挡")
	await create_timer(0.35).timeout
	check(cargo.occlusion_alpha < 0.65 and cargo.occlusion_alpha > 0.25, "被箱顶挡住时半透明保留玩家可见性")
	var outline: Node2D = game.player.get_node_or_null("OcclusionOutline")
	check(outline != null and outline.visible, "箱后玩家显示辨识轮廓")
	game.player.global_position = Vector2(footprint.get_center().x, footprint.end.y + 15.0)
	await physics_frame
	await physics_frame
	check(game.player.z_index > cargo.z_index, "角色绕到箱南侧后显示在前")
	await create_timer(0.35).timeout
	check(cargo.occlusion_alpha > 0.95, "离开遮挡后恢复不透明")
	check(outline != null and not outline.visible, "箱前玩家不显示穿透轮廓")
	check(game.player.weapon.position == Vector2(0, -8), "枪械抬至统一手部高度")
	var shadow: Node2D = game.player.get_node_or_null("GroundShadow")
	check(shadow != null and not shadow.z_as_relative and shadow.z_index == -2990, "角色脚底影固定地面层")
	var enemy: Node2D = get_nodes_in_group("enemies")[0]
	check(not enemy.z_as_relative and enemy.z_index == depth.at_y(enemy.global_position.y), "敌人与玩家使用同一深度规则")
	check(enemy.get_node_or_null("GroundShadow") != null, "机械敌人具备独立脚底投影")
	var sides: Array[Vector2] = [Vector2(footprint.position.x - 20, footprint.get_center().y), Vector2(footprint.end.x + 20, footprint.get_center().y), Vector2(footprint.get_center().x, footprint.position.y - 20), Vector2(footprint.get_center().x, footprint.end.y + 20)]
	var walls_block: bool = true
	for point: Vector2 in sides:
		var query := PhysicsRayQueryParameters2D.create(point, footprint.get_center(), 1)
		if game.arena.get_world_2d().direct_space_state.intersect_ray(query).is_empty():
			walls_block = false
	check(walls_block, "箱体四侧地面射线均被原足迹挡住")
	var above_roof: float = footprint.position.y - 12.0
	var roof_query := PhysicsRayQueryParameters2D.create(Vector2(footprint.position.x + 4, above_roof), Vector2(footprint.end.x - 4, above_roof), 1)
	check(game.arena.get_world_2d().direct_space_state.intersect_ray(roof_query).is_empty(), "视觉外伸顶面不扩张地面碰撞")
	var bullet: Node2D = load("res://scripts/combat/projectile.gd").new()
	bullet.configure(Vector2(180, 480), Vector2.UP, 25.0, 900.0, 5, [] as Array[RID])
	game.add_child(bullet)
	await physics_frame
	await physics_frame
	check(not bullet.z_as_relative and bullet.z_index == depth.at_y(bullet.global_position.y), "弹丸随地面位置更新深度")
	check(bullet.position.x == 180.0 and bullet.position.y < 480.0, "视觉抬高不改变扫掠运动坐标")
	game.queue_free()
	await process_frame
	check(get_nodes_in_group("projectiles").is_empty(), "释放场景同时清除弹丸与视觉节点")
	_finish()

func _finish() -> void:
	print("DEPTH TESTS: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
