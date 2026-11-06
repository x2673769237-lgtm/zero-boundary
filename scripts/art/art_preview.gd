extends Node2D
## Standalone engineering specimen. No gameplay nodes, input actions or camera.

const MANIFEST: String = "res://art/m04/manifest.json"
const CARGO: Script = preload("res://scripts/world/cargo_visual.gd")
const DEPTH: Script = preload("res://scripts/visual/depth.gd")
const SHADOW: Script = preload("res://scripts/visual/actor_shadow.gd")
const OUTLINE: Script = preload("res://scripts/visual/occlusion_outline.gd")
const CYAN := Color("7bf0db")
const INK := Color("d8e7e9")
const MUTED := Color("839ca9")
const ORANGE := Color("ff986c")
const FIXTURES: Array = [
	[352,256,128,160,32], [352,544,128,128,38], [672,384,192,128,34],
	[960,256,96,192,42], [1120,576,192,96,32], [640,96,128,96,36], [896,704,96,128,40]
]

var cargo: Node2D
var observer: Node2D
var cargo_index: int = 0
var case_index: int = 0
var guides_enabled: bool = true
var neon_enabled: bool = true
var _contract: Dictionary = {}
var _canvas: CanvasLayer
var _geometry: Node2D
var _outline: Node2D
var _ui: Control
var _cargo_label: Label
var _case_label: Label
var _guides_toggle: CheckButton
var _neon_toggle: CheckButton
var _ready_ok: bool = false

class BodyProxy extends Node2D:
	var guides: bool = true
	func is_alive() -> bool:
		return true
	func _draw() -> void:
		# Envelope specimen, intentionally not the finished player artwork.
		draw_rect(Rect2(-13, -18, 26, 14), Color("597783"))
		draw_rect(Rect2(-6, -28, 12, 11), Color("9eb5ba"))
		draw_rect(Rect2(-4, -24, 8, 2), Color("7bf0db"))
		draw_rect(Rect2(-8, -4, 6, 6), Color("243846"))
		draw_rect(Rect2(2, -4, 6, 6), Color("243846"))
		if guides:
			draw_circle(Vector2.ZERO, 9.0, Color(0.48,0.94,0.86,0.22))
			draw_line(Vector2(-5,0), Vector2(5,0), Color.WHITE)
			draw_line(Vector2(0,-5), Vector2(0,5), Color.WHITE)

class GeometryGuide extends Node2D:
	var footprint: Rect2
	var image_canvas: Rect2
	var compare: bool = false
	func _draw() -> void:
		draw_rect(footprint, Color(0.78,0.64,0.37,0.75), false, 1.0)
		draw_rect(image_canvas, Color(0.48,0.94,0.86,0.65), false, 1.0)
		var foot := Vector2(footprint.get_center().x, footprint.end.y)
		draw_line(foot - Vector2(8,0), foot + Vector2(8,0), Color.WHITE, 1.0)
		draw_line(foot - Vector2(0,8), foot + Vector2(0,8), Color.WHITE, 1.0)
		if compare:
			draw_rect(footprint, Color(0.48,0.94,0.86,0.07))

func _ready() -> void:
	var json := JSON.new()
	var parse_result: Error = json.parse(FileAccess.get_file_as_string(MANIFEST))
	if parse_result != OK:
		push_error("M04 manifest JSON: " + json.get_error_message())
		get_tree().quit(1)
		return
	var errors: PackedStringArray = validate_contract(json.data)
	if not errors.is_empty():
		push_error("M04 manifest invalid: " + "; ".join(errors))
		get_tree().quit(1)
		return
	_contract = json.data
	_canvas = CanvasLayer.new()
	_canvas.name = "SpecimenCanvas"
	_canvas.layer = 1
	add_child(_canvas)
	cargo = CARGO.new()
	cargo.name = "CargoSpecimen"
	# Set fields before _ready; the object retains its real ground coordinates.
	_apply_cargo_fields(0)
	_canvas.add_child(cargo)
	observer = BodyProxy.new()
	observer.name = "ObserverProxy"
	_canvas.add_child(observer)
	var shadow: Node2D = SHADOW.new()
	shadow.name = "GroundShadow"
	observer.add_child(shadow)
	_outline = OUTLINE.new()
	_outline.name = "OcclusionOutline"
	_outline.occluders = [cargo] as Array[Node2D]
	observer.add_child(_outline)
	cargo.set_observer(observer)
	_geometry = GeometryGuide.new()
	_geometry.name = "GeometryGuide"
	_geometry.z_as_relative = false
	_geometry.z_index = 79
	_canvas.add_child(_geometry)
	_build_ui()
	_ready_ok = true
	select_cargo(0)
	queue_redraw()

func get_contract() -> Dictionary:
	return _contract.duplicate(true)

func _numbers(value: Variant, count: int) -> bool:
	if not value is Array or value.size() != count:
		return false
	for item: Variant in value:
		if not (item is int or item is float) or not is_finite(float(item)):
			return false
	return true

func _exact(value: Variant, expected: Array) -> bool:
	if not _numbers(value, expected.size()):
		return false
	# JSON numbers decode as floats; compare numeric values, not Array element types.
	for i: int in range(expected.size()):
		if float(value[i]) != float(expected[i]):
			return false
	return true

func _sized(entries: Variant, count: int) -> bool:
	if not entries is Array or entries.size() != count:
		return false
	for entry: Variant in entries:
		if not entry is Dictionary:
			return false
	return true

func validate_contract(data: Variant) -> PackedStringArray:
	var errors: PackedStringArray = []
	if not data is Dictionary:
		return PackedStringArray(["Root must be an object"])
	if data.get("schema_version") != 1 or data.get("stage") != "M04.1" or data.get("status") != "engineering_preview":
		errors.append("Unexpected stage/schema/status")
	if data.get("grid_size") != 32 or not _exact(data.get("logical_viewport"), [960,540]) or not _exact(data.get("default_window"), [1280,720]):
		errors.append("Display or grid baseline changed")
	if not _sized(data.get("actors"), 2):
		errors.append("Expected two actor records")
	else:
		for i: int in range(2):
			var actor: Dictionary = data.actors[i]
			var body: Array = [-13,-28,26,30] if i == 0 else [-16,-31,33,34]
			if actor.get("id") != ("player" if i == 0 else "sentinel") or not _exact(actor.get("canvas"), [48,48]) or not _exact(actor.get("anchor"), [24,36]) or not _exact(actor.get("body_rect"), body) or actor.get("collision_radius") != (9 if i == 0 else 12):
				errors.append("Actor envelope/anchor mismatch: %d" % i)
	var weapon: Variant = data.get("weapon")
	if not weapon is Dictionary or not _exact(weapon.get("canvas"), [64,16]) or not _exact(weapon.get("anchor"), [8,8]) or not _exact(weapon.get("hand_offset"), [0,-8]) or weapon.get("body_end_x") != 30 or weapon.get("flash_end_x") != 42:
		errors.append("Weapon anchor contract mismatch")
	if not _sized(data.get("cargo"), 7):
		errors.append("Expected seven cargo records")
	else:
		for i: int in range(7):
			var item: Dictionary = data.cargo[i]
			var f: Array = FIXTURES[i]
			if item.get("id") != "cargo_%02d" % (i+1) or not _exact(item.get("footprint"), f.slice(0,4)) or item.get("height") != f[4]:
				errors.append("Original cargo geometry changed: %d" % i)
			if not _numbers(item.get("canvas"), 2) or not _numbers(item.get("anchor"), 2):
				errors.append("Invalid cargo canvas/anchor: %d" % i)
				continue
			var size: Array = item.canvas
			var anchor: Array = item.anchor
			if size[0] <= 0 or size[1] <= 0 or fmod(float(size[0]),32.0) != 0 or fmod(float(size[1]),32.0) != 0 or anchor != [size[0]*0.5,size[1]] or anchor[0]-float(f[2])*0.5-6 < 0 or anchor[0]+float(f[2])*0.5 > size[0] or anchor[1]-f[3]-f[4] < 0:
				errors.append("Cargo canvas clips the original volume: %d" % i)
	if not _sized(data.get("walls"), 4):
		errors.append("Expected four wall records")
	else:
		var sides: Array = ["north","south","west","east"]
		var heights: Array = [34,20,28,28]
		for i: int in range(4):
			var wall: Dictionary = data.walls[i]
			if wall.get("id") != sides[i] or wall.get("height") != heights[i] or not _exact(wall.get("footprint_size"), [64,32] if i < 2 else [32,64]) or not _exact(wall.get("canvas"), [96,96]):
				errors.append("Wall module mismatch: %d" % i)
	if not _sized(data.get("palette"), 7):
		errors.append("Expected seven palette roles")
	else:
		var palette_ids: Dictionary = {}
		for item: Dictionary in data.palette:
			if not item.get("id") is String or not item.get("hex") is String or not Color.html_is_valid(item.hex):
				errors.append("Invalid palette color")
				continue
			if item.id.is_empty() or palette_ids.has(item.id):
				errors.append("Palette roles must be nonempty and unique")
			palette_ids[item.id] = true
	if not _sized(data.get("planned_assets"), 5):
		errors.append("Expected five planned asset records")
	else:
		var ids: Dictionary = {}
		for item: Dictionary in data.planned_assets:
			if item.get("status") != "planned" or not item.get("id") is String or not item.get("path") is String or not _numbers(item.get("canvas"),2):
				errors.append("Invalid planned asset")
				continue
			if item.id.is_empty() or ids.has(item.id) or not item.path.begins_with("res://art/m04/") or ".." in item.path or not item.path.ends_with(".png") or item.canvas[0] <= 0 or item.canvas[1] <= 0 or floorf(float(item.canvas[0])) != float(item.canvas[0]) or floorf(float(item.canvas[1])) != float(item.canvas[1]):
				errors.append("Invalid planned asset path/size/id")
			ids[item.id] = true
	return errors

func _apply_cargo_fields(index: int) -> void:
	var item: Dictionary = _contract.cargo[index]
	var f: Array = item.footprint
	cargo.footprint = Rect2(f[0],f[1],f[2],f[3])
	cargo.height = item.height
	cargo.cargo_index = index
	cargo.position = Vector2(f[0]+f[2]*0.5, f[1]+f[3])
	DEPTH.apply(cargo, cargo.position.y)
	_canvas.transform = Transform2D(0.0, Vector2(232,384) - cargo.position)
	cargo.queue_redraw()

func select_cargo(index: int) -> bool:
	if not _ready_ok or index < 0 or index >= 7:
		return false
	cargo_index = index
	_apply_cargo_fields(index)
	var item: Dictionary = _contract.cargo[index]
	_geometry.footprint = cargo.footprint
	_geometry.image_canvas = Rect2(cargo.position - Vector2(item.anchor[0],item.anchor[1]), Vector2(item.canvas[0],item.canvas[1]))
	set_case(case_index)
	_cargo_label.text = "C-%02d   %d×%d / H%d   |   画布 %d×%d" % [index+1,cargo.footprint.size.x,cargo.footprint.size.y,cargo.height,item.canvas[0],item.canvas[1]]
	return true

func set_case(index: int) -> bool:
	if not _ready_ok or index < 0 or index > 2:
		return false
	case_index = index
	var feet: Vector2 = Vector2(cargo.footprint.get_center().x, cargo.footprint.position.y-10)
	if index == 1:
		feet.y = cargo.footprint.end.y+15
	observer.position = feet
	DEPTH.apply(observer, feet.y)
	_geometry.compare = index == 2
	_geometry.queue_redraw()
	_case_label.text = ["北侧 / 原遮挡算法 → 0.48透明 + 玩家轮廓", "南侧 / 原地面Y排序 → 玩家在前 + 箱体不透明", "透明对照 / 原几何与画布叠加；无额外碰撞"][index]
	for i: int in range(3):
		var control: Button = _ui.find_child(["NorthCase","SouthCase","CompareCase"][i], true, false) as Button
		control.modulate = Color.WHITE if i == index else Color("8b9ca4")
	return true

func set_guides(enabled: bool) -> void:
	guides_enabled = enabled
	if is_instance_valid(_geometry):
		_geometry.visible = enabled
	if is_instance_valid(observer):
		observer.guides = enabled
		observer.queue_redraw()
	if is_instance_valid(_guides_toggle):
		_guides_toggle.set_pressed_no_signal(enabled)
	queue_redraw()

func set_neon(enabled: bool) -> void:
	neon_enabled = enabled
	if is_instance_valid(_neon_toggle):
		_neon_toggle.set_pressed_no_signal(enabled)
	queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or not _ready_ok:
		return
	match event.keycode:
		KEY_LEFT: select_cargo((cargo_index+6)%7)
		KEY_RIGHT: select_cargo((cargo_index+1)%7)
		KEY_1: set_case(0)
		KEY_2: set_case(1)
		KEY_3: set_case(2)
		KEY_G: set_guides(not guides_enabled)
		KEY_N: set_neon(not neon_enabled)
		_: return
	get_viewport().set_input_as_handled()

func _style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	return style

func _label(text: String, point: Vector2, size: int = 12, color: Color = MUTED) -> Label:
	var label := Label.new()
	label.text = text
	label.position = point
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	_ui.add_child(label)
	return label

func _button(node_name: String, text: String, rect: Rect2, callback: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size",12)
	button.add_theme_color_override("font_color",INK)
	button.add_theme_stylebox_override("normal",_style(Color("172b36"),Color("35535e")))
	button.add_theme_stylebox_override("hover",_style(Color("203d47"),CYAN))
	button.add_theme_stylebox_override("pressed",_style(Color("28535a"),CYAN))
	button.pressed.connect(callback)
	_ui.add_child(button)
	return button

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "PreviewUI"
	layer.layer = 20
	add_child(layer)
	_ui = Control.new()
	_ui.name = "ArtEngineeringUI"
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_ui)
	_label("ZERO BOUNDARY   /   ART ENGINEERING",Vector2(24,16),11,CYAN)
	_label("M04.1  美术工程预览",Vector2(24,34),25,INK)
	_label("960×540  ·  32 PX  ·  1:1 LOGICAL",Vector2(646,24),13,CYAN)
	_label("独立入口 / 无摄像机 / 无战斗运行态",Vector2(664,46),12)
	_label("01 / 原箱体参考 · 8×6地面网格",Vector2(40,90),13,INK)
	_label("02 / 画布、脚底与色彩规格",Vector2(496,90),13,INK)
	_label("PLAYER",Vector2(504,126),10,CYAN)
	_label("SENTINEL",Vector2(614,126),10,ORANGE)
	_label("RIFLE / 独立旋转",Vector2(726,126),10,CYAN)
	_label("48×48 / 脚底24,36",Vector2(496,204),10)
	_label("48×48 / 脚底24,36",Vector2(606,204),10)
	_label("64×16 / 枢轴8,8",Vector2(726,204),10)
	_label("青绿=画布  /  琥珀=原占地  /  十字=脚底",Vector2(40,434),11)
	_cargo_label = _label("",Vector2(40,110),12,CYAN)
	_case_label = _label("",Vector2(40,409),11,INK)
	_label("PALETTE / 低亮环境，协议青绿，危险暖橙",Vector2(496,246),11,CYAN)
	_label("方向：军事工业底色 + 克制霓虹技术标识",Vector2(496,316),12,INK)
	_label("四向墙高：北34 / 南20 / 西28 / 东28",Vector2(496,344),12)
	_label("PNG：五类均为 planned，尚未制作贴图",Vector2(496,370),12,ORANGE)
	_label("当前为程序参考与工程注解，不代表正式美术效果。",Vector2(496,396),11)
	_button("PreviousCargo","‹ 上一个",Rect2(24,466,92,30),func() -> void: select_cargo((cargo_index+6)%7))
	_button("NextCargo","下一个 ›",Rect2(122,466,92,30),func() -> void: select_cargo((cargo_index+1)%7))
	_button("NorthCase","1 箱北",Rect2(230,466,76,30),func() -> void: set_case(0))
	_button("SouthCase","2 箱南",Rect2(312,466,76,30),func() -> void: set_case(1))
	_button("CompareCase","3 对照",Rect2(394,466,76,30),func() -> void: set_case(2))
	_guides_toggle = CheckButton.new()
	_guides_toggle.name = "GuidesToggle"
	_guides_toggle.text = "G 网格/锚点"
	_guides_toggle.position = Vector2(510,464)
	_guides_toggle.focus_mode = Control.FOCUS_NONE
	_guides_toggle.button_pressed = true
	_guides_toggle.toggled.connect(set_guides)
	_ui.add_child(_guides_toggle)
	_neon_toggle = CheckButton.new()
	_neon_toggle.name = "NeonToggle"
	_neon_toggle.text = "N 霓虹示意"
	_neon_toggle.position = Vector2(706,464)
	_neon_toggle.focus_mode = Control.FOCUS_NONE
	_neon_toggle.button_pressed = true
	_neon_toggle.toggled.connect(set_neon)
	_ui.add_child(_neon_toggle)
	_label("← → 切换七箱   /   1 2 3 视图   /   G 辅助线   /   N 色彩注解",Vector2(24,512),11)
	_label("M04.1  /  SPECIMEN ONLY",Vector2(738,512),10,CYAN)

func _draw() -> void:
	draw_rect(Rect2(0,0,960,540),Color("08131c"))
	draw_rect(Rect2(24,78,432,374),Color("101f29"))
	draw_rect(Rect2(480,78,456,374),Color("101f29"))
	draw_rect(Rect2(24,78,432,2),CYAN)
	draw_rect(Rect2(480,78,456,2),Color("35535e"))
	for y: int in range(6):
		for x: int in range(8):
			draw_rect(Rect2(104+x*32,192+y*32,32,32),Color("1c2a34") if (x+y)%2 == 0 else Color("202e37"))
	if guides_enabled:
		for x: int in range(9):
			draw_line(Vector2(104+x*32,192),Vector2(104+x*32,384),Color("3a505a"))
		for y: int in range(7):
			draw_line(Vector2(104,192+y*32),Vector2(360,192+y*32),Color("3a505a"))
	for i: int in range(2):
		var anchor := Vector2(532+i*110,188)
		draw_rect(Rect2(anchor-Vector2(24,36),Vector2(48,48)),Color("182e3b"))
		var body: Rect2 = Rect2(-13,-28,26,30) if i == 0 else Rect2(-16,-31,33,34)
		draw_rect(Rect2(anchor+body.position,body.size),Color("597783") if i == 0 else Color("b4a18c"))
		if guides_enabled:
			draw_rect(Rect2(anchor-Vector2(24,36),Vector2(48,48)),CYAN,false)
			draw_line(anchor-Vector2(6,0),anchor+Vector2(6,0),Color.WHITE)
			draw_line(anchor-Vector2(0,6),anchor+Vector2(0,6),Color.WHITE)
	draw_rect(Rect2(736,168,64,16),Color("182e3b"))
	draw_rect(Rect2(746,173,28,6),Color("738992"))
	if guides_enabled:
		draw_rect(Rect2(736,168,64,16),CYAN,false)
		draw_line(Vector2(744,164),Vector2(744,188),Color.WHITE)
	if neon_enabled:
		draw_line(Vector2(728,238),Vector2(906,238),CYAN,2)
		draw_rect(Rect2(886,167,5,19),ORANGE)
	if not _contract.is_empty():
		for i: int in range(7):
			draw_rect(Rect2(496+i*60,274,48,24),Color(_contract.palette[i].hex))
	if not _ready_ok:
		draw_string(ThemeDB.fallback_font,Vector2(40,150),"M04 manifest unavailable - inspect console",HORIZONTAL_ALIGNMENT_LEFT,-1,14,ORANGE)
