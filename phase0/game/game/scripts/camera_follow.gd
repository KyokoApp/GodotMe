extends Camera3D

@export var target_path: NodePath
@export var smoothing := 7.0
const OFFSET := Vector3(0.0, 10.8, 7.6)
var target: Node3D

func _ready() -> void:
	target = get_node_or_null(target_path) as Node3D
	if target != null:
		global_position = target.global_position + OFFSET
		look_at(target.global_position + Vector3(0.0, 0.15, 0.0), Vector3.UP)

func _physics_process(delta: float) -> void:
	if is_instance_valid(target):
		global_position = global_position.lerp(target.global_position + OFFSET, 1.0 - exp(-smoothing * delta))
