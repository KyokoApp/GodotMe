extends Control

func _ready() -> void:
	await get_tree().physics_frame
	await get_tree().process_frame
	var guard := get_node_or_null("/root/BootGuard")
	if guard != null and guard.has_signal("game_ready"):
		guard.emit_signal("game_ready")
