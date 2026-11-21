extends CanvasLayer
## Read-only tactical presentation. Game owns input, simulation and pause state.

const INK := Color("d8e7e9")
const MUTED := Color("7d9aab")
const CYAN := Color("56e6de")
const ENERGY_BLUE := Color("62cfff")
const ORANGE := Color("ffad65")
const RED := Color("ff6a65")
const PANEL := Color(0.025, 0.050, 0.070, 0.94)
const EDGE := Color("304957")
const CONTROLS := "WASD 移动 / 鼠标 瞄准 / 左键 射击 / SPACE 冲刺 / 1 步枪 / 2 手枪 / 3 手雷展示 / ESC 暂停"

var _player: Node
var _game: Node
var _root: Control
var _health_text: Label
var _health_bar: ProgressBar
var _health_status: Label
var _ammo_text: Label
var _reserve_text: Label
var _weapon_status: Label
var _weapon_label: Label
var _armor_panel: Control
var _armor_text: Label
var _controls: Label
var _reload_bar: ProgressBar
var _magazine_bar: ProgressBar
var _dash_text: Label
var _dash_bar: ProgressBar
var _enemy_text: Label
var _objective_text: Label
var _time_text: Label
var _overlay: Control
var _overlay_title: Label
var _overlay_kicker: Label
var _overlay_copy: Label
var _overlay_stats: Label
var _continue_button: Button
var _retry_button: Button
var _quit_button: Button
var _last_overlay_mode := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_build_ui()
	_refresh()


func bind(player: Node, game: Node) -> void:
	_player = player
	_game = game
	if is_node_ready():
		_refresh()


func _process(_delta: float) -> void:
	if is_instance_valid(_root):
		_refresh()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "TacticalHUD"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	# Godot's default font uses installed system fallback for Chinese glyphs.
	# No machine-specific font path is referenced or needed by the export.
	_root.add_theme_color_override("font_color", INK)
	_root.add_theme_font_size_override("font_size", 13)

	var brand := _panel(_root, "OperationPanel", Rect2(16, 14, 292, 67))
	_accent(brand, Vector2(0, 0), Vector2(3, 67), CYAN)
	_label(brand, "OperationSerial", "ZB / 01    零界行动", Rect2(16, 8, 252, 16), 10, CYAN)
	_label(brand, "OperationTitle", "禁区掠夺者", Rect2(15, 24, 260, 28), 23)
	_label(brand, "OperationSubtitle", "ZB / COMBAT LINK   /   战术链路已接入", Rect2(16, 51, 252, 12), 9, MUTED)
	_armor_panel = _panel(_root, "ArmorPanel", Rect2(16, 88, 226, 29))
	_armor_text = _label(_armor_panel, "ArmorText", "4 / 装甲", Rect2(10, 5, 206, 19), 11, MUTED)

	var sector := _panel(_root, "SectorPanel", Rect2(-196, 14, 180, 67), true)
	_label(sector, "SectorLabel", "工业禁区  /  SECTOR 07", Rect2(12, 8, 156, 15), 10, MUTED)
	_time_text = _label(sector, "TimeText", "00:00", Rect2(12, 25, 156, 30), 25, INK)
	_time_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label(sector, "TimeLabel", "行动计时", Rect2(12, 37, 70, 17), 11, CYAN)

	var objective := _panel(_root, "ObjectivePanel", Rect2(-196, 96, 180, 102), true)
	_accent(objective, Vector2(0, 0), Vector2(180, 2), ORANGE)
	_label(objective, "ObjectiveLabel", "01 / 当前目标", Rect2(12, 10, 156, 16), 10, ORANGE)
	_label(objective, "ObjectiveTitle", "清除机械哨兵", Rect2(12, 31, 156, 20), 14)
	_enemy_text = _label(objective, "EnemyText", "06", Rect2(12, 54, 60, 36), 30, CYAN)
	_objective_text = _label(objective, "ObjectiveStatus", "剩余威胁\n维持机动，寻找掩体", Rect2(71, 58, 104, 34), 9, MUTED)

	var vital := _panel(_root, "VitalPanel", Rect2(16, -100, 252, 67), false, true)
	_accent(vital, Vector2(0, 0), Vector2(3, 67), CYAN)
	_label(vital, "HealthLabel", "生命体征 / VITAL", Rect2(14, 8, 136, 16), 10, MUTED)
	_health_status = _label(vital, "HealthStatus", "稳定", Rect2(178, 8, 60, 16), 10, CYAN)
	_health_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_health_text = _label(vital, "HealthText", "100 / 100", Rect2(14, 23, 224, 24), 20)
	_health_bar = _bar(vital, "HealthBar", Rect2(14, 51, 224, 6), CYAN)
	for index in range(1, 10):
		_accent(vital, Vector2(14 + index * 22.4, 51), Vector2(2, 6), PANEL)

	var dash := _panel(_root, "DashPanel", Rect2(280, -87, 136, 54), false, true)
	_label(dash, "DashLabel", "SPACE / 战术冲刺", Rect2(11, 8, 116, 14), 10, MUTED)
	_dash_text = _label(dash, "DashText", "就绪", Rect2(11, 22, 116, 18), 13, CYAN)
	_dash_bar = _bar(dash, "DashBar", Rect2(11, 44, 114, 3), CYAN)

	var ammo := _panel(_root, "WeaponPanel", Rect2(-240, -119, 224, 86), true, true)
	_accent(ammo, Vector2(221, 0), Vector2(3, 86), CYAN)
	_weapon_label = _label(ammo, "WeaponLabel", "AR-08 / 突击步枪", Rect2(13, 8, 198, 16), 10, MUTED)
	_ammo_text = _label(ammo, "AmmoText", "30", Rect2(10, 24, 76, 43), 36)
	_reserve_text = _label(ammo, "ReserveText", "/ 120", Rect2(78, 39, 68, 21), 16, MUTED)
	_weapon_status = _label(ammo, "WeaponStatus", "全自动", Rect2(145, 42, 65, 16), 10, CYAN)
	_weapon_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_magazine_bar = _bar(ammo, "MagazineBar", Rect2(13, 69, 198, 5), CYAN)
	_reload_bar = _bar(ammo, "ReloadBar", Rect2(13, 69, 198, 5), ORANGE)
	_reload_bar.visible = false

	var footer := _panel(_root, "ControlStrip", Rect2(16, -26, -16, 20), false, true, true)
	_controls = _label(footer, "Controls", CONTROLS, Rect2(8, 2, 820, 16), 10, MUTED)
	var protocol := _label(footer, "Protocol", "P0 / LIVE", Rect2(-84, 2, 76, 16), 9, CYAN)
	protocol.anchor_left = 1.0
	protocol.anchor_right = 1.0
	protocol.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_build_overlay()


func _build_overlay() -> void:
	_overlay = Control.new()
	_overlay.name = "Overlay"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_overlay)
	var dim := ColorRect.new()
	dim.name = "OverlayDim"
	dim.color = Color(0.012, 0.022, 0.035, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(dim)

	var card := _panel(_overlay, "OverlayCard", Rect2(-218, -155, 436, 310))
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	_accent(card, Vector2(0, 0), Vector2(436, 3), CYAN)
	_label(card, "OverlayNumber", "零 界  /  ZERO BOUNDARY", Rect2(24, 20, 388, 18), 10, MUTED)
	_overlay_kicker = _label(card, "OverlayKicker", "TACTICAL HOLD", Rect2(24, 51, 388, 18), 11, CYAN)
	_overlay_title = _label(card, "OverlayTitle", "战术暂停", Rect2(24, 73, 388, 43), 32)
	_overlay_copy = _label(card, "OverlayCopy", "战场已冻结。调整节奏，准备继续推进。", Rect2(24, 125, 388, 34), 13, MUTED)
	_accent(card, Vector2(24, 170), Vector2(388, 1), EDGE)
	_overlay_stats = _label(card, "OverlayStats", "行动时间 00:00    /    剩余威胁 06", Rect2(24, 183, 388, 20), 12, INK)

	_continue_button = _button(card, "ContinueButton", "继续行动", Rect2(24, 224, 120, 42), CYAN)
	_retry_button = _button(card, "RetryButton", "重新部署", Rect2(158, 224, 120, 42), INK)
	_quit_button = _button(card, "QuitButton", "退出", Rect2(292, 224, 120, 42), MUTED)
	_continue_button.pressed.connect(_continue_game)
	_retry_button.pressed.connect(_restart_game)
	_quit_button.pressed.connect(_quit_game)
	_label(card, "OverlayHint", "ESC 返回战场  /  重新部署将开启一局新行动", Rect2(24, 283, 388, 16), 10, MUTED)
	_overlay.visible = false


func _refresh() -> void:
	if not is_instance_valid(_game) or not is_instance_valid(_player):
		return
	var equipment := _player.get_node_or_null("VisualController/ArmorEquipment")
	_armor_panel.visible = equipment != null and equipment.has_method("get_display_name") and not equipment.get_display_name().is_empty()
	if _armor_panel.visible:
		_armor_text.text = "4 切换装甲 / " + equipment.get_display_name()
		if equipment.has_vanguard_tryout():
			_armor_text.text += " / 5 还原" if equipment.is_vanguard_tryout_active() else " / 5 试装"
	var health: Node = _player.get("health")
	var weapon: Node = _player.get("weapon")
	if not is_instance_valid(health) or not is_instance_valid(weapon):
		return
	var state: Object = weapon.get("state")
	var config: Object = weapon.get("config")
	if state == null or config == null:
		return
	var display_name: Variant = config.get("display_name")
	_weapon_label.text = display_name if display_name is String and not display_name.is_empty() else "AR-08 / 突击步枪"
	if weapon.has_method("get_grip_profile") and weapon.get_grip_profile() == "one_handed":
		_weapon_label.text += " · 单手"

	var current := maxf(0.0, float(health.get("current")))
	var maximum := maxf(1.0, float(health.get("max_health")))
	var fraction := clampf(current / maximum, 0.0, 1.0)
	_health_text.text = "%03d / %03d" % [ceili(current), ceili(maximum)]
	_health_bar.value = fraction * 100.0
	var health_color := RED if fraction <= 0.25 else (ORANGE if fraction <= 0.5 else CYAN)
	(_health_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = health_color
	_health_status.text = "危险" if fraction <= 0.25 else ("受损" if fraction <= 0.5 else "稳定")
	_health_status.add_theme_color_override("font_color", health_color)

	var ammo := maxi(0, int(state.get("ammo")))
	var reserve := maxi(0, int(state.get("reserve")))
	var capacity := maxi(1, int(config.get("magazine_size")))
	# Older HUD fixtures without this field continue to present normal firearms.
	var can_fire_value: Variant = config.get("can_fire")
	var can_fire: bool = can_fire_value if can_fire_value is bool else true
	var uses_energy := bool(config.get("uses_energy"))
	var action_hint := ""
	if _game.has_node("EnergySupply"):
		action_hint = " / E 能量补给"
	elif can_fire and not uses_energy:
		action_hint = " / R 换弹"
	var visual := _player.get_node_or_null("VisualController")
	var size_hint := ""
	if is_instance_valid(visual) and visual.has_method("get_display_scale"):
		size_hint = " / -/+ 体型 %d%%" % roundi(visual.get_display_scale() * 100.0)
	_controls.text = CONTROLS + action_hint + size_hint
	_ammo_text.text = "%02d" % ammo
	_reserve_text.text = "/ %03d" % reserve
	_magazine_bar.value = float(ammo) / float(capacity) * 100.0
	if not can_fire:
		_ammo_text.text = "—"
		_reserve_text.text = ""
		_ammo_text.add_theme_color_override("font_color", MUTED)
		_magazine_bar.visible = false
		_reload_bar.visible = false
		_weapon_status.text = "持物展示"
		_weapon_status.add_theme_color_override("font_color", CYAN)
	elif uses_energy:
		_refresh_energy(state)
	else:
		_refresh_reload(state, config, ammo, reserve)

	var cooldown := maxf(0.0, float(_player.get("dash_cooldown_remaining")))
	_dash_text.text = "冷却 %.1fs" % cooldown if cooldown > 0.0 else "就绪  /  READY"
	_dash_text.add_theme_color_override("font_color", MUTED if cooldown > 0.0 else CYAN)
	# A full strip means ready. The numeric countdown is authoritative.
	_dash_bar.value = 100.0 if cooldown <= 0.0 else 0.0
	var remaining := maxi(0, int(_game.get("remaining")))
	var elapsed := maxf(0.0, float(_game.get("elapsed")))
	var clock := _format_time(elapsed)
	_enemy_text.text = "%02d" % remaining
	_time_text.text = clock
	_objective_text.text = "剩余威胁\n维持机动，寻找掩体" if remaining > 0 else "目标已清除\n区域扫描完成"
	_refresh_overlay(String(_game.get("status")), remaining, clock)


func _refresh_energy(state: Object) -> void:
	var status: String = state.get_energy_status()
	var color := ENERGY_BLUE
	var charging := status == "charging" and not bool(state.get("disabled"))
	_magazine_bar.visible = not charging
	_reload_bar.visible = charging
	if bool(state.get("disabled")):
		_weapon_status.text = "武器离线"
		color = MUTED
	elif charging:
		var duration: float = maxf(0.01, float(state.get("charge_total")))
		var remaining: float = maxf(0.0, float(state.get("charge_remaining")))
		_reload_bar.value = clampf(1.0 - remaining / duration, 0.0, 1.0) * 100.0 if remaining > 0.0 else 0.0
		_weapon_status.text = "补能 %.1fs" % remaining
		color = ORANGE
	elif status == "empty":
		_weapon_status.text = "能量耗尽"
		color = RED
	else:
		_weapon_status.text = "能量就绪"
	(_magazine_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = ENERGY_BLUE
	_ammo_text.add_theme_color_override("font_color", color)
	_weapon_status.add_theme_color_override("font_color", color)


func _refresh_reload(state: Object, config: Object, ammo: int, reserve: int) -> void:
	var reloading := bool(state.get("reloading"))
	var reload_remaining := maxf(0.0, float(state.get("reload_remaining")))
	_ammo_text.add_theme_color_override("font_color", ORANGE if ammo <= 5 else INK)
	(_magazine_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = CYAN
	_magazine_bar.visible = not reloading
	_reload_bar.visible = reloading
	if reloading:
		# Read the duration captured by this reload, not mutable next-reload tuning.
		var duration_value: Variant = state.get("reload_total")
		var reload_total: float = 0.0
		if duration_value is float or duration_value is int:
			reload_total = float(duration_value)
		if not is_finite(reload_total) or reload_total <= 0.0:
			# Compatibility for older presentation fixtures without reload_total.
			duration_value = config.get("reload_duration")
			reload_total = 1.4
			if duration_value is float or duration_value is int:
				if is_finite(float(duration_value)):
					reload_total = maxf(0.01, float(duration_value))
		_reload_bar.value = clampf(1.0 - reload_remaining / reload_total, 0.0, 1.0) * 100.0
		_weapon_status.text = "装填 %.1fs" % reload_remaining
	else:
		_weapon_status.text = "R 换弹" if ammo == 0 and reserve > 0 else ("弹药耗尽" if ammo == 0 else "全自动")
	_weapon_status.add_theme_color_override("font_color", ORANGE if reloading or ammo <= 5 else CYAN)


func _refresh_overlay(status: String, remaining: int, clock: String) -> void:
	var mode := status if status != "active" else ("paused" if get_tree().paused else "")
	_overlay.visible = not mode.is_empty()
	if mode.is_empty():
		_last_overlay_mode = ""
		return
	_overlay_stats.text = "行动时间 %s    /    剩余威胁 %02d" % [clock, remaining]
	_continue_button.visible = mode == "paused"
	if mode == "dead":
		_overlay_kicker.text = "OPERATOR OFFLINE  /  连接丢失"
		_overlay_kicker.add_theme_color_override("font_color", RED)
		_overlay_title.text = "信号中断"
		_overlay_copy.text = "生命体征归零。重新部署，再次突破禁区。"
	elif mode == "cleared":
		_overlay_kicker.text = "SECTOR SECURED  /  任务完成"
		_overlay_kicker.add_theme_color_override("font_color", CYAN)
		_overlay_title.text = "区域肃清"
		_overlay_copy.text = "机械哨兵已全部清除。行动记录已确认。"
	else:
		_overlay_kicker.text = "TACTICAL HOLD  /  行动挂起"
		_overlay_kicker.add_theme_color_override("font_color", CYAN)
		_overlay_title.text = "战术暂停"
		_overlay_copy.text = "战场已冻结。调整节奏，准备继续推进。"
	_retry_button.position.x = 158.0 if mode == "paused" else 24.0
	_retry_button.size.x = 120.0 if mode == "paused" else 186.0
	_quit_button.position.x = 292.0 if mode == "paused" else 226.0
	_quit_button.size.x = 120.0 if mode == "paused" else 186.0
	var hint: Label = _overlay.find_child("OverlayHint", true, false)
	hint.text = "ESC 返回战场  /  重新部署将开启一局新行动" if mode == "paused" else "重新部署将重置生命、弹药与本局敌人"
	# Focus only on state transitions, so keyboard navigation remains stable.
	if mode != _last_overlay_mode:
		if mode == "paused":
			_continue_button.grab_focus()
		else:
			_retry_button.grab_focus()
	_last_overlay_mode = mode


func _continue_game() -> void:
	if is_instance_valid(_game) and String(_game.get("status")) == "active" and get_tree().paused:
		_game.call("toggle_pause")


func _restart_game() -> void:
	if is_instance_valid(_game):
		_game.call("restart")


func _quit_game() -> void:
	if is_instance_valid(_game):
		_game.call("quit_game")


func _format_time(seconds: float) -> String:
	var whole := maxi(0, int(seconds))
	return "%02d:%02d" % [whole / 60, whole % 60]


func _panel(parent: Control, node_name: String, rect: Rect2, right: bool = false, bottom: bool = false, full_width: bool = false) -> Panel:
	var panel := Panel.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	panel.position = rect.position
	panel.size = rect.size
	if right:
		panel.anchor_left = 1.0
		panel.anchor_right = 1.0
	if bottom:
		panel.anchor_top = 1.0
		panel.anchor_bottom = 1.0
	if full_width:
		panel.anchor_right = 1.0
		panel.offset_right = rect.size.x
	panel.add_theme_stylebox_override("panel", _box(PANEL, EDGE, 1))
	return panel


func _label(parent: Control, node_name: String, text: String, rect: Rect2, font_size: int = 13, color: Color = INK) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.5))
	label.add_theme_constant_override("shadow_offset_y", 1)
	parent.add_child(label)
	return label


func _accent(parent: Control, position: Vector2, size: Vector2, color: Color) -> void:
	var line := ColorRect.new()
	line.position = position
	line.size = size
	line.color = color
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


func _bar(parent: Control, node_name: String, rect: Rect2, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.name = node_name
	bar.position = rect.position
	bar.size = rect.size
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.add_theme_font_size_override("font_size", 1)
	bar.value = 100.0
	bar.add_theme_stylebox_override("background", _box(Color("172a36")))
	bar.add_theme_stylebox_override("fill", _box(color))
	parent.add_child(bar)
	bar.size = rect.size
	return bar


func _button(parent: Control, node_name: String, text: String, rect: Rect2, color: Color) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.position = rect.position
	button.size = rect.size
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", color)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_pressed_color", CYAN)
	button.add_theme_stylebox_override("normal", _box(Color("142733"), EDGE, 1))
	button.add_theme_stylebox_override("hover", _box(Color("24434c"), CYAN, 1))
	button.add_theme_stylebox_override("pressed", _box(Color("0b1720"), CYAN, 1))
	button.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, color, 1))
	parent.add_child(button)
	return button


func _box(background: Color, border: Color = Color.TRANSPARENT, width: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(width)
	return style


