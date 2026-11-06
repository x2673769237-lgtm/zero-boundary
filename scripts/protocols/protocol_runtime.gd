extends Node
## 单局、单槽。攻击只弱引用本节点，装备代次阻止旧弹继承新装备。
signal changed
var owned: Dictionary = {}
var equipped: Resource
var charges: int = 0
var generation: int = 0
var active: bool = true
var _effect: RefCounted
var _settling: bool = false

func acquire(definition: Resource) -> bool:
	if not active or definition == null or not definition.has_method("is_valid") or not definition.is_valid():
		return false
	if owned.has(definition.id):
		return false
	owned[definition.id] = definition
	changed.emit()
	return true

func equip(id: StringName) -> bool:
	if not active or not owned.has(id) or equipped != null or _settling:
		return false
	var definition: Resource = owned[id]
	if not definition.is_valid():
		return false
	var candidate: RefCounted = definition.effect_script.new()
	if not candidate.has_method("configure") or not candidate.has_method("damage_bonus") or not candidate.has_method("next_charges"):
		return false
	if not candidate.configure(definition.parameters):
		return false
	equipped = definition
	_effect = candidate
	charges = 0
	generation += 1
	changed.emit()
	return true

func unequip() -> bool:
	if equipped == null:
		return false
	equipped = null
	_effect = null
	charges = 0
	generation += 1
	changed.emit()
	return true

func reset() -> void:
	active = false
	owned.clear()
	equipped = null
	_effect = null
	charges = 0
	generation += 1
	changed.emit()

func create_attack(origin: int = 0) -> RefCounted:
	var attack: RefCounted = preload("res://scripts/combat/attack_context.gd").new()
	attack.origin = origin
	if active and equipped != null and origin == 0:
		attack.bind_runtime(self, generation)
	return attack

func accepts(attack: RefCounted) -> bool:
	return active and equipped != null and _effect != null and attack.origin == 0 \
		and attack.generation == generation

func begin_hit(attack: RefCounted) -> float:
	if not accepts(attack) or _settling:
		return 0.0
	_settling = true
	return float(_effect.damage_bonus(charges))

func finish_hit(attack: RefCounted, actual_damage: float, authorized: bool) -> void:
	# 死亡/清场可能在 take_damage 内同步 reset，绝不恢复已终止的状态。
	if authorized:
		_settling = false
		if actual_damage > 0.0 and accepts(attack):
			charges = int(_effect.next_charges(charges))
			changed.emit()

func _exit_tree() -> void:
	reset()
