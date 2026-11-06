extends Node
## 单局生命组件：只接受有限正伤害；死亡只发送一次。
signal changed(current: float, maximum: float)
signal died

@export var max_health: float = 100.0
var current: float = 100.0
var dead: bool = false

func _ready() -> void:
	reset()

func reset() -> void:
	max_health = maxf(1.0, max_health)
	current = max_health
	dead = false
	changed.emit(current, max_health)

func damage(amount: float) -> bool:
	if dead or not is_finite(amount) or amount <= 0.0:
		return false
	current = maxf(0.0, current - amount)
	dead = current <= 0.0
	changed.emit(current, max_health)
	if dead:
		died.emit()
	return true
