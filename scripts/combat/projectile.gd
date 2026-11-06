extends Node2D
## 在物理帧内扫掠完整位移；墙体与目标按最近交点处理。
const DEPTH: Script = preload("res://scripts/visual/depth.gd")
const IMPACT: Script = preload("res://scripts/combat/impact_effect.gd")
signal impacted(point: Vector2, hit_actor: bool)
var direction: Vector2 = Vector2.RIGHT
var damage: float = 25.0
var speed: float = 900.0
var mask: int = 5
var excluded: Array[RID] = []
var lifetime: float = 1.8
var consumed: bool = false
var tint: Color = Color("92fff0")
var hit_sound: AudioStream
var wall_hit_sound: AudioStream
var hit_volume_db: float = -18.0
var attack: RefCounted

func configure(origin: Vector2, heading: Vector2, amount: float, velocity_value: float, collision_mask_value: int, excluded_rids: Array[RID], settings: Resource = null, context: RefCounted = null) -> void:
	attack = context if context != null else preload("res://scripts/combat/attack_context.gd").new()
	position = origin
	direction = heading.normalized()
	damage = amount
	speed = velocity_value
	mask = collision_mask_value
	excluded = excluded_rids.duplicate()
	rotation = direction.angle()
	tint = Color("ff986c") if mask == 3 else Color("92fff0")
	if settings != null:
		lifetime = maxf(0.001, settings.projectile_lifetime) if is_finite(settings.projectile_lifetime) else 1.8
		hit_sound = settings.hit_sound
		wall_hit_sound = settings.wall_hit_sound
		hit_volume_db = settings.hit_volume_db

func _ready() -> void:
	if attack == null:
		attack = preload("res://scripts/combat/attack_context.gd").new()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group("projectiles")
	DEPTH.apply(self, global_position.y)

func _physics_process(delta: float) -> void:
	if consumed:
		return
	if not is_finite(delta) or delta <= 0.0:
		return
	var travel_time: float = minf(delta, maxf(0.0, lifetime))
	lifetime = maxf(0.0, lifetime - delta)
	if travel_time <= 0.0:
		consumed = true
		queue_free()
		return
	var end: Vector2 = global_position + direction * speed * travel_time
	var query := PhysicsRayQueryParameters2D.create(global_position, end, mask, excluded)
	query.hit_from_inside = true
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		consumed = true
		global_position = hit.position
		DEPTH.apply(self, global_position.y)
		var target: Object = hit.collider
		var hit_actor: bool = is_instance_valid(target) and target.has_method("take_damage")
		IMPACT.spawn(get_parent(), global_position, hit.normal, hit_actor, hit_sound if hit_actor else wall_hit_sound, hit_volume_db)
		if hit_actor:
			attack.resolve_damage(target, damage)
		impacted.emit(global_position, hit_actor)
		queue_free()
	else:
		global_position = end
		DEPTH.apply(self, global_position.y)
		if lifetime <= 0.0:
			consumed = true
			queue_free()

func _draw() -> void:
	# Cancel the node's rotation for translation only: the height stays world-up.
	# Sweep coordinates, direction and wall hits remain on the original ground plane.
	draw_set_transform(DEPTH.HAND_OFFSET.rotated(-global_rotation))
	draw_rect(Rect2(-13, -1, 15, 2), tint)
	draw_rect(Rect2(-5, -2, 6, 4), Color(tint, 0.4))
