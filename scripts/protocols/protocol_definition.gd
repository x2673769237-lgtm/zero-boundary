extends Resource
## 仅静态配置，临时层数与装备状态只存在于 ProtocolRuntime。
@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var protocol_type: StringName = &"hit_charge"
@export var trigger: StringName = &"valid_direct_damage"
@export var parameters: Dictionary = {}
@export var allow_duplicate_equip: bool = false
@export var effect_script: Script

func is_valid() -> bool:
	if id.is_empty() or display_name.is_empty() or effect_script == null or not effect_script.can_instantiate():
		return false
	var base: StringName = effect_script.get_instance_base_type()
	return (base == &"RefCounted" or ClassDB.is_parent_class(base, &"RefCounted")) \
		and protocol_type == &"hit_charge" and trigger == &"valid_direct_damage"
