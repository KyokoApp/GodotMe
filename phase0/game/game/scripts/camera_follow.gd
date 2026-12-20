extends Camera3D

@export var target_path: NodePath
@export var smoothing := 9.0
@export var distance := 4.8
@export var focus_height := 1.35
@export var sensitivity := 0.006
@export var pitch_min := 8.0
@export var pitch_max := 60.0
@export var collision_margin := 0.2
var target: Node3D
var focus := Vector3.ZERO
var yaw := 0.0
var pitch := deg_to_rad(19.0)
var look_finger := -1
var mouse_looking := false

func _ready() -> void:
	target = get_node_or_null(target_path) as Node3D
	if target != null:
		focus = target.global_position + Vector3.UP * focus_height
		_update_camera()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and look_finger == -1 and event.position.x >= get_viewport().get_visible_rect().size.x * 0.5:
			look_finger = event.index
		elif not event.pressed and event.index == look_finger:
			look_finger = -1
	elif event is InputEventScreenDrag and event.index == look_finger:
		_rotate_camera(event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		mouse_looking = event.pressed
	elif event is InputEventMouseMotion and mouse_looking:
		_rotate_camera(event.relative)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		look_finger = -1
		mouse_looking = false

func _rotate_camera(delta: Vector2) -> void:
	yaw = wrapf(yaw - delta.x * sensitivity, -PI, PI)
	pitch = clampf(pitch - delta.y * sensitivity, deg_to_rad(pitch_min), deg_to_rad(pitch_max))

func _physics_process(delta: float) -> void:
	if is_instance_valid(target):
		var desired_focus := target.global_position + Vector3.UP * focus_height
		focus = focus.lerp(desired_focus, 1.0 - exp(-smoothing * delta))
		_update_camera()

func _update_camera() -> void:
	var offset := Vector3(0.0, sin(pitch), cos(pitch)).rotated(Vector3.UP, yaw) * distance
	var desired := focus + offset
	# Hindari kamera menembus dinding tanpa menabrak karakter sendiri.
	var query := PhysicsRayQueryParameters3D.create(focus, desired)
	if target is CollisionObject3D:
		query.exclude = [(target as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var available := maxf(0.1, focus.distance_to(hit.position) - collision_margin)
		desired = focus + offset.normalized() * minf(available, distance)
	global_position = desired
	look_at(focus, Vector3.UP)
