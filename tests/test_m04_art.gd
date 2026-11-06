extends SceneTree
## M04.1 boundary tests: real scene, real controls and the original occlusion code.

const SCENE_PATH: String = "res://scenes/art_preview.tscn"
const MANIFEST_PATH: String = "res://art/m04/manifest.json"
const SCRIPT_PATH: String = "res://scripts/art/art_preview.gd"
const CARGO_PATH: String = "res://scripts/world/cargo_visual.gd"
# Hand-checked against the approved M04.0 audit and existing arena, not the preview.
const CARGO_FIXTURES: Array = [
	[352, 256, 128, 160, 32, -1632],
	[352, 544, 128, 128, 38, -1376],
	[672, 384, 192, 128, 34, -1536],
	[960, 256, 96, 192, 42, -1600],
	[1120, 576, 192, 96, 32, -1376],
	[640, 96, 128, 96, 36, -1856],
	[896, 704, 96, 128, 40, -1216],
]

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

func _run() -> void:
	# No preload: absent deliverables must produce an ordinary RED, not a parse error.
	for path: String in [SCENE_PATH, MANIFEST_PATH, SCRIPT_PATH]:
		check(FileAccess.file_exists(path), "M04.1 deliverable exists: " + path)
	if failures > 0:
		_finish()
		return
	var parser := JSON.new()
	check(parser.parse(FileAccess.get_file_as_string(MANIFEST_PATH)) == OK, "manifest is valid JSON")
	check(parser.data is Dictionary, "manifest root is an object")
	if failures > 0:
		_finish()
		return
	var data: Dictionary = parser.data
	_test_manifest(data)
	if failures > 0:
		_finish()
		return
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	check(packed != null, "standalone preview loads as a scene")
	if packed == null:
		_finish()
		return
	var baseline_nodes: int = get_node_count()
	var baseline_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var preview: Node = packed.instantiate()
	root.add_child(preview)
	await process_frame
	var required: bool = true
	for method: String in ["get_contract", "validate_contract", "select_cargo", "set_case", "set_guides", "set_neon"]:
		check(preview.has_method(method), "preview public method: " + method)
		required = required and preview.has_method(method)
	if not required:
		preview.queue_free()
		await process_frame
		_finish()
		return
	check(preview.get_contract() == data, "preview consumes the delivered manifest without fallback")
	check(preview.cargo_index == 0 and preview.case_index == 0, "preview starts with first cargo and north case")
	check(preview.guides_enabled and preview.neon_enabled, "engineering guides and neon sample start enabled")
	_test_validation(preview, data)
	_test_isolation(preview)
	await _test_cargo_and_occlusion(preview, data)
	await _test_controls(preview)
	var observer_position: Vector2 = preview.observer.global_position
	Input.action_press("move_up")
	Input.action_press("shoot")
	await physics_frame
	await physics_frame
	Input.action_release("move_up")
	Input.action_release("shoot")
	check(preview.observer.global_position == observer_position and get_nodes_in_group("projectiles").is_empty(), "gameplay actions cannot move the display proxy or spawn combat objects")
	_test_isolation(preview)
	var old_index: int = preview.cargo_index
	check(not preview.select_cargo(-1) and not preview.select_cargo(7) and preview.cargo_index == old_index, "invalid cargo indices are rejected without changing selection")
	var old_case: int = preview.case_index
	check(not preview.set_case(-1) and not preview.set_case(3) and preview.case_index == old_case, "invalid case indices are rejected without changing selection")
	var weak_preview: WeakRef = weakref(preview)
	var weak_cargo: WeakRef = weakref(preview.cargo)
	var weak_observer: WeakRef = weakref(preview.observer)
	preview.queue_free()
	await process_frame
	await process_frame
	check(weak_preview.get_ref() == null and weak_cargo.get_ref() == null and weak_observer.get_ref() == null, "freeing preview releases cargo and observer")
	check(get_node_count() == baseline_nodes, "freeing preview leaves no live nodes in the scene tree")
	check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) == baseline_orphans, "preview switching and release create no orphan nodes")
	_finish()

func _test_manifest(data: Dictionary) -> void:
	check(data.get("schema_version") == 1 and data.get("stage") == "M04.1" and data.get("status") == "engineering_preview", "manifest identifies the engineering preview stage")
	check(data.get("grid_size") == 32 and _same_numbers(data.get("logical_viewport"), [960, 540]) and _same_numbers(data.get("default_window"), [1280, 720]), "manifest preserves the approved grid and display dimensions")
	var actors: Variant = data.get("actors")
	check(actors is Array and actors.size() == 2, "manifest describes exactly the two existing actor silhouettes")
	if actors is Array and actors.size() == 2:
		for fixture: Array in [["player", [-13, -28, 26, 30], 9], ["sentinel", [-16, -31, 33, 34], 12]]:
			var actor: Dictionary = _find_id(actors, fixture[0])
			check(_same_numbers(actor.get("canvas"), [48, 48]) and _same_numbers(actor.get("anchor"), [24, 36]) and _same_numbers(actor.get("body_rect"), fixture[1]) and actor.get("collision_radius") == fixture[2], "actor canvas retains original silhouette and collision: " + str(fixture[0]))
	var weapon: Variant = data.get("weapon")
	check(weapon is Dictionary and _same_numbers(weapon.get("canvas"), [64, 16]) and _same_numbers(weapon.get("anchor"), [8, 8]) and _same_numbers(weapon.get("hand_offset"), [0, -8]), "weapon canvas retains hand and rotation anchors")
	var cargos: Variant = data.get("cargo")
	check(cargos is Array and cargos.size() == 7, "manifest describes all seven original cargo variants")
	if cargos is Array and cargos.size() == 7:
		for index: int in range(7):
			var fixture: Array = CARGO_FIXTURES[index]
			var entry: Variant = cargos[index]
			check(entry is Dictionary, "cargo entry is an object: %d" % index)
			if not entry is Dictionary:
				continue
			check(entry.get("id") == "cargo_%02d" % (index + 1) and _same_numbers(entry.get("footprint"), fixture.slice(0, 4)) and entry.get("height") == fixture[4], "cargo manifest retains original position, footprint and height: %d" % index)
			var canvas: Variant = entry.get("canvas")
			var anchor: Variant = entry.get("anchor")
			var valid_arrays: bool = canvas is Array and anchor is Array and canvas.size() == 2 and anchor.size() == 2
			check(valid_arrays, "cargo has a two-axis canvas and anchor: %d" % index)
			if valid_arrays:
				# The left roof projects six pixels beyond a centered ground footprint.
				check(anchor[0] == canvas[0] * 0.5 and anchor[1] == canvas[1] and anchor[0] - fixture[2] * 0.5 - 6 >= 0 and anchor[0] + fixture[2] * 0.5 <= canvas[0] and anchor[1] - fixture[3] - fixture[4] >= 0, "cargo canvas contains the full projected volume: %d" % index)
	var walls: Variant = data.get("walls")
	check(walls is Array and walls.size() == 4, "manifest describes all four directional wall modules")
	if walls is Array:
		for fixture: Array in [["north", [64, 32], 34], ["south", [64, 32], 20], ["west", [32, 64], 28], ["east", [32, 64], 28]]:
			var wall: Dictionary = _find_id(walls, fixture[0])
			check(_same_numbers(wall.get("footprint_size"), fixture[1]) and wall.get("height") == fixture[2], "directional wall keeps its existing height: " + str(fixture[0]))
	var planned: Variant = data.get("planned_assets")
	check(planned is Array and planned.size() == 5, "five future asset categories remain explicitly planned")
	if planned is Array:
		var all_planned: bool = true
		for entry: Variant in planned:
			all_planned = all_planned and entry is Dictionary and entry.get("status") == "planned"
		check(all_planned, "engineering preview does not claim completed bitmap assets")
	var palette: Variant = data.get("palette")
	check(palette is Array and palette.size() == 7, "manifest records seven palette roles")
	if palette is Array:
		var valid_palette: bool = true
		for entry: Variant in palette:
			valid_palette = valid_palette and entry is Dictionary and entry.get("id", "") != "" and Color.html_is_valid(str(entry.get("hex", "")))
		check(valid_palette, "palette entries have named roles and valid colors")

func _find_id(entries: Array, id: String) -> Dictionary:
	for entry: Variant in entries:
		if entry is Dictionary and entry.get("id") == id:
			return entry
	return {}

func _same_numbers(actual: Variant, expected: Array) -> bool:
	# JSON numbers are floats; Godot's Array equality distinguishes [1.0] and [1].
	if not actual is Array or actual.size() != expected.size():
		return false
	for index: int in range(expected.size()):
		if not (actual[index] is int or actual[index] is float) or actual[index] != expected[index]:
			return false
	return true

func _test_validation(preview: Node, data: Dictionary) -> void:
	var errors: Variant = preview.validate_contract(data)
	check(errors is PackedStringArray and errors.is_empty(), "validator accepts the shipped contract with a typed empty error list")
	check(not preview.validate_contract(null).is_empty(), "validator rejects a non-object root")
	check(not preview.validate_contract({}).is_empty(), "validator rejects missing required fields")
	var invalid: Dictionary = data.duplicate(true)
	invalid["stage"] = "M04.2"
	check(not preview.validate_contract(invalid).is_empty(), "validator rejects a different stage even with schema version 1")
	invalid = data.duplicate(true)
	invalid.actors[0].canvas = [-48, 48]
	check(not preview.validate_contract(invalid).is_empty(), "validator rejects a negative actor canvas")
	invalid = data.duplicate(true)
	invalid.cargo[0].anchor = [invalid.cargo[0].canvas[0] + 1, 0]
	check(not preview.validate_contract(invalid).is_empty(), "validator rejects an anchor outside its canvas")
	invalid = data.duplicate(true)
	invalid.cargo[0].footprint[2] = -128
	check(not preview.validate_contract(invalid).is_empty(), "validator rejects impossible ground geometry")
	invalid = data.duplicate(true)
	invalid.planned_assets[0].canvas = [0.5, 512]
	check(not preview.validate_contract(invalid).is_empty(), "validator rejects a fractional planned bitmap canvas")
	invalid = data.duplicate(true)
	invalid.palette[0].id = ""
	check(not preview.validate_contract(invalid).is_empty(), "validator rejects an empty palette role")
	invalid = data.duplicate(true)
	invalid.palette[1].id = invalid.palette[0].id
	check(not preview.validate_contract(invalid).is_empty(), "validator rejects duplicate palette roles")

func _test_isolation(preview: Node) -> void:
	var forbidden: PackedStringArray = []
	for node: Node in _nodes(preview):
		var node_name: String = str(node.name)
		var script: Script = node.get_script() as Script
		var script_path: String = script.resource_path if script != null else ""
		if node is Camera2D or node is CollisionObject2D or node_name in ["Health", "Weapon", "Protocols"] or script_path == "res://scripts/core/health.gd" or script_path.begins_with("res://scripts/actors/") or script_path.begins_with("res://scripts/combat/") or script_path.begins_with("res://scripts/protocols/") or node.scene_file_path in ["res://scenes/main.tscn", "res://scenes/player.tscn", "res://scenes/enemy.tscn"]:
			forbidden.append(str(node.get_path()))
	check(forbidden.is_empty(), "preview contains no camera, physics object or combat runtime: " + str(forbidden))
	check(get_nodes_in_group("player").is_empty() and get_nodes_in_group("enemies").is_empty() and get_nodes_in_group("projectiles").is_empty(), "preview creates no real player, enemy or projectile group members")

func _nodes(parent: Node) -> Array[Node]:
	var result: Array[Node] = [parent]
	for child: Node in parent.get_children():
		result.append_array(_nodes(child))
	return result

func _test_cargo_and_occlusion(preview: Node, data: Dictionary) -> void:
	for index: int in range(7):
		check(preview.select_cargo(index) and preview.cargo_index == index, "select cargo variant %d" % index)
		await process_frame
		var cargo: Node2D = preview.cargo as Node2D
		var observer: Node2D = preview.observer as Node2D
		check(cargo != null and observer != null, "selected variant exposes two visual nodes: %d" % index)
		if cargo == null or observer == null:
			continue
		var fixture: Array = CARGO_FIXTURES[index]
		var expected: Rect2 = Rect2(fixture[0], fixture[1], fixture[2], fixture[3])
		check(cargo.get_script().resource_path == CARGO_PATH and cargo.footprint == expected and cargo.height == fixture[4], "preview reuses original CargoVisual with the original footprint: %d" % index)
		check(cargo.position == Vector2(expected.get_center().x, expected.end.y) and cargo.global_position == cargo.position, "canvas display translation preserves the cargo ground anchor: %d" % index)
		check(not cargo.z_as_relative and cargo.z_index == fixture[5], "cargo retains original absolute ground depth: %d" % index)
		var canvas: Array = data.cargo[index].canvas
		check(canvas[0] > expected.size.x and canvas[1] >= expected.size.y + fixture[4], "selected cargo has enough canvas for its raised roof: %d" % index)
		for mode: int in range(3):
			check(preview.set_case(mode) and preview.case_index == mode, "select occlusion case %d for cargo %d" % [mode, index])
			await create_timer(0.35).timeout
			if mode == 1:
				check(observer.global_position.y > expected.end.y and not cargo.occludes_actor(observer.global_position) and observer.z_index > cargo.z_index and cargo.occlusion_alpha > 0.95, "south case restores opaque cargo and foreground observer: %d" % index)
			else:
				check(observer.global_position.y < expected.position.y and cargo.occludes_actor(observer.global_position) and observer.z_index < cargo.z_index and cargo.occlusion_alpha > 0.25 and cargo.occlusion_alpha < 0.65, "north/compare case uses real roof occlusion and fade: %d/%d" % [index, mode])
	var stable_count: int = _nodes(preview).size()
	for index: int in [0, 6, 0, 6, 0]:
		preview.select_cargo(index)
		await process_frame
	check(_nodes(preview).size() == stable_count, "repeated cargo switching does not accumulate visual nodes")
	var has_shadow: bool = false
	for node: Node in _nodes(preview):
		var script: Script = node.get_script() as Script
		if script != null and script.resource_path == "res://scripts/visual/actor_shadow.gd":
			has_shadow = true
	check(has_shadow, "observer reuses the existing ground shadow component")

func _test_controls(preview: Node) -> void:
	var controls: Dictionary = {}
	for control_name: String in ["PreviousCargo", "NextCargo", "NorthCase", "SouthCase", "CompareCase", "GuidesToggle", "NeonToggle"]:
		var control: BaseButton = preview.find_child(control_name, true, false) as BaseButton
		check(control != null, "interactive preview control exists: " + control_name)
		if control == null:
			return
		controls[control_name] = control
	preview.select_cargo(3)
	controls.NextCargo.pressed.emit()
	check(preview.cargo_index == 4, "real next-button signal changes the selected cargo exactly once")
	controls.PreviousCargo.pressed.emit()
	check(preview.cargo_index == 3, "real previous-button signal changes the selected cargo exactly once")
	for entry: Array in [["SouthCase", 1], ["CompareCase", 2], ["NorthCase", 0]]:
		controls[entry[0]].pressed.emit()
		check(preview.case_index == entry[1], "real case-button signal selects its advertised case: " + str(entry[0]))
	preview.set_guides(true)
	controls.GuidesToggle.button_pressed = false
	check(not preview.guides_enabled, "real guide toggle hides engineering guides")
	preview.set_neon(true)
	controls.NeonToggle.button_pressed = false
	check(not preview.neon_enabled, "real neon toggle disables the color sample")
	preview.set_guides(true)
	preview.set_neon(true)
	check(preview.guides_enabled and preview.neon_enabled and controls.GuidesToggle.button_pressed and controls.NeonToggle.button_pressed, "public setters restore state and synchronize their controls")
	for control_name: String in ["PreviousCargo", "NextCargo", "NorthCase", "SouthCase", "CompareCase"]:
		check(controls[control_name].get_signal_connection_list("pressed").size() == 1, "repeated switching retains exactly one button callback: " + control_name)
	await process_frame

func _finish() -> void:
	print("M04 ART: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
