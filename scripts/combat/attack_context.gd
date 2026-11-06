extends RefCounted
## 一发/一次结算；不是碰撞事件，也不是通用伤害框架。
signal valid_damage(attack_id: int, target_id: int, amount: float, origin: int)
static var _sequence: int = 0
static var _settling_targets: Dictionary = {}
const HEALTH: Script = preload("res://scripts/core/health.gd")
var attack_id: int
var origin: int = 0 # 0: 直接攻击；1: 协议二次效果，不可再授权协议。
var parent_attack_id: int = 0
var resolved: bool = false
var generation: int = -1
var requested_damage: float = 0.0
var actual_damage: float = 0.0
var _runtime: WeakRef

func _init() -> void:
	_sequence += 1
	attack_id = _sequence

func bind_runtime(runtime: Node, epoch: int) -> void:
	_runtime = weakref(runtime)
	generation = epoch

func resolve_damage(target: Object, base_damage: float) -> float:
	if resolved:
		return 0.0
	# 在任意外部接口前认领；相同上下文的信号重入也不再结算。
	resolved = true
	return _settle_damage(target, base_damage)

func _settle_damage(target: Object, base_damage: float) -> float:
	if not is_instance_valid(target) or not target.has_method("take_damage"):
		_runtime = null
		return 0.0
	var target_id: int = target.get_instance_id()
	var runtime: Node = _runtime.get_ref() as Node if _runtime != null else null
	# Health.changed 是同步信号；独立上下文重入需等外层完成，避免生命差重复归因。
	if _settling_targets.has(target_id) or (is_instance_valid(runtime) and runtime._settling):
		# 消息参数临时持有self，保证回调中新建即丢弃的上下文也会完成并随后释放。
		call_deferred("_resolve_deferred", weakref(target), base_damage, self)
		return 0.0
	_settling_targets[target_id] = true
	var health: Object = _health_of(target)
	var before: float = float(health.get("current")) if is_instance_valid(health) else 0.0
	var valid_base: bool = is_finite(base_damage) and base_damage > 0.0
	var living: bool = is_instance_valid(health) and not bool(health.get("dead")) and before > 0.0
	var authorized: bool = living and valid_base and target is Node and target.is_in_group("enemies") \
		and is_instance_valid(runtime) and runtime.accepts(self) and not runtime._settling
	var bonus: float = float(runtime.begin_hit(self)) if authorized else 0.0
	requested_damage = base_damage + bonus
	# 唯一伤害调用：保留旧接口，也保留未知旧目标的原始行为。
	target.take_damage(requested_damage)
	if living and valid_base and is_instance_valid(health):
		actual_damage = maxf(0.0, before - float(health.get("current")))
	if is_instance_valid(runtime):
		runtime.finish_hit(self, actual_damage, authorized)
	if actual_damage > 0.0:
		valid_damage.emit(attack_id, target_id, actual_damage, origin)
	_settling_targets.erase(target_id)
	_runtime = null
	return actual_damage

func _resolve_deferred(target_ref: WeakRef, base_damage: float, _keep_alive: RefCounted) -> void:
	var runtime: Node = _runtime.get_ref() as Node if _runtime != null else null
	if _runtime != null and (not is_instance_valid(runtime) or not runtime.active):
		_runtime = null
		return
	_settle_damage(target_ref.get_ref(), base_damage)

func _health_of(target: Object) -> Object:
	# 不要求旧攻击目标实现新接口；真实Actor已有health属性。
	for item: Dictionary in target.get_property_list():
		if item.name == "health":
			var value: Variant = target.get("health")
			return value as Object if value is Object and is_instance_valid(value) and is_instance_of(value, HEALTH) else null
	return null
