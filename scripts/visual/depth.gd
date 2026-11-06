extends RefCounted
## 所有立体对象按地面接触点排序，阴影与HUD分别固定于两端。
const FLOOR: int = -3000
const SHADOW: int = -2990
const BASE: int = -2048
const HAND_OFFSET: Vector2 = Vector2(0, -8)

static func at_y(ground_y: float) -> int:
	if not is_finite(ground_y):
		return BASE
	return clampi(BASE + roundi(ground_y), -2900, -64)

static func apply(node: Node2D, ground_y: float) -> void:
	node.z_as_relative = false
	node.z_index = at_y(ground_y)
