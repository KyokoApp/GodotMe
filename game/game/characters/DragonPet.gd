extends Node3D
## Existing Quaternius dragon model and clips. This controller only supplies
## companion following, facing and attack timing; it does not generate a model.

const MODEL := "res://game/characters/pets/dragon.glb"
const SIZE := 0.085
const FOLLOW_OFFSET := Vector3(0.48, 1.40, 0.15)
const ATTACK_DURATION := 0.875

var owner_player: CharacterBody3D
var model: Node3D
var animator: AnimationPlayer
var skeleton: Skeleton3D
var attack_left := 0.0
var clock := 0.0
var ready_model := false
var aim_direction := Vector3.FORWARD

func configure(player: CharacterBody3D) -> void:
	owner_player = player
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(MODEL) or doc.append_from_buffer(FileAccess.get_file_as_bytes(MODEL), "", state) != OK:
		push_error("Dragon companion asset could not be loaded")
		return
	model = doc.generate_scene(state) as Node3D
	if model == null:
		push_error("Dragon companion scene could not be built")
		return
	model.name = "DragonModel"
	model.scale = Vector3.ONE * SIZE
	add_child(model)
	# The original dragon's nearly black materials disappear under night light.
	# Lighten the two dark surfaces slightly; the mesh and animation stay intact.
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		for i in range(mesh_node.mesh.get_surface_count()):
			var original := mesh_node.mesh.surface_get_material(i) as StandardMaterial3D
			if original != null and original.resource_name in ["Main", "Wings"]:
				var material := original.duplicate() as StandardMaterial3D
				material.albedo_color = material.albedo_color.lerp(Color(0.35, 0.16, 0.19), 0.45)
				mesh_node.set_surface_override_material(i, material)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if players.is_empty() or skeletons.is_empty():
		push_error("Dragon companion rig or animations missing")
		return
	animator = players[0] as AnimationPlayer
	skeleton = skeletons[0] as Skeleton3D
	if not animator.has_animation("Dragon_Flying") or not animator.has_animation("Dragon_Attack") or skeleton.find_bone("Nose") < 0:
		push_error("Dragon companion flight, attack or nose missing")
		return
	animator.get_animation("Dragon_Flying").loop_mode = Animation.LOOP_LINEAR
	animator.get_animation("Dragon_Attack").loop_mode = Animation.LOOP_NONE
	animator.play("Dragon_Flying")
	position = _desired_offset()
	rotation.y = PI
	ready_model = true

# Offset is camera-relative for a consistent shoulder/screen side, while the
# node itself is a child of the unrotated CharacterBody, not CharacterVisual.
func _desired_offset() -> Vector3:
	var camera_yaw: float = owner_player.get("_yaw")
	var offset := Basis(Vector3.UP, camera_yaw) * FOLLOW_OFFSET
	return offset + Vector3.UP * (0.025 * sin(clock * 3.0))

func _physics_process(delta: float) -> void:
	if not ready_model or not is_instance_valid(owner_player):
		return
	visible = not owner_player.get("wardrobe_open")
	clock += delta
	# Parent translation follows the player immediately; only the offset eases
	# when the camera orbits, so running cannot leave the pet behind.
	position = position.lerp(_desired_offset(), 1.0 - exp(-14.0 * delta))
	if attack_left > 0.0:
		var target_yaw := atan2(aim_direction.x, aim_direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-14.0 * delta))
		attack_left = maxf(0.0, attack_left - delta)
		if attack_left == 0.0:
			animator.play("Dragon_Flying", 0.12)

func begin_attack(direction: Vector3) -> bool:
	if not ready_model or attack_left > 0.0 or not is_instance_valid(owner_player):
		return false
	aim_direction = direction.normalized()
	attack_left = ATTACK_DURATION
	animator.play("Dragon_Attack", 0.10)
	return true

func muzzle_position() -> Vector3:
	if is_instance_valid(skeleton):
		var nose := skeleton.find_bone("Nose")
		if nose >= 0:
			return skeleton.global_transform * skeleton.get_bone_global_pose(nose).origin
	return global_position + Vector3.UP * 0.20

func facing_direction() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y)).normalized()
