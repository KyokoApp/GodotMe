extends Node3D
## A small hovering cube follows the player's shoulder. Only its mesh spins;
## the tracking node and projectile aim remain independent of that spin.
const FOLLOW_OFFSET := Vector3(0.48, 1.40, 0.15)
const ATTACK_DURATION := 0.875
var owner_player: CharacterBody3D
var model: MeshInstance3D
var attack_left := 0.0
var clock := 0.0
var ready_model := false
var _random := RandomNumberGenerator.new()
var _axis := Vector3(0.6, 0.8, 0.1).normalized()
var _next_axis := Vector3(0.1, 0.7, 0.7).normalized()
var _axis_time := 0.0

func configure(player: CharacterBody3D) -> void:
	owner_player = player
	_random.randomize()
	model = MeshInstance3D.new()
	model.name = "CubeModel"
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * 0.28
	model.mesh = cube
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.38, 0.65, 0.95)
	mat.metallic = 0.3
	mat.roughness = 0.32
	mat.emission_enabled = true
	mat.emission = Color(0.06, 0.16, 0.3)
	mat.emission_energy_multiplier = 0.45
	model.material_override = mat
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)
	position = _desired_offset()
	rotation.y = _player_facing_yaw()
	ready_model = true

func _player_facing_yaw() -> float:
	var visual := owner_player.get_node_or_null("CharacterVisual") as Node3D
	return visual.rotation.y if visual != null else PI

func _desired_offset() -> Vector3:
	return Basis(Vector3.UP, _player_facing_yaw()) * FOLLOW_OFFSET + Vector3.UP * (0.025 * sin(clock * 3.0))

func _physics_process(delta: float) -> void:
	if not ready_model or not is_instance_valid(owner_player):
		return
	visible = not owner_player.get("wardrobe_open")
	clock += delta
	position = _desired_offset()
	rotation.y = _player_facing_yaw()
	_axis_time -= delta
	if _axis_time <= 0.0:
		_next_axis = Vector3(_random.randf_range(-1, 1), _random.randf_range(-1, 1), _random.randf_range(-1, 1)).normalized()
		if _next_axis.length_squared() < 0.1:
			_next_axis = Vector3.UP
		_axis_time = _random.randf_range(1.0, 2.0)
	_axis = _axis.lerp(_next_axis, 1.0 - exp(-0.6 * delta)).normalized()
	if _axis.length_squared() > 0.1:
		model.rotate(_axis, delta * 1.4)
	if attack_left > 0.0:
		attack_left = maxf(0.0, attack_left - delta)

func begin_attack(_direction: Vector3) -> bool:
	if not ready_model or attack_left > 0.0 or not is_instance_valid(owner_player):
		return false
	attack_left = ATTACK_DURATION
	return true

func muzzle_position() -> Vector3:
	return global_position

func facing_direction() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y)).normalized()
