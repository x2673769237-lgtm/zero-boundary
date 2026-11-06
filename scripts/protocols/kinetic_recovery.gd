extends RefCounted
## 一个效果只负责自己的参数与状态转移；不持有场景、目标或资源引用。
var charge_limit: int = 3
var bonus_damage: float = 10.0

func configure(parameters: Dictionary) -> bool:
	var limit: Variant = parameters.get("charge_limit", 3)
	var bonus: Variant = parameters.get("bonus_damage", 10.0)
	if not (limit is int) or int(limit) < 1 or int(limit) > 1000:
		return false
	if not (bonus is float or bonus is int) or not is_finite(float(bonus)) or float(bonus) <= 0.0:
		return false
	charge_limit = int(limit)
	bonus_damage = float(bonus)
	return true

func damage_bonus(charges: int) -> float:
	return bonus_damage if charges >= charge_limit else 0.0

func next_charges(charges: int) -> int:
	return 0 if charges >= charge_limit else mini(charge_limit, charges + 1)
