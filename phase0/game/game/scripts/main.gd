extends Node3D

@onready var player: CharacterBody3D = $Player
@onready var camera: Camera3D = $Camera3D
@onready var joystick: Control = $HUD/Joystick

func _ready() -> void:
	Engine.max_fps = 60
	player.set("joystick", joystick)
	player.set("camera", camera)
	# Tunggu satu frame fisika dan render agar pemain dan kamera aktif.
	await get_tree().physics_frame
	await get_tree().process_frame
	if not is_inside_tree() or not player.is_inside_tree() or not camera.is_current():
		return
	var guard := get_node_or_null("/root/BootGuard")
	if guard != null and guard.has_signal("game_ready"):
		guard.emit_signal("game_ready")
