extends SceneTree
func _initialize() -> void:
	var exists: bool = ResourceLoader.exists("res://resources/protocols/kinetic_recovery.tres")
	print("M03 RESOURCE CONTRACT: 1 checks, %d failures" % (0 if exists else 1))
	if not exists:
		push_error("FAIL: kinetic_recovery definition missing before implementation")
	quit(0 if exists else 1)
