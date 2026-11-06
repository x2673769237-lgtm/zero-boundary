extends "res://scripts/game.gd"
## 独立调试入口：沿用原Game创建原地图/玩家/六名敌人，不改变主入口。
var _protocol_label: Label
var _runtime: Node

func _ready() -> void:
	super._ready()
	_runtime = player.weapon.protocols
	var layer := CanvasLayer.new()
	layer.name = "ProtocolDebug"
	layer.layer = 21
	add_child(layer)
	_protocol_label = Label.new()
	_protocol_label.position = Vector2(326, 16)
	_protocol_label.add_theme_font_size_override("font_size", 11)
	_protocol_label.add_theme_color_override("font_color", Color("83f4df"))
	_protocol_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_protocol_label)
	_runtime.changed.connect(_refresh_protocol)
	player.weapon.attack_started.connect(_on_attack_started)
	_refresh_protocol()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and status == "active" and not get_tree().paused and not restarting:
		var handled: bool = true
		match event.keycode:
			KEY_F6:
				print("M03 LAB acquire=", _runtime.acquire(preload("res://resources/protocols/kinetic_recovery.tres")))
			KEY_F7:
				print("M03 LAB equip=", _runtime.equip(&"kinetic_recovery"))
			KEY_F8:
				print("M03 LAB unequip=", _runtime.unequip())
			_:
				handled = false
		if handled:
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)

func _refresh_protocol() -> void:
	var state_text: String = "未获得"
	if not _runtime.active:
		state_text = "本局结束 · 已清理"
	elif _runtime.equipped != null:
		state_text = "已装备"
	elif _runtime.owned.has(&"kinetic_recovery"):
		state_text = "已获得 · 未装备"
	_protocol_label.text = "M03 试验 / F6 获得  F7 装备  F8 卸载\n动能回收：%s  |  充能 %d/3" % [state_text, _runtime.charges]
	print("M03 LAB state=", state_text, " charges=", _runtime.charges)

func _on_attack_started(context: RefCounted) -> void:
	context.valid_damage.connect(_on_valid_damage, CONNECT_ONE_SHOT)

func _on_valid_damage(id: int, target_id: int, amount: float, origin: int) -> void:
	print("M03 LAB valid_damage attack=", id, " target=", target_id, " actual=", amount, " origin=", origin, " charges=", _runtime.charges)
