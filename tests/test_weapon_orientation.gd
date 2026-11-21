extends SceneTree
## The weapon's grip stays below its barrel on either side of the actor.
const WEAPON := preload("res://scripts/combat/weapon.gd")
const DIRECTIONS := [0.0, 0.01, -0.01, PI, PI-0.01, -PI+0.01, PI/2.0, PI/2.0-0.0001, PI/2.0+0.0001, -PI/2.0, -PI/2.0-0.0001, -PI/2.0+0.0001, 0.57, -2.2]
class Actor extends CharacterBody2D:
	func is_alive() -> bool:
		return true

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 20:
			print("FAIL: ", label)

func run() -> void:
	for transformed in [false, true]:
		var stage := Node2D.new()
		if transformed:
			stage.transform = Transform2D(-0.21, Vector2(1.2,0.9), 0.0, Vector2(40,-12))
		root.add_child(stage)
		current_scene = stage
		var actor := Actor.new()
		actor.position = Vector2(200,200)
		actor.add_to_group("player")
		stage.add_child(actor)
		if transformed:
			actor.rotation = 0.41
			actor.scale = Vector2(1.3,0.8)
		var gun := WEAPON.new()
		gun.position = Vector2(0,-8)
		actor.add_child(gun)
		exercise(actor, gun)
		stage.free()
	await process_frame
	await create_timer(0.12).timeout
	print("WEAPON ORIENTATION: %d checks, %d failures" % [checks,failures])
	quit(int(failures > 0))

func exercise(actor: Actor, gun: Node2D) -> void:
	for id in ["ar08","k9"]:
		check(gun.equip_weapon(id), "equip " + id)
		gun.tick(0.2)
		gun.rotation = PI
		var actor_drawing: Transform2D = actor.global_transform.affine_inverse() * gun.global_transform * gun.get_draw_transform()
		check(actor_drawing.y.y > 0.0, id + " left-facing artwork keeps grip below barrel")
		var left_grips: Dictionary = gun.get_grip_points()
		var node_transform: Transform2D = gun.transform
		check(left_grips.primary.y < gun.get_draw_transform().origin.y, id + " left-facing gripping point mirrors with artwork")
		check(gun.transform == node_transform and gun.get_display_texture().get_size() == gun.config.detail_texture.get_size(), id + " orientation preserves node and detailed pixels")
		var original_muzzle: Vector2 = gun.config.muzzle_offset
		for size: float in [0.85,1.0,1.4]:
			gun.set_visual_body_scale(size)
			for height: float in [0.0,3.0,-3.0]:
				gun.config.muzzle_offset.y = height
				for angle: float in DIRECTIONS:
					var barrel_base := Vector2(0,-17) * size
					var cursor := actor.to_global(barrel_base + Vector2.RIGHT.rotated(angle)*180)
					gun.aim_at(cursor)
					var muzzle: Vector2 = gun.get_muzzle_global_position()
					var direction := gun.global_transform.x.normalized()
					check(direction.dot((cursor-muzzle).normalized()) > 0.999999, id + " resting barrel aims from mirrored muzzle")
					gun.refill_energy()
					gun.state.cooldown = 0.0
					check(gun.try_shoot(), id + " mirrored firearm fires")
					var bullet: Node2D = get_nodes_in_group("projectiles").back()
					check(bullet.global_position.distance_to(gun.get_muzzle_global_position()) < 0.001, id + " actual shot starts at mirrored muzzle with new recoil")
					check(bullet.direction.dot((cursor-bullet.global_position).normalized()) > 0.999999, id + " recoil shot follows barrel toward cursor at facing boundary")
					bullet.free()
		gun.config.muzzle_offset = original_muzzle
	gun.equip_weapon("grenade")
	gun.set_held_item_anchor(Vector2(8,-5))
	for angle: float in DIRECTIONS:
		gun.rotation = angle
		var drawing: Transform2D = actor.global_transform.affine_inverse() * gun.global_transform * gun.get_draw_transform()
		check(drawing.y.y > 0.0 and drawing.x.x > 0.0, "single-held prop remains upright")
