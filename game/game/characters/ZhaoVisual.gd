extends Node3D
## Zhao is imported directly from the supplied FBX using Godot's ufbx module.
## The UAL skeleton remains an invisible animation driver; only the explicitly
## mapped humanoid joints are copied. Gameplay and projectile timing stay on Player.
const MODEL := "res://game/characters/zhao/Zhao.fbx"
const TEXTURES := "res://game/characters/zhao/Textures/"
const TARGET_MAP := preload("res://game/characters/ZhaoBoneMap.gd")
const SOURCE_MAP := preload("res://game/characters/BowBoneMap.gd")
const DIFFUSE := ["XiaoZhao_Body_Map1_D.png", "XiaoZhao_Body_Map2_D.png", "XiaoZhao_Face_D.png", "XiaoZhao_Weapon_D.png"]
const SECONDARY := ["Ctr_B_HairA_01", "Ctr_B_HairB_01", "Ctr_F_Skirt_01", "Ctr_B_Skirt_02"]
var skeleton: Skeleton3D
var weapon: Node3D
var weapon02: Node3D
var _source: Skeleton3D
var _source_indices: Array[int] = []
var _target_indices: Array[int] = []
var _profile_bones: Array[String] = []
var _baseline: Array[Basis] = []
var _target_rest: Array[Basis] = []
var _secondary_indices: Array[int] = []
var _textures: Array[Texture2D] = []
var _spring := 0.0
var _spring_velocity := 0.0
var _carry_weight := 1.0
var _feet: Array[int] = []
var _rest_foot_y := 0.0
var _idle_clock := 0.0

func setup(source: Skeleton3D, animator: AnimationPlayer) -> bool:
	_source = source
	# FBXDocument loads texture references through ResourceLoader. Raw PNGs are
	# packed rather than imported files, so register their textures in memory.
	# The imported materials use only the four diffuse maps; unused Unity shader
	# maps get tiny placeholders, avoiding unnecessary decoded mobile memory.
	var directory := DirAccess.open(TEXTURES)
	if directory == null:
		push_error("Zhao texture directory is missing")
		return false
	for file in directory.get_files():
		if not file.ends_with(".png"):
			continue
		var image := Image.new()
		if file in DIFFUSE:
			var error := image.load_png_from_buffer(FileAccess.get_file_as_bytes(TEXTURES + file))
			if error != OK:
				push_error("Zhao texture could not be decoded: " + file)
				return false
			# The 2048px maps otherwise consume 64 MiB uncompressed for this
			# small on-screen character, before any mobile texture overhead.
			if image.get_width() > 1024 or image.get_height() > 1024:
				image.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
		else:
			image = Image.create(1, 1, false, Image.FORMAT_RGBA8)
			image.fill(Color.WHITE)
		var texture := ImageTexture.create_from_image(image)
		texture.take_over_path(TEXTURES + file)
		_textures.append(texture)
	var document := FBXDocument.new()
	var state := FBXState.new()
	var err := document.append_from_file(MODEL, state)
	if err != OK:
		push_error("Zhao FBX import failed: %d" % err)
		return false
	var model := document.generate_scene(state) as Node3D
	if model == null:
		push_error("Zhao FBX scene is empty")
		return false
	model.name = "ZhaoModel"
	add_child(model)
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if rigs.size() != 1:
		push_error("Zhao FBX must have one skeleton")
		return false
	skeleton = rigs[0] as Skeleton3D
	weapon = model.find_child("XiaoZhao_Weapon", true, false) as Node3D
	weapon02 = model.find_child("XiaoZhao_Weapon02", true, false) as Node3D
	# FBX metadata treats packed Unity shader alpha as opacity and marks the
	# entire weapon emissive white. Those channels are not opacity/emission in
	# the supplied UI materials: their source settings are opaque.
	for mesh_node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.name == "XiaoZhao_HairShadow":
			# This untextured auxiliary mesh requires the original Unity shadow shader.
			mesh_instance.visible = false
			continue
		for surface in mesh_instance.mesh.get_surface_count():
			var original := mesh_instance.mesh.surface_get_material(surface) as BaseMaterial3D
			if original == null:
				continue
			var material := original.duplicate() as BaseMaterial3D
			material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			material.emission_enabled = false
			# The supplied vertex colours are Unity shader masks, not albedo.
			# Multiplying them into the diffuse map turned Zhao green and blue.
			material.vertex_color_use_as_albedo = false
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
			mesh_instance.set_surface_override_material(surface, material)
	if weapon == null or skeleton.find_bone("Bip001 Prop1") < 0:
		push_error("Zhao sword or Prop1 bone is missing")
		return false
	var missing := TARGET_MAP.missing_bones(skeleton)
	if not missing.is_empty():
		push_error("Zhao mapped bones missing: " + str(missing))
		return false
	# The source's bind is T-pose and Zhao's bind is already an A-pose.
	# Calibrate in-place against the first UAL idle frame, instead of applying
	# the T-to-idle arm rotation twice. Root and hips are each copied once.
	animator.play("Idle_Loop")
	animator.seek(0.0, true)
	var names: Dictionary = SOURCE_MAP.QUATERNIUS.duplicate()
	names["Root"] = "root"
	for profile_bone in TARGET_MAP.ZHAO:
		var source_index := source.find_bone(names[profile_bone])
		var target_index := skeleton.find_bone(TARGET_MAP.ZHAO[profile_bone])
		if source_index < 0 or target_index < 0:
			push_error("Retarget bone missing: " + profile_bone)
			return false
		_source_indices.append(source_index)
		_target_indices.append(target_index)
		_profile_bones.append(profile_bone)
		_baseline.append(source.get_bone_global_pose(source_index).basis.orthonormalized())
		_target_rest.append(skeleton.get_bone_global_rest(target_index).basis.orthonormalized())
	for foot_name in ["Bip001 L Foot", "Bip001 R Foot"]:
		var foot := skeleton.find_bone(foot_name)
		if foot < 0:
			push_error("Missing Zhao foot: " + foot_name)
			return false
		_feet.append(foot)
	_rest_foot_y = minf(skeleton.get_bone_global_rest(_feet[0]).origin.y, skeleton.get_bone_global_rest(_feet[1]).origin.y)
	for secondary_name in SECONDARY:
		var secondary_index := skeleton.find_bone(secondary_name)
		if secondary_index >= 0:
			_secondary_indices.append(secondary_index)
	set_sword_visible(true)
	return true

func update_pose(delta: float, speed: float, sword_active: bool = false, grounded: bool = true, cycle_position: float = 0.0, cycle_length: float = 1.0) -> void:
	if skeleton == null or _source == null:
		return
	for i in _target_indices.size():
		var target_index := _target_indices[i]
		var parent := skeleton.get_bone_parent(target_index)
		var source_pose := _source.get_bone_global_pose(_source_indices[i]).basis.orthonormalized()
		# Mannequin rotations are too large for this short-legged rig. Blend
		# the global motion delta towards Zhao's own rest pose, rather than
		# scaling her bones or applying the mannequin's joint translations.
		var weight := 1.0
		var bone_name := _profile_bones[i]
		if bone_name == "Head" or bone_name == "Neck":
			weight = 0.45
		elif sword_active or speed > 0.3:
			if bone_name.contains("Leg") or bone_name.ends_with("Foot") or bone_name.ends_with("Toes"):
				weight = 0.35
			elif bone_name in ["Root", "Hips", "Spine", "Chest", "UpperChest"]:
				weight = 0.55
		var motion := (source_pose * _baseline[i].inverse()).get_rotation_quaternion()
		var desired := Basis(Quaternion.IDENTITY.slerp(motion, weight)) * _target_rest[i]
		var parent_pose := Basis.IDENTITY if parent < 0 else skeleton.get_bone_global_pose(parent).basis.orthonormalized()
		skeleton.set_bone_pose_rotation(target_index, (parent_pose.inverse() * desired).get_rotation_quaternion())
	# Keep the lower foot near the bind-pose floor when grounded. The source
	# clip's pelvis and knees otherwise leave both short legs visibly airborne.
	# This is visual only: jumps and the CharacterBody collision are untouched.
	var floor_offset := 0.0
	if grounded and (speed > 0.3 or sword_active) and _feet.size() == 2:
		var low_foot := minf(skeleton.get_bone_global_pose(_feet[0]).origin.y, skeleton.get_bone_global_pose(_feet[1]).origin.y)
		floor_offset = -clampf(low_foot - _rest_foot_y, -0.04, 0.08)
	_idle_clock += delta
	var bob := 0.0
	if grounded and not sword_active:
		if speed > 0.3:
			# Two small lifts per full gait cycle, zero at the contacts.
			bob = 0.022 * clampf(speed / 4.8, 0.0, 1.0) * (0.5 - 0.5 * cos(TAU * 2.0 * cycle_position / maxf(cycle_length, 0.01)))
		else:
			bob = 0.003 * sin(_idle_clock * 2.1)
	position.y = lerpf(position.y, floor_offset + bob, 1.0 - exp(-18.0 * delta))
	# This asset's Prop1 rests at world origin, not at the hand. Removing its
	# local offset places the skinned weapon at the animated wrist.
	var prop := skeleton.find_bone("Bip001 Prop1")
	if prop >= 0:
		skeleton.set_bone_pose_position(prop, Vector3.ZERO)
		# Aim the blade down beside the hand while carrying it. Blend this
		# offset away for the attack rather than snapping the weapon at start.
		_carry_weight = move_toward(_carry_weight, 0.0 if sword_active else 1.0, delta * 8.0)
		var carry := Quaternion(Vector3.RIGHT, deg_to_rad(130.0) * _carry_weight)
		skeleton.set_bone_pose_rotation(prop, skeleton.get_bone_rest(prop).basis.get_rotation_quaternion() * carry)
	# Four small damped secondary springs; no simulated cloth or fluid.
	var goal := clampf(speed / 4.8, 0.0, 1.0) * 0.08
	var step := minf(delta, 0.05)
	_spring_velocity += (goal - _spring) * 18.0 * step
	_spring_velocity *= exp(-7.0 * step)
	_spring += _spring_velocity * step
	for index in _secondary_indices:
		var rest := skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(index, rest * Quaternion(Vector3.RIGHT, _spring))

func set_sword_visible(value: bool) -> void:
	if is_instance_valid(weapon):
		weapon.visible = value
	if is_instance_valid(weapon02):
		weapon02.visible = value

func hand_position() -> Vector3:
	if skeleton == null:
		return global_position + Vector3.UP * 0.6
	var hand := skeleton.find_bone("Bip001 R Hand")
	if hand < 0:
		return global_position + Vector3.UP * 0.6
	return skeleton.global_transform * (skeleton.get_bone_global_pose(hand) * Vector3(0.05, 0.0, 0.0))
