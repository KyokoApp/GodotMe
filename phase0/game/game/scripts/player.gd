extends CharacterBody3D

@export var speed := 5.0
@export var acceleration := 18.0
@export var deceleration := 24.0
@export var turn_speed := 12.0
var joystick: Control
var camera: Camera3D

@onready var visual: Node3D = $Visual
@onready var animation_tree: AnimationTree = $AnimationTree

func _physics_process(delta: float) -> void:
	# Input fisik WASD tidak tergantung project.godot launcher.
	var keyboard := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	)
	var touch := Vector2.ZERO
	if is_instance_valid(joystick):
		touch = joystick.call("get_direction")
	var input := (keyboard + touch).limit_length(1.0)
	# Gerak mengikuti arah pandang mendatar, bukan kemiringan kamera.
	var direction := Vector3(input.x, 0.0, input.y)
	if is_instance_valid(camera):
		var right := camera.global_basis.x
		var back := camera.global_basis.z
		right.y = 0.0
		back.y = 0.0
		direction = right.normalized() * input.x + back.normalized() * input.y
	var desired := direction * speed
	var rate := acceleration if input.length_squared() > 0.0001 else deceleration
	velocity.x = move_toward(velocity.x, desired.x, rate * delta)
	velocity.z = move_toward(velocity.z, desired.z, rate * delta)
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if horizontal.length_squared() > 0.01:
		var angle := atan2(-horizontal.x, -horizontal.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, angle, 1.0 - exp(-turn_speed * delta))
	animation_tree.call("set_moving", horizontal.length() > 0.15)

