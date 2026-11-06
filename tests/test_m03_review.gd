extends SceneTree
## Independent review probes. Production scripts are never modified here.

const RUNTIME: Script = preload("res://scripts/protocols/protocol_runtime.gd")
const ATTACK: Script = preload("res://scripts/combat/attack_context.gd")
const HEALTH: Script = preload("res://scripts/core/health.gd")
const DEFINITION: Resource = preload("res://resources/protocols/kinetic_recovery.tres")

class Target extends Node:
	var health: Node
	var calls: int = 0
	var amounts: Array[float] = []
	var blocked: bool = false
	func take_damage(amount: float) -> void:
		calls += 1
		amounts.append(amount)
		if not blocked:
			health.damage(amount)

class ForeignHealthTarget extends Node:
	var health: RefCounted = RefCounted.new()
	var calls: int = 0
	var amount: float = 0.0
	func take_damage(value: float) -> void:
		calls += 1
		amount = value

class NodeEffect extends Node:
	static var last_created_id: int = 0
	func _init() -> void:
		last_created_id = get_instance_id()
	func configure(_parameters: Dictionary) -> bool:
		return true
	func damage_bonus(_charges: int) -> float:
		return 0.0
	func next_charges(charges: int) -> int:
		return charges + 1

class ResourceEffect extends Resource:
	func configure(_parameters: Dictionary) -> bool:
		return true
	func damage_bonus(charges: int) -> float:
		return 5.0 if charges == 1 else 0.0
	func next_charges(charges: int) -> int:
		return 1 if charges == 0 else 0

var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures += 1
		push_error("FAIL: " + label)

func _runtime() -> Node:
	var runtime: Node = RUNTIME.new()
	root.add_child(runtime)
	check(runtime.acquire(DEFINITION) and runtime.equip(&"kinetic_recovery"), "review runtime obtains and equips protocol")
	return runtime

func _target(value: float = 1000.0) -> Target:
	var target := Target.new()
	root.add_child(target)
	target.add_to_group("enemies")
	target.health = HEALTH.new()
	target.health.max_health = value
	target.add_child(target.health)
	return target

func _test_core() -> void:
	var runtime: Node = _runtime()
	var target: Target = _target()
	var changes: Array[int] = [0]
	target.health.changed.connect(func(_current: float, _maximum: float) -> void: changes[0] += 1)
	for index: int in range(4):
		var attack: RefCounted = runtime.create_attack()
		var expected: float = 35.0 if index == 3 else 25.0
		check(attack.resolve_damage(target, 25.0) == expected, "review direct hit %d has correct actual damage" % (index + 1))
		check(attack.resolve_damage(target, 25.0) == 0.0, "review same context cannot settle twice")
	check(target.amounts == [25.0, 25.0, 25.0, 35.0] and changes[0] == 4 and runtime.charges == 0, "review fourth bonus uses a single original Health entry")
	target.blocked = true
	check(runtime.create_attack().resolve_damage(target, 25.0) == 0.0 and runtime.charges == 0, "review blocked effective damage does not charge")
	target.blocked = false
	var child: RefCounted = runtime.create_attack(1)
	child.parent_attack_id = 123
	check(child.resolve_damage(target, 25.0) == 25.0 and runtime.charges == 0, "review secondary origin cannot charge")
	var early: RefCounted = runtime.create_attack()
	runtime.unequip()
	runtime.equip(&"kinetic_recovery")
	check(early.resolve_damage(target, 25.0) == 25.0 and runtime.charges == 0, "review unequip and equip invalidate in-flight generation")
	var same: RefCounted = runtime.create_attack()
	var duplicate: Array[float] = [-1.0]
	target.health.changed.connect(func(_c: float, _m: float) -> void: duplicate[0] = same.resolve_damage(target, 25.0), CONNECT_ONE_SHOT)
	check(same.resolve_damage(target, 25.0) == 25.0 and duplicate[0] == 0.0 and runtime.charges == 1, "review same-context Health signal reentry is rejected")
	var weak: WeakRef = weakref(runtime)
	var pending: RefCounted = runtime.create_attack()
	runtime.free()
	check(weak.get_ref() == null and pending.resolve_damage(target, 25.0) == 25.0, "review context weak runtime does not retain released tree")
	target.free()

func _test_foreign_health() -> void:
	var target := ForeignHealthTarget.new()
	root.add_child(target)
	var attack: RefCounted = ATTACK.new()
	attack.resolve_damage(target, 25.0)
	check(target.calls == 1 and target.amount == 25.0 and attack.actual_damage == 0.0, "review legacy target with unrelated health object keeps take_damage compatibility")
	target.free()

func _test_nested_direct() -> void:
	var runtime: Node = _runtime()
	var outer: RefCounted = runtime.create_attack()
	var inner: RefCounted = runtime.create_attack()
	var target: Target = _target()
	var nested: Array[float] = [0.0]
	var duplicate: Array[float] = [-1.0]
	target.health.changed.connect(func(_current: float, _maximum: float) -> void:
		nested[0] = inner.resolve_damage(target, 25.0)
		duplicate[0] = inner.resolve_damage(target, 25.0), CONNECT_ONE_SHOT)
	var actual: float = outer.resolve_damage(target, 25.0)
	check(nested[0] == 0.0 and inner.actual_damage == 0.0 and target.calls == 1, "review independent nested direct is deferred and returns zero before settlement")
	check(actual == 25.0 and runtime.charges == 1, "review outer direct damage completes independently of deferred attack")
	await process_frame
	check(duplicate[0] == 0.0, "review duplicate resolution while nested attack pending does not add another attack")
	check(target.calls == 2 and target.health.current == 950.0, "review independent nested direct attacks each reach original Health once")
	check(outer.actual_damage == 25.0 and inner.actual_damage == 25.0, "review independent nested direct damage is attributed once per context")
	check(runtime.charges == 2, "review independent nested direct hits each grant one charge")
	print("REVIEW NESTED OBSERVED outer=%s inner=%s charges=%s" % [outer.actual_damage, inner.actual_damage, runtime.charges])
	runtime.free()
	target.free()

func _test_deferred_boundary() -> void:
	var runtime: Node = _runtime()
	var target: Target = _target()
	for _index: int in range(2):
		runtime.create_attack().resolve_damage(target, 25.0)
	var outer: RefCounted = runtime.create_attack()
	var fourth: RefCounted = runtime.create_attack()
	target.health.changed.connect(func(_c: float, _m: float) -> void: fourth.resolve_damage(target, 25.0), CONNECT_ONE_SHOT)
	outer.resolve_damage(target, 25.0)
	check(runtime.charges == 3 and target.calls == 3, "review nested fourth waits until outer third effective hit commits")
	await process_frame
	check(target.calls == 4 and fourth.actual_damage == 35.0 and target.amounts == [25.0, 25.0, 25.0, 35.0] and runtime.charges == 0, "review deferred fourth consumes bonus in one Health call")
	var doomed: Target = _target()
	var inner: RefCounted = runtime.create_attack()
	var weak: WeakRef = weakref(doomed)
	doomed.health.changed.connect(func(_c: float, _m: float) -> void: inner.resolve_damage(doomed, 25.0), CONNECT_ONE_SHOT)
	runtime.create_attack().resolve_damage(doomed, 25.0)
	doomed.free()
	await process_frame
	check(weak.get_ref() == null and inner.actual_damage == 0.0, "review deferred nested context weakly references a released target")
	check(runtime.charges == 1, "review released deferred target grants no extra charge")
	runtime.free()
	target.free()

func _test_effect_contract() -> void:
	var runtime: Node = RUNTIME.new()
	root.add_child(runtime)
	var malformed: Resource = DEFINITION.duplicate(true)
	malformed.id = &"review_node_effect"
	malformed.effect_script = NodeEffect
	var acquired: bool = runtime.acquire(malformed)
	var equipped: bool = runtime.equip(&"review_node_effect") if acquired else false
	check(not acquired or not equipped, "review Node effect is rejected without equipping")
	var candidate: Object = instance_from_id(NodeEffect.last_created_id) if NodeEffect.last_created_id != 0 else null
	check(candidate == null, "review invalid effect type does not instantiate an orphan Node")
	if is_instance_valid(candidate):
		candidate.free()
	runtime.free()
	var alternate: Resource = DEFINITION.duplicate(true)
	alternate.id = &"review_resource_effect"
	alternate.effect_script = ResourceEffect
	runtime = RUNTIME.new()
	root.add_child(runtime)
	var target: Target = _target()
	check(runtime.acquire(alternate) and runtime.equip(alternate.id), "review alternate Resource-derived effect uses same extension contract")
	runtime.create_attack().resolve_damage(target, 25.0)
	runtime.create_attack().resolve_damage(target, 25.0)
	check(target.amounts == [25.0, 30.0] and runtime.charges == 0, "review alternate effect works without weapon or projectile changes")
	runtime.free()
	target.free()

func _test_transient_deferred() -> void:
	var runtime: Node = _runtime()
	var target: Target = _target()
	var pending: Array[WeakRef] = [null]
	target.health.changed.connect(func(_c: float, _m: float) -> void:
		var context: RefCounted = runtime.create_attack()
		pending[0] = weakref(context)
		context.resolve_damage(target, 25.0), CONNECT_ONE_SHOT)
	runtime.create_attack().resolve_damage(target, 25.0)
	check(pending[0].get_ref() != null and target.calls == 1, "review transient nested context survives until deferred settlement")
	await process_frame
	check(target.calls == 2 and runtime.charges == 2, "review transient nested context executes once after local reference disappears")
	check(pending[0].get_ref() == null, "review deferred completion releases transient context")
	runtime.free()
	target.free()

func _test_scene_lifecycles() -> void:
	var scene: PackedScene = preload("res://scenes/protocol_lab.tscn")
	var game: Node = scene.instantiate()
	root.add_child(game)
	current_scene = game
	var old_runtimes: Array[WeakRef] = []
	var pending: Array[RefCounted] = []
	for round_index: int in range(3):
		game.player.set_physics_process(false)
		for enemy: Node in get_nodes_in_group("enemies"):
			enemy.set_physics_process(false)
		var runtime: Node = game.player.weapon.protocols
		check(runtime.owned.is_empty() and runtime.equipped == null and runtime.charges == 0 and runtime.active, "review real reload %d starts with fresh protocol state" % (round_index + 1))
		check(runtime.changed.get_connections().size() == 1 and game.player.weapon.state.cancelled.get_connections().size() == 1 and game.player.weapon.attack_started.get_connections().size() == 1, "review real reload %d has one listener per production/debug signal" % (round_index + 1))
		runtime.acquire(DEFINITION)
		runtime.equip(&"kinetic_recovery")
		pending.append(runtime.create_attack())
		old_runtimes.append(weakref(runtime))
		if round_index == 0:
			game.player.take_damage(1000.0)
			check(game.status == "dead" and not runtime.active and runtime.owned.is_empty() and runtime.charges == 0, "review actual player death clears all protocol ownership and state")
		elif round_index == 1:
			for enemy: Node in get_nodes_in_group("enemies"):
				enemy.take_damage(1000.0)
			check(game.status == "cleared" and not runtime.active and runtime.owned.is_empty() and runtime.charges == 0, "review actual final enemy clear resets protocol state")
		game.restart()
		await process_frame
		await process_frame
		await physics_frame
		game = current_scene
		check(old_runtimes[-1].get_ref() == null, "review real reload %d frees prior runtime despite retained attack" % (round_index + 1))
	check(game.player.weapon.protocols.changed.get_connections().size() == 1 and game.player.weapon.protocols.owned.is_empty(), "review third replacement keeps one debug binding and no inherited ownership")
	var final_runtime: WeakRef = weakref(game.player.weapon.protocols)
	game.queue_free()
	await process_frame
	check(final_runtime.get_ref() == null and get_nodes_in_group("player").is_empty() and get_nodes_in_group("enemies").is_empty(), "review exiting replacement tree releases runtime and scene actors")
	var no_runtime_held: bool = true
	for previous: WeakRef in old_runtimes:
		no_runtime_held = no_runtime_held and previous.get_ref() == null
	check(no_runtime_held and pending.size() == 3, "review three retained in-flight contexts do not retain old protocol trees")

func _run() -> void:
	_test_core()
	_test_foreign_health()
	await _test_nested_direct()
	await _test_deferred_boundary()
	_test_effect_contract()
	await _test_transient_deferred()
	await _test_scene_lifecycles()
	print("M03 REVIEW: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
