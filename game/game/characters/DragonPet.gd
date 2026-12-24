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
	if not animator.has_animation("Dragon_Flying") or skeleton.find_bone("Nose") < 0:
		push_error("Dragon companion flight or nose missing")
		return
	animator.get_animation("Dragon_Flying").loop_mode = Animation.LOOP_LINEAR
	animator.play("Dragon_Flying")
	position = _desired_offset()
	rotation.y = _player_facing_yaw()
	ready_model = true

# Follow the character's yaw, not the camera or the target. The pet is still
# a child of the unrotated CharacterBody so player tilt does not distort it.
func _player_facing_yaw() -> float:
	var visual := owner_player.get_node_or_null("CharacterVisual") as Node3D
	return visual.rotation.y if visual != null else PI

func _desired_offset() -> Vector3:
	var offset := Basis(Vector3.UP, _player_facing_yaw()) * FOLLOW_OFFSET
	return offset + Vector3.UP * (0.025 * sin(clock * 3.0))

func _physics_process(delta: float) -> void:
	if not ready_model or not is_instance_valid(owner_player):
		return
	visible = not owner_player.get("wardrobe_open") and owner_player.get("ride") == null
	clock += delta
	# CharacterVisual already eases yaw; using that pose keeps the pet at the
	# same shoulder throughout turns and avoids a second independent spin.
	position = _desired_offset()
	rotation.y = _player_facing_yaw()
	if attack_left > 0.0:
		attack_left = maxf(0.0, attack_left - delta)

func begin_attack(_direction: Vector3) -> bool:
	if not ready_model or attack_left > 0.0 or not is_instance_valid(owner_player):
		return false
	attack_left = ATTACK_DURATION
	# Keep flying; the original attack clip flips the whole dragon.
	return true

func muzzle_position() -> Vector3:
	if is_instance_valid(skeleton):
		var nose := skeleton.find_bone("Nose")
		if nose >= 0:
			return skeleton.global_transform * skeleton.get_bone_global_pose(nose).origin
	return global_position + Vector3.UP * 0.20

func facing_direction() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y)).normalized()
