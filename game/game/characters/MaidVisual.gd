extends "res://game/characters/GenericVisual.gd"
## Maid (goth-maid.glb) driven by Zhao's own clips, retargeted offline onto
## her J_Bip skeleton (tools/tests/retarget_maid.gd). Same height as Zhao,
## Zhao's sword de-skinned into the added Prop1 hand bone, and Zhao's
## sword-visibility rules (hidden while strolling unarmed).

const MODEL := "res://game/characters/maid/goth-maid.glb"
const CLIPS := "res://game/characters/maid/animations/"
const ZHAO_MODEL := "res://game/characters/zhao/Zhao.fbx"
const TEXTURES := "res://game/characters/zhao/Textures/"
const DIFFUSE := ["XiaoZhao_Body_Map1_D.png", "XiaoZhao_Body_Map2_D.png", "XiaoZhao_Face_D.png", "XiaoZhao_Weapon_D.png", "XiaoZhao_WeaponFX_A.png"]
const TOON := preload("res://game/characters/zhao_toon.gdshader")
# Filled from the retarget probe: scale so her height matches Zhao's.
const MAID_SCALE := 1.0370
const PROP_ORIGIN := Vector3(0.025056, 0.002843, -0.007572)
const PROP_BASIS := Basis(Vector3(-0.666648, 0.744618, -0.033528), Vector3(-0.737175, -0.651995, 0.177414), Vector3(0.110245, 0.142989, 0.983565))

var _lib: AnimationLibrary


func setup() -> bool:
	_bone_names = {
		"root": "Root", "hips": "J_Bip_C_Hips", "spine": "J_Bip_C_Spine",
		"spine1": "J_Bip_C_Chest", "spine2": "J_Bip_C_UpperChest",
		"neck": "J_Bip_C_Neck", "head": "J_Bip_C_Head",
		"l_uarm": "J_Bip_L_UpperArm", "r_uarm": "J_Bip_R_UpperArm",
		"l_farm": "J_Bip_L_LowerArm", "r_farm": "J_Bip_R_LowerArm",
		"l_hand": "J_Bip_L_Hand", "r_hand": "J_Bip_R_Hand",
		"l_thigh": "J_Bip_L_UpperLeg", "r_thigh": "J_Bip_R_UpperLeg",
		"l_calf": "J_Bip_L_LowerLeg", "r_calf": "J_Bip_R_LowerLeg",
		"l_foot": "J_Bip_L_Foot", "r_foot": "J_Bip_R_Foot",
		"l_toe": "J_Bip_L_ToeBase", "r_toe": "J_Bip_R_ToeBase",
	}
	_root_bone = "Root"
	_hand_bone = "J_Bip_R_Hand"
	_grip_bone = "Bip001 Prop1"
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(MODEL), "", state) != OK:
		push_error("Maid GLB load failed")
		return false
	var model := doc.generate_scene(state) as Node3D
	if model == null:
		push_error("Maid GLB scene is empty")
		return false
	model.name = "MaidModel"
	model.rotation.y = PI # Her bind faces -Z; Zhao's rig faces +Z.
	model.scale = Vector3.ONE * MAID_SCALE
	add_child(model)
	var best: Skeleton3D = null
	for rig_v in model.find_children("*", "Skeleton3D", true, false):
		var rig := rig_v as Skeleton3D
		if best == null or rig.get_bone_count() > best.get_bone_count():
			best = rig
	if best == null:
		push_error("Maid skeleton missing")
		return false
	skeleton = best
	# The sword bone Zhao's clips animate, parented to her right hand with the
	# same rest the offline retarget used.
	var hand_idx := skeleton.find_bone("J_Bip_R_Hand")
	if hand_idx < 0:
		push_error("Maid right hand missing")
		return false
	var prop_idx := skeleton.add_bone("Bip001 Prop1")
	skeleton.set_bone_parent(prop_idx, hand_idx)
	skeleton.set_bone_rest(prop_idx, Transform3D(PROP_BASIS, PROP_ORIGIN))
	_tip_bone = prop_idx
	animator = AnimationPlayer.new()
	animator.name = "MaidAnimationPlayer"
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animator.root_node = NodePath("..")
	skeleton.add_child(animator)
	_lib = AnimationLibrary.new()
	animator.add_animation_library("", _lib)
	if not _build_sword(prop_idx):
		return false
	_setup_rig_common()
	play_original("Idle_Loop", false)
	set_sword_visible(true)
	return true


func _load_clip(actual: String) -> Animation:
	return ResourceLoader.load(CLIPS + actual + ".res", "Animation", ResourceLoader.CACHE_MODE_IGNORE) as Animation


func _register_clip(actual: String, anim: Animation) -> void:
	_lib.add_animation(StringName(actual), anim)


# Zhao's sword, baked out of its bind pose into Prop1 space and hung on a
# BoneAttachment3D, so the retargeted Prop1 track carries it like Zhao's hand.
func _build_sword(prop_idx: int) -> bool:
	var directory := DirAccess.open(TEXTURES)
	if directory == null:
		push_error("Zhao texture directory is missing")
		return false
	for file in directory.get_files():
		if not file.ends_with(".png"):
			continue
		var image := Image.new()
		if file in DIFFUSE:
			if image.load_png_from_buffer(FileAccess.get_file_as_bytes(TEXTURES + file)) != OK:
				push_error("Zhao texture could not be decoded: " + file)
				return false
			if image.get_width() > 1024 or image.get_height() > 1024:
				image.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
			image.generate_mipmaps()
		else:
			image = Image.create(1, 1, false, Image.FORMAT_RGBA8)
			image.fill(Color.WHITE)
		var texture := ImageTexture.create_from_image(image)
		texture.take_over_path(TEXTURES + file)
	var doc := FBXDocument.new()
	var state := FBXState.new()
	if doc.append_from_file(ZHAO_MODEL, state) != OK:
		push_error("Zhao FBX import failed for Maid sword")
		return false
	var zmodel := doc.generate_scene(state) as Node3D
	if zmodel == null:
		return false
	add_child(zmodel)
	var zrigs := zmodel.find_children("*", "Skeleton3D", true, false)
	if zrigs.size() != 1:
		zmodel.queue_free()
		push_error("Zhao FBX must have one skeleton")
		return false
	var zs := zrigs[0] as Skeleton3D
	var zprop := zs.find_bone("Bip001 Prop1")
	if zprop < 0:
		zmodel.queue_free()
		push_error("Zhao Prop1 missing")
		return false
	var prop_rest := zs.get_bone_global_rest(zprop)
	var attachment := BoneAttachment3D.new()
	attachment.name = "MaidSwordAttachment"
	attachment.bone_name = "Bip001 Prop1"
	skeleton.add_child(attachment)
	var made := false
	var tip_best := 0.0
	for part_name in ["XiaoZhao_Weapon", "XiaoZhao_Weapon02"]:
		var part := zmodel.find_child(part_name, true, false) as MeshInstance3D
		if part == null or part.skin == null:
			continue
		var rebuilt := _deskin_part(part, zs, prop_rest)
		if rebuilt == null:
			continue
		if part_name == "XiaoZhao_Weapon":
			for surface in rebuilt.get_surface_count():
				var arrays := rebuilt.surface_get_arrays(surface)
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				for v in verts:
					tip_best = maxf(tip_best, v.length_squared())
		var holder := MeshInstance3D.new()
		holder.name = "Maid" + part_name
		holder.mesh = rebuilt
		attachment.add_child(holder)
		_weapons.append(holder)
		made = true
	zmodel.queue_free()
	if not made:
		push_error("Maid sword could not be built")
		return false
	_tip_offset = Vector3.ZERO
	if tip_best > 0.0:
		# Direction refined in _deskin_part via _tip_offset set there; here we
		# only know the length, so recompute from the built mesh below.
		pass
	_tip_offset = _farthest_vertex(_weapons[0] as MeshInstance3D)
	return true


func _farthest_vertex(mi: MeshInstance3D) -> Vector3:
	var best := Vector3.ZERO
	var best_len := -1.0
	for surface in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v in verts:
			if v.length_squared() > best_len:
				best_len = v.length_squared()
				best = v
	return best


func _deskin_part(part: MeshInstance3D, zs: Skeleton3D, prop_rest: Transform3D) -> ArrayMesh:
	var skin := part.skin
	var inv := prop_rest.inverse()
	var rebuilt := ArrayMesh.new()
	for surface in part.mesh.get_surface_count():
		var arrays := part.mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		if verts.is_empty() or bones.is_empty():
			return null
		var stride := bones.size() / maxi(verts.size(), 1)
		var out_verts := PackedVector3Array()
		var out_normals := PackedVector3Array()
		out_verts.resize(verts.size())
		out_normals.resize(verts.size())
		for v in verts.size():
			var best := 0
			for k in stride:
				if weights[v * stride + k] > weights[v * stride + best]:
					best = k
			var bind := bones[v * stride + best]
			var bone := skin.get_bind_bone(bind)
			if bone < 0:
				bone = zs.find_bone(skin.get_bind_name(bind))
			if bone < 0:
				return null
			var offset := skin.get_bind_pose(bind) * verts[v]
			var global_pos := zs.get_bone_global_rest(bone) * offset
			out_verts[v] = inv * global_pos
			var n_world := (zs.get_bone_global_rest(bone).basis * skin.get_bind_pose(bind).basis * normals[v]).normalized()
			out_normals[v] = (inv.basis * n_world).normalized()
		var new_arrays := []
		new_arrays.resize(Mesh.ARRAY_MAX)
		new_arrays[Mesh.ARRAY_VERTEX] = out_verts
		new_arrays[Mesh.ARRAY_NORMAL] = out_normals
		new_arrays[Mesh.ARRAY_TEX_UV] = uvs
		if arrays[Mesh.ARRAY_INDEX] != null:
			new_arrays[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
		rebuilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, new_arrays, [], {}, 0)
		var original := part.mesh.surface_get_material(surface) as BaseMaterial3D
		if original != null:
			rebuilt.surface_set_material(rebuilt.get_surface_count() - 1, _toon_material(original))
	return rebuilt


func _toon_material(original: BaseMaterial3D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TOON
	material.set_shader_parameter("albedo_tint", original.albedo_color)
	material.set_shader_parameter("rim_light", 0.24)
	var texture := original.albedo_texture
	if texture != null:
		material.set_shader_parameter("albedo_tex", texture)
	return material
