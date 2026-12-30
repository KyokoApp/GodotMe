extends Node3D
## Zhao is imported directly from the supplied FBX using Godot's ufbx module.
## The UAL skeleton remains an invisible animation driver; only the explicitly
## mapped humanoid joints are copied. Gameplay and projectile timing stay on Player.
const MODEL := "res://game/characters/zhao/Zhao.fbx"
const TEXTURES := "res://game/characters/zhao/Textures/"
const TARGET_MAP := preload("res://game/characters/ZhaoBoneMap.gd")
const SOURCE_MAP := preload("res://game/characters/BowBoneMap.gd")
const DIFFUSE := ["XiaoZhao_Body_Map1_D.png", "XiaoZhao_Body_Map2_D.png", "XiaoZhao_Face_D.png", "XiaoZhao_Weapon_D.png", "XiaoZhao_WeaponFX_A.png"]
const DUST_BUNNY_MODEL := "res://game/characters/zhao/DustBunnyZhao.glb"
const DUST_BUNNY_BODY_BONES := ["Bip001 Spine", "Bip001 Spine1", "Bip001 Spine2", "Ctr_L_SkirtA_01", "Ctr_L_SkirtB_01", "Ctr_L_SkirtC_01", "Ctr_B_Skirt_02", "Ctr_B_Skirt_03", "Ctr_L_SkirtC_02", "Ctr_L_SkirtC_03", "Ctr_L_SkirtB_02", "Ctr_L_SkirtB_03", "Ctr_L_SkirtA_02", "Ctr_L_SkirtA_03", "Ctr_F_Skirt_01", "Ctr_F_Skirt_02", "Ctr_F_Skirt_03", "Ctr_R_SkirtC_03", "Ctr_R_SkirtA_02", "Ctr_R_SkirtA_03", "Ctr_R_SkirtC_01", "Ctr_R_SkirtA_01", "Ctr_R_SkirtB_01", "Ctr_R_SkirtC_02", "Ctr_R_SkirtB_02", "Ctr_R_SkirtB_03", "Bip001 L Clavicle", "Skn_L_UpArm_Twist01", "Skn_L_Clavicle_C", "Bip001 Neck", "Bip001 Head", "Skn_L_Clavicle_B", "Skn_L_Clavicle_A", "Skn_L_Sleeve_01", "Skn_L_Sleeve_02", "Skn_L_Sleeve_03", "Skn_L_Elbow02", "Skn_L_UpArm_Twist03", "Skn_L_UpArm_Twist02", "Skn_L_Elbow01", "Skn_L_ClothFix", "Bip001 R Clavicle", "Skn_R_UpArm_Twist01", "Skn_R_Clavicle_C", "Skn_R_Clavicle_B", "Skn_R_Clavicle_A", "Skn_R_UpArm_Twist02", "Skn_R_Elbow02", "Skn_R_Sleeve_01", "Skn_R_UpArm_Twist03", "Skn_R_Elbow01", "Skn_R_Sleeve_02", "Skn_R_Sleeve_03", "Skn_R_ClothFix", "Skn_R_Sleeve_04", "Skn_R_Strap_01", "Skn_L_Sleeve_04", "Skn_L_Strap_01", "Skn_R_Strap_02", "Skn_R_Strap_03", "Skn_L_Strap_02", "Skn_L_Strap_03", "Ctr_Gourd_01", "Skn_R_Strap_05", "Skn_R_Strap_06", "Skn_R_Strap_04", "Skn_L_Strap_05", "Skn_L_Strap_06", "Skn_L_Strap_04", "Ctr_R_SkirtTie_03", "Ctr_R_SkirtTie_01", "Ctr_L_SkirtTie_03", "Ctr_L_SkirtTie_01", "Skn_Foot_Ball", "Skn_L_Thigh_Shake", "Skn_L_Thigh_Twist", "Skn_L_RouTui", "Skn_L_Thigh_Twist02", "Skn_R_Calf_Adv", "Skn_R_Foot_Fix", "Skn_R_Foot_F", "Skn_R_RouCalf", "Skn_L_Foot_Fix", "Skn_L_Calf_Adv", "Skn_L_Foot_F", "Skn_L_RouCalf", "Ctr_R_Wings_01", "Ctr_L_Wings_01", "Ctr_R_Wings_02", "Ctr_L_Wings_02", "Skn_R_Thigh_Twist", "Skn_R_Pelvis_01", "Skn_R_RouTui", "Skn_R_Thigh_Twist02", "Skn_R_Knee_Fix_01", "Skn_R_Thigh_Shake", "Skn_R_Knee_Fix_02", "Skn_R_Pelvis_02", "Skn_L_Knee_Fix_01", "Skn_L_Knee_Fix_02", "Skn_L_Pelvis_01", "Skn_R_Calf_Shake", "Skn_L_Calf_Shake", "Skn_L_Pelvis_02", "Skn_L_Pelvis_04", "Skn_R_Pelvis_04", "Bip001 Pelvis", "Skn_L_Pelvis_03", "Skn_R_Pelvis_03", "Skn_L_Finger1_01", "Skn_L_Finger2_01", "Skn_L_Hand", "Skn_L_Finesse", "Skn_L_Finger3_01", "Skn_L_Finger4_01", "Skn_L_Finger0_01", "Skn_L_ForeArm_Twist03", "Skn_L_Finger0_02", "Skn_L_Finger1_02", "Skn_L_Finger2_02", "Skn_L_Finger3_02", "Skn_L_Finger4_02", "Skn_L_Finger0_03", "Skn_L_ForeArm_Twist02", "Skn_R_Finger1_01", "Skn_R_Finger2_01", "Skn_R_Hand", "Skn_R_Finesse", "Skn_R_Finger3_01", "Skn_R_Finger4_01", "Skn_R_Finger0_01", "Skn_R_ForeArm_Twist03", "Skn_R_Finger0_02", "Skn_R_Finger1_02", "Skn_R_Finger2_02", "Skn_R_Finger3_02", "Skn_R_Finger4_02", "Skn_R_Finger0_03", "Skn_R_ForeArm_Twist02", "Skn_R_Toe0", "Skn_R_Foot_01", "Skn_R_Foot_02", "Skn_L_Toe0", "Skn_L_Foot_01", "Skn_L_Foot_02"]
const DUST_BUNNY_HAIR_BONES := ["Ctr_L_HairBall_01", "Ctr_L_HairAc_01", "Ctr_L_HairAc_02", "Ctr_L_HairAc_03", "Bip001 Head", "Ctr_R_HairBall_01", "Ctr_R_HairAc_01", "Ctr_R_HairAc_02", "Ctr_R_HairAc_03", "Ctr_L_Ear_01", "Ctr_L_Ear_02", "Ctr_R_Ear_01", "Ctr_R_Ear_02", "Bip001 Neck", "Ctr_F_HairA_01", "Ctr_F_HairA_02", "Ctr_F_HairA_03", "Ctr_L_HairA_01", "Ctr_L_HairA_02", "Ctr_L_HairA_010", "Ctr_L_HairA_04", "Ctr_L_HairA_07", "Ctr_L_HairA_012", "Ctr_R_HairA_01", "Ctr_R_HairA_02", "Ctr_R_HairA_08", "Ctr_R_HairA_04", "Ctr_F_HairB_01", "Ctr_F_HairB_02", "Ctr_F_HairB_07", "Ctr_F_HairB_010", "Ctr_F_HairB_08", "Ctr_F_HairB_011", "Ctr_R_HairA_010", "Ctr_L_HairA_05", "Ctr_L_HairA_08", "Ctr_R_HairA_06", "Ctr_Gourd_01", "Ctr_B_HairA_04", "Ctr_B_HairA_05", "Ctr_B_HairA_03", "Ctr_B_HairA_01", "Ctr_B_HairA_02", "Ctr_B_HairA_08", "Ctr_B_HairA_010", "Ctr_B_HairB_04", "Ctr_B_HairB_05", "Ctr_B_HairB_03", "Ctr_B_HairB_01", "Ctr_B_HairB_02", "Ctr_B_HairB_08", "Ctr_B_HairB_010", "Ctr_B_HairAc_05", "Ctr_B_HairAc_03", "Ctr_B_HairA_New_01", "Ctr_B_HairA_New_04", "Ctr_B_HairA_New_05", "Ctr_B_HairA_06", "Ctr_B_HairA_New_02", "Ctr_B_HairA_New_03", "Ctr_B_HairB_New_01", "Ctr_B_HairB_New_04", "Ctr_B_HairB_New_05", "Ctr_B_HairB_06", "Ctr_B_HairB_New_02", "Ctr_B_HairB_New_03", "Ctr_B_HairAc_01", "Ctr_L_HairB_01", "Ctr_L_HairB_02", "Ctr_L_HairB_04", "Ctr_R_HairB_01", "Ctr_R_HairB_02", "Ctr_R_HairB_04", "Ctr_F_HairB_04", "Ctr_F_HairB_05", "Ctr_T_Hair_03", "Ctr_T_Hair_02", "Ctr_T_Hair_01", "Skn_Tail_01", "Bip001 Spine", "Skn_Tail_02", "Skn_Tail_03"]
const DUST_BUNNY_FACE_BONES := ["Ctr_Nose_01", "Bip001 Head", "Skn_M_Mouth", "Skn_L_Mouth", "Ctr_L_Cheekbones_01", "Skn_R_Mouth", "Ctr_Up_Teeth", "Ctr_R_Cheekbones_01", "Ctr_Down_Teeth", "Skn_L_Highlights", "Skn_R_Highlights", "Skn_R_Eye", "Skn_L_Eye"]
const DUST_BUNNY_SWORD_BONES := ["Ctr_Wpn_11", "Skn_Wpn_03", "Ctr_Wpn_01", "Ctr_Wpn_019", "Ctr_Wpn_011", "Ctr_Wpn_09", "Ctr_Wpn_010", "Ctr_Wpn_013", "Ctr_Wpn_017", "Ctr_Wpn_014", "Ctr_Wpn_015", "Ctr_Wpn_03", "Ctr_Wpn_12", "Skn_Wpn_01", "Skn_Wpn_05", "Skn_Wpn_02", "Ctr_Wpn_04", "Ctr_Wpn_Zhizhen", "Ctr_Wpn_05", "Skn_Wpn_04"]
const TOON := preload("res://game/characters/zhao_toon.gdshader")
const WORLD_ART := preload("res://game/world/WorldArt.gd")
const OUTLINE := preload("res://game/characters/zhao_outline.gdshader")
const SECONDARY := ["Ctr_B_HairA_01", "Ctr_B_HairB_01", "Ctr_F_Skirt_01", "Ctr_B_Skirt_02"]
var skeleton: Skeleton3D
var weapon: Node3D
var weapon02: Node3D
var dust_bunny_applied := false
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
var native_animator: AnimationPlayer
var _native_library: AnimationLibrary
var _native_action := false
var _locomotion_state := "idle"
var _original_root_tracks: Dictionary = {}
# Outermost blade vertex, stored in the space of the weapon bone that moves it.
var _tip_bone := -1
var _tip_offset := Vector3.ZERO
const NATIVE_CLIPS := "res://game/characters/zhao/animations/"
const ATTACK_ENDS := {
	"Attack_Normal_01": "Attack_Normal_01_End",
	"Attack_Normal_02": "Attack_Normal_02_End",
	"Attack_Normal_03": "Attack_Normal_03_End",
	"Attack_Normal_04": "Attack_Normal_04_End",
	"Attack_Normal_05": "Attack_Normal_05_End",
	"Attack_Special_01": "Attack_Special_01_End",
	"SwitchIn_Attack_Ex": "SwitchIn_Attack_Ex_End",
	"Attack_Rush": "Attack_Rush_End",
	"Attack_Counter_01": "Attack_Counter_01_End",
	"Attack_ExSpecial_01": "Attack_ExSpecial_01_End",
	"ParryAid_H": "ParryAid_H_End",
}
# Without enemies around she moves with the unarmed exploration clips; the sword
# clips belong to fights. Both sets answer the same states.
const CITY := "MainCity_"
# The counter leaps 5 m high, out of the picture. Above this height only a part of
# it is kept.
const LEAP_FROM := 1.4
const LEAP_SHARE := {"Attack_Counter_01": 0.16, "SwitchIn_Attack_Ex_Start": 0.42, "SwitchIn_Attack_Ex": 0.42}
# Goes straight on into the next clip, still as one action.
const NEXT := {"SwitchIn_Attack_Ex_Start": "SwitchIn_Attack_Ex"}
const PRELOAD := [
	"MainCity_Idle_Loop", "MainCity_Run_Start", "MainCity_Run_Loop", "MainCity_Sprint_Loop",
	"Evade_Front", "Evade_Back", "Attack_Normal_01", "Attack_Normal_02", "Attack_Normal_03", "Attack_Normal_04",
	"Attack_Normal_05", "Attack_Rush", "Attack_Special_01", "SwitchIn_Attack_Ex_Start", "SwitchIn_Attack_Ex", "Hit_Shake",
	"MainCity_Run_End_L", "MainCity_Run_End_R", "MainCity_Run_TurnBack", "MainCity_Walk_Start",
	"MainCity_Walk_Loop", "MainCity_Walk_End_L", "MainCity_Walk_End_R", "MainCity_RunToWalk",
	"MainCity_TurnAround_L", "MainCity_TurnAround_R", "Run_Start", "Run_Loop", "Run_End",
	"TurnBack", "Walk_Start", "Walk_Loop", "Walk_End", "MainCity_Stand_Idle01_Loop",
	"Attack_Normal_01_End", "Attack_Normal_02_End", "Attack_Normal_03_End", "Attack_Normal_04_End",
	"Attack_Normal_05_End", "Attack_Rush_End", "Attack_Special_01_End", "SwitchIn_Attack_Ex_End",
	"Attack_Branch_01_Start", "Attack_Branch_01_End", "Attack_Branch_02",
	"ParryAid_Start", "ParryAid_H", "Attack_Counter_01", "Evade_Front_01", "ParryAid_H_End", "Attack_Counter_01_End",
	"Attack_ExSpecial_01", "Attack_ExSpecial_01_End",
]
# Where in a loop the left foot is farthest forward: lets one gait take over
# from another on the same foot.
const LEFT_FORWARD := {"Walk_Loop": 0.887, "Run_Loop": 0.898, "MainCity_Walk_Loop": 0.531, "MainCity_Run_Loop": 0.373, "MainCity_Sprint_Loop": 0.919}
# Ground speed of a clip at normal pace, and the paces it may be played at, so
# the feet keep up with the ground.
const PACE := {
	"MainCity_Run_Start": [2.6, 1.2, 1.9], "MainCity_Run_Loop": [2.43, 0.9, 2.1], "MainCity_Sprint_Loop": [3.67, 0.9, 1.8],
	"MainCity_Walk_Start": [0.78, 1.0, 2.2], "MainCity_Walk_Loop": [0.78, 0.9, 2.4], "MainCity_RunToWalk": [0.95, 1.2, 2.0],
}
const FIXED_PACE := {"MainCity_Run_TurnBack": 1.7, "TurnBack": 1.25, "MainCity_TurnAround_L": 1.7, "MainCity_TurnAround_R": 1.7, "Walk_Start": 1.2, "SwitchIn_Attack_Ex_Start": 1.25}
const TURN_SIDE := {"MainCity_Run_TurnBack": -1.0, "TurnBack": -1.0, "MainCity_TurnAround_L": 1.0, "MainCity_TurnAround_R": -1.0}
const SPRINT_AFTER := 1.1 # Seconds of full stick.
var exploring := false
var pose_mode: String = "none" # "none", "sit", "lie"
var _pose_time := 0.0
var _pose_blend := 0.0
var _pose_transitioning_out := false
var _saved_rest_position := Vector3.ZERO
var _saved_base_rots: Array[Quaternion] = []
var _saved_base_pos: PackedVector3Array = PackedVector3Array()
var _has_saved_rest := false
var _bone_cache: Dictionary = {}
var _sit_hip_height := 0.44
var _lie_back_y := 0.0
var _lie_head_z := -0.65
var _state_time := 0.0
var _released := 0.0
var _turned := 1.0 # Share of the running turn clip's turn that is done.
var _to_load: Array = PRELOAD.duplicate()
var _loading := "" # The clip a background thread is reading.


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
			image.generate_mipmaps()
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
	if not _apply_dust_bunny(model):
		return false
	for mesh_node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.name == "XiaoZhao_HairShadow":
			# This untextured auxiliary mesh requires the original Unity shadow shader.
			mesh_instance.visible = false
			continue
		var outlined := _store_smooth_normals(mesh_instance)
		for surface in mesh_instance.mesh.get_surface_count():
			var original := mesh_instance.mesh.surface_get_material(surface) as BaseMaterial3D
			if original == null:
				continue
			mesh_instance.set_surface_override_material(surface, _toon_material(original, outlined))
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
	_cache_pose_bones()
	_locate_blade_tip()
	native_animator = AnimationPlayer.new()
	native_animator.name = "OriginalAnimationPlayer"
	native_animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	native_animator.root_node = NodePath("..")
	skeleton.add_child(native_animator)
	_native_library = AnimationLibrary.new()
	native_animator.add_animation_library("", _native_library)
	native_animator.animation_finished.connect(_on_original_finished)
	play_original("Idle_Loop", false)
	set_sword_visible(true)
	return true

# The Dust Bunny outfit (fan-made ZZZ skin mod, see CREDITS.txt) replaces
# Zhao's body, hair, face and sword meshes. Her skeleton, animations,
# effects and sounds stay exactly as they are: the mod GLB carries the
# same bind pose and per-part JOINTS_0 palettes in the FBX cluster order
# of the original meshes, but its geometry comes from the source buffers
# in mirrored Y-up space, while the ufbx-imported bind space stays Z-up
# like the raw FBX: vertices convert as (x, y, z) -> (-x, -z, y) and the
# winding reverses with the mirror. JOINTS_0 slots map to the original
# meshes' Skin binds by bone name.
func _apply_dust_bunny(model: Node3D) -> bool:
	var bytes := FileAccess.get_file_as_bytes(DUST_BUNNY_MODEL)
	if bytes.size() < 28 or bytes.decode_u32(0) != 0x46546C67:
		push_error("Dust Bunny GLB missing or unreadable")
		return false
	var json_len := bytes.decode_u32(12)
	var gltf_v: Variant = JSON.parse_string(bytes.slice(20, 20 + json_len).get_string_from_utf8())
	if typeof(gltf_v) != TYPE_DICTIONARY:
		push_error("Dust Bunny GLB header unreadable")
		return false
	var gltf: Dictionary = gltf_v
	if gltf.is_empty():
		push_error("Dust Bunny GLB header unreadable")
		return false
	var bin_start := 20 + json_len
	var bin_len := bytes.decode_u32(bin_start)
	var bin: PackedByteArray = bytes.slice(bin_start + 8, bin_start + 8 + bin_len)
	var buffer_views: Array = gltf.get("bufferViews", [])
	var accessors: Array = gltf.get("accessors", [])
	var materials: Array = gltf.get("materials", [])
	var images: Array = gltf.get("images", [])
	var textures: Array = gltf.get("textures", [])
	var parts := {
		"XiaoZhao_Body_1": ["ZhaoBody", DUST_BUNNY_BODY_BONES],
		"XiaoZhao_Body_2": ["ZhaoHair", DUST_BUNNY_HAIR_BONES],
		"XiaoZhao_Face": ["ZhaoFace", DUST_BUNNY_FACE_BONES],
		"XiaoZhao_Weapon": ["ZhaoSword", DUST_BUNNY_SWORD_BONES],
	}
	for part_name in parts:
		var spec: Array = parts[part_name]
		var target := model.find_child(part_name, true, false) as MeshInstance3D
		if target == null or target.skin == null:
			push_error("Dust Bunny target part missing: " + part_name)
			return false
		var mod_mesh: Dictionary = {}
		for m_v in gltf.get("meshes", []):
			var m: Dictionary = m_v
			if String(m.get("name", "")) == String(spec[0]):
				mod_mesh = m
				break
		if mod_mesh.is_empty():
			push_error("Dust Bunny mesh missing: " + String(spec[0]))
			return false
		var slot_bones: Array = spec[1]
		if not _swap_dust_bunny_part(target, mod_mesh, slot_bones, buffer_views, accessors, materials, images, textures, bin, String(spec[0]) == "ZhaoSword"):
			return false
	dust_bunny_applied = true
	# The sword geometry is flipped inside _swap_dust_bunny_part(); recompute
	# the blade tip so sword_tip_position() reflects the flipped mesh.
	_locate_blade_tip()
	return true


func _glb_comp_size(ctype: int) -> int:
	match ctype:
		5126, 5125:
			return 4
		5123, 5122:
			return 2
		_:
			return 1


func _glb_read(accessors: Array, buffer_views: Array, bin: PackedByteArray, index: int) -> PackedFloat32Array:
	var acc: Dictionary = accessors[index]
	var bv: Dictionary = buffer_views[int(acc.get("bufferView", 0))]
	var start: int = int(bv.get("byteOffset", 0)) + int(acc.get("byteOffset", 0))
	var comps_i := int({"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}.get(String(acc.get("type", "SCALAR")), 1))
	var ctype := int(acc.get("componentType", 5126))
	var stride: int = int(bv.get("byteStride", comps_i * _glb_comp_size(ctype)))
	var normalized := bool(acc.get("normalized", false))
	var count := int(acc.get("count", 0))
	var out := PackedFloat32Array()
	out.resize(count * comps_i)
	for i in count:
		for c in comps_i:
			var o := start + i * stride + c * _glb_comp_size(ctype)
			var v := 0.0
			match ctype:
				5126:
					v = bin.decode_float(o)
				5123:
					v = float(bin.decode_u16(o))
				5121:
					v = float(bin.decode_u8(o))
				5125:
					v = float(bin.decode_u32(o))
			if normalized:
				if ctype == 5121:
					v /= 255.0
				elif ctype == 5123:
					v /= 65535.0
			out[i * comps_i + c] = v
	return out


func _half_to_float(h: int) -> float:
	var sign := -1.0 if (h & 0x8000) != 0 else 1.0
	var exp: int = (h >> 10) & 0x1F
	var frac: int = h & 0x3FF
	if exp == 0:
		return sign * float(frac) / 1024.0 * pow(2.0, -14.0)
	if exp == 31:
		return sign * (INF if frac == 0 else NAN)
	return sign * (1.0 + float(frac) / 1024.0) * pow(2.0, float(exp - 15))


func _read_uvs(accessors: Array, buffer_views: Array, bin: PackedByteArray, index: int, count: int) -> PackedVector2Array:
	# The Dust Bunny Body/Hair/Sword UV accessors declare float32 pairs but
	# store half-float pairs (plus 4 spare bytes per vertex); the Face
	# accessor is genuine float32. Reading the packed form as float32
	# collapses U to ~0 and smears the outfit. Sample the packed pairs
	# directly (u, v): the bunny textures are painted for direct sampling
	# (flipping V here samples the wrong islands: purple shoes, striped
	# legs). Detection: packed float32 reinterpretation reads near zero.
	var out := PackedVector2Array()
	out.resize(count)
	var acc: Dictionary = accessors[index]
	var bv: Dictionary = buffer_views[int(acc.get("bufferView", 0))]
	var start: int = int(bv.get("byteOffset", 0)) + int(acc.get("byteOffset", 0))
	var stride: int = int(bv.get("byteStride", 0))
	if stride <= 0 and count > 0:
		stride = int(bv.get("byteLength", 0)) / count
	var packed := count > 0 and stride >= 4
	if packed:
		var sample: int = mini(count, 256)
		for i in sample:
			var o: int = start + i * stride
			if o + 4 > bin.size() or bin.decode_float(o) > 0.02:
				packed = false
				break
	if packed:
		for i in count:
			var oo: int = start + i * stride
			out[i] = Vector2(_half_to_float(bin.decode_u16(oo)), _half_to_float(bin.decode_u16(oo + 2)))
	else:
		var uvf := _glb_read(accessors, buffer_views, bin, index)
		for i in count:
			out[i] = Vector2(uvf[i * 2], uvf[i * 2 + 1])
	return out

func _swap_dust_bunny_part(target: MeshInstance3D, mod_mesh: Dictionary, slot_bones: Array, buffer_views: Array, accessors: Array, materials: Array, images: Array, textures: Array, bin: PackedByteArray, is_sword: bool = false) -> bool:
	var skin := target.skin
	var remap := PackedInt32Array()
	remap.resize(slot_bones.size())
	for slot in slot_bones.size():
		var bind := -1
		var wanted := String(slot_bones[slot])
		for j in skin.get_bind_count():
			if String(skin.get_bind_name(j)) == wanted:
				bind = j
				break
		if bind < 0:
			# ufbx does not name binds after the bones: resolve through the
			# skeleton bone index instead (as _locate_blade_tip does).
			var bone_idx := skeleton.find_bone(wanted)
			if bone_idx >= 0:
				for j in skin.get_bind_count():
					if skin.get_bind_bone(j) == bone_idx:
						bind = j
						break
		if bind < 0:
			push_error("Dust Bunny bone not in the original skin: " + String(slot_bones[slot]) + " (binds=" + str(skin.get_bind_count()) + ")")
			return false
		remap[slot] = bind
	var rebuilt := ArrayMesh.new()
	for prim_v in mod_mesh.get("primitives", []):
		var prim: Dictionary = prim_v
		var attrs: Dictionary = prim.get("attributes", {})
		if not attrs.has("POSITION") or not attrs.has("JOINTS_0"):
			push_error("Dust Bunny primitive lacks skinning attributes")
			return false
		var posf := _glb_read(accessors, buffer_views, bin, int(attrs["POSITION"]))
		var nrmf := _glb_read(accessors, buffer_views, bin, int(attrs["NORMAL"]))
		var jouf := _glb_read(accessors, buffer_views, bin, int(attrs["JOINTS_0"]))
		var weif := _glb_read(accessors, buffer_views, bin, int(attrs["WEIGHTS_0"]))
		var count := posf.size() / 3
		var verts := PackedVector3Array()
		verts.resize(count)
		var normals := PackedVector3Array()
		normals.resize(count)
		var uvs := _read_uvs(accessors, buffer_views, bin, int(attrs["TEXCOORD_0"]), count)
		var bones := PackedInt32Array()
		bones.resize(count * 4)
		var weights := PackedFloat32Array()
		weights.resize(count * 4)
		for i in count:
			verts[i] = Vector3(-posf[i * 3], -posf[i * 3 + 2], posf[i * 3 + 1])
			normals[i] = Vector3(-nrmf[i * 3], -nrmf[i * 3 + 2], nrmf[i * 3 + 1])
			for k in 4:
				bones[i * 4 + k] = remap[int(jouf[i * 4 + k] + 0.5)]
				weights[i * 4 + k] = weif[i * 4 + k]
		# The Dust Bunny sickle is authored with its blade facing backwards: in
		# the idle pose the tip sits behind her (grip->tip dot forward ~ -0.98)
		# where it should point forward. Flip the weapon geometry 180 degrees
		# about the X axis through the grip (Prop1) so the blade faces forward
		# again. This is a rigid rotation of the bind pose, so the grip stays in
		# her hand and sword_tip_position() (which reads the same bind offset)
		# stays consistent with the rendered blade.
		if is_sword:
			# Flip the weapon geometry 180 degrees about the bone-local X axis
			# through the grip (the bone origin in bone-local space) so the
			# blade faces forward instead of backward. In bone-local space the
			# flip is simply (x, y, z) -> (x, -y, -z). Composing with the bind
			# pose maps it back to mesh-local space as a single rigid transform,
			# so the grip stays anchored to Prop1 and normals rotate correctly.
			var prop_bone := skeleton.find_bone("Bip001 Prop1")
			var bind_idx := -1
			if prop_bone >= 0:
				for j in target.skin.get_bind_count():
					if target.skin.get_bind_bone(j) == prop_bone:
						bind_idx = j
						break
			print("FLIPDEBUG is_sword=%s prop_bone=%d bind_idx=%d count=%d" % [is_sword, prop_bone, bind_idx, count])
			if bind_idx >= 0:
				var bp := target.skin.get_bind_pose(bind_idx)
				var flip := Transform3D(Basis.from_euler(Vector3(PI, 0.0, 0.0)), Vector3.ZERO)
				var mesh_flip: Transform3D = bp.affine_inverse() * flip * bp
				print("FLIPDEBUG flip_basis=%s mesh_flip_basis=%s" % [str(flip.basis), str(mesh_flip.basis)])
				for i in count:
					verts[i] = mesh_flip * verts[i]
					normals[i] = mesh_flip.basis * normals[i]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		if prim.has("indices"):
			var idxf := _glb_read(accessors, buffer_views, bin, int(prim["indices"]))
			var idx := PackedInt32Array()
			idx.resize(idxf.size())
			for t in range(0, idxf.size(), 3):
				idx[t] = int(idxf[t] + 0.5)
				idx[t + 1] = int(idxf[t + 2] + 0.5)
				idx[t + 2] = int(idxf[t + 1] + 0.5)
			arrays[Mesh.ARRAY_INDEX] = idx
		else:
			for t in range(0, count - 2, 3):
				var tv := verts[t + 1]
				verts[t + 1] = verts[t + 2]
				verts[t + 2] = tv
				var tn := normals[t + 1]
				normals[t + 1] = normals[t + 2]
				normals[t + 2] = tn
				var tu := uvs[t + 1]
				uvs[t + 1] = uvs[t + 2]
				uvs[t + 2] = tu
				for k in 4:
					var tb := bones[(t + 1) * 4 + k]
					bones[(t + 1) * 4 + k] = bones[(t + 2) * 4 + k]
					bones[(t + 2) * 4 + k] = tb
					var tw := weights[(t + 1) * 4 + k]
					weights[(t + 1) * 4 + k] = weights[(t + 2) * 4 + k]
					weights[(t + 2) * 4 + k] = tw
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		rebuilt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, 0)
		rebuilt.surface_set_material(rebuilt.get_surface_count() - 1, _dust_bunny_material(prim, materials, images, textures, buffer_views, bin))
	target.mesh = rebuilt
	return true


func _dust_bunny_material(prim: Dictionary, materials: Array, images: Array, textures: Array, buffer_views: Array, bin: PackedByteArray) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.9
	var tex: Texture2D = null
	if prim.has("material") and int(prim["material"]) < materials.size():
		var md: Dictionary = materials[int(prim["material"])]
		var pbr: Dictionary = md.get("pbrMetallicRoughness", {})
		if pbr.has("baseColorTexture"):
			var tex_dict: Dictionary = pbr["baseColorTexture"]
			var td: Dictionary = textures[int(tex_dict.get("index", 0))]
			var imd: Dictionary = images[int(td.get("source", 0))]
			if imd.has("bufferView"):
				var bv: Dictionary = buffer_views[int(imd["bufferView"])]
				var off := int(bv.get("byteOffset", 0))
				var png: PackedByteArray = bin.slice(off, off + int(bv.get("byteLength", 0)))
				var image := Image.new()
				if image.load_png_from_buffer(png) == OK:
					if image.get_width() > 1024 or image.get_height() > 1024:
						image.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
					image.generate_mipmaps()
					tex = ImageTexture.create_from_image(image)
					# A Face-bearing path keeps _toon_material's face settings.
					tex.take_over_path("res://game/characters/zhao/dustbunny/" + String(imd.get("name", "dustbunny.png")))
	mat.albedo_texture = tex
	return mat



# The supplied vertex colours and alpha are Unity shader masks, not albedo or
# opacity, so only the diffuse map reaches the toon shader.
func _toon_material(original: BaseMaterial3D, outlined: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TOON
	material.set_shader_parameter("albedo_tint", original.albedo_color)
	material.set_shader_parameter("rim_light", 0.24)
	var texture := original.albedo_texture
	if texture != null:
		material.set_shader_parameter("albedo_tex", texture)
		if "Face" in texture.resource_path:
			# Keep small facial features clean: fewer light steps across the cheeks.
			material.set_shader_parameter("lit_edge", 0.10)
			material.set_shader_parameter("mid_edge", -0.35)
			material.set_shader_parameter("rim_gain", 0.0)
			material.set_shader_parameter("rim_light", 0.0)
	if outlined:
		var line := ShaderMaterial.new()
		line.shader = OUTLINE
		material.next_pass = line
	return material

# Average the normals of vertices that share a place and keep them in TANGENT
# (unused here, and skinned with the bones), which closes the outline at seams.
func _store_smooth_normals(instance: MeshInstance3D) -> bool:
	var source := instance.mesh as ArrayMesh
	if source == null or source.get_blend_shape_count() > 0:
		return false
	var sums := {}
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		if normals.size() != vertices.size():
			return false
		for v in vertices.size():
			var key := vertices[v].snappedf(0.0001)
			sums[key] = sums.get(key, Vector3.ZERO) + normals[v]
	var rebuilt := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var tangents := PackedFloat32Array()
		tangents.resize(vertices.size() * 4)
		for v in vertices.size():
			var sum: Vector3 = sums[vertices[v].snappedf(0.0001)]
			var smooth_normal := sum.normalized() if sum.length_squared() > 0.0001 else normals[v]
			tangents[v * 4] = smooth_normal.x
			tangents[v * 4 + 1] = smooth_normal.y
			tangents[v * 4 + 2] = smooth_normal.z
			tangents[v * 4 + 3] = 1.0
		arrays[Mesh.ARRAY_TANGENT] = tangents
		# Unity-only channels; nothing here reads them.
		for channel in range(Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM3 + 1):
			arrays[channel] = null
		var flags := source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		rebuilt.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays, [], {}, flags)
		rebuilt.surface_set_material(surface, source.surface_get_material(surface))
	# Twice as strict as elsewhere: she is always looked at from close by.
	instance.mesh = WORLD_ART.with_lods(rebuilt)
	instance.lod_bias = 2.0
	return rebuilt.get_surface_count() > 0

# Clips are up to 4 MB. They are read one after another on a background thread
# after the start, so neither the first run nor the first combo hitches.
func _process(_delta: float) -> void:
	if native_animator == null or Engine.get_process_frames() % 4 > 0:
		return
	if not _loading.is_empty():
		if ResourceLoader.load_threaded_get_status(NATIVE_CLIPS + _loading + ".res") != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_prepare(_loading)
	elif _to_load.is_empty():
		set_process(false)
	else:
		var clip: String = _to_load.pop_front()
		if _native_library.has_animation(clip):
			return
		if OS.has_feature("web"): # No threads there.
			_prepare(clip)
		elif ResourceLoader.load_threaded_request(NATIVE_CLIPS + clip + ".res", "Animation", false, ResourceLoader.CACHE_MODE_IGNORE) == OK:
			_loading = clip

# Her own copy of a clip, which may be edited; waits if it is being read.
func _read(clip: String) -> Animation:
	var path := NATIVE_CLIPS + clip + ".res"
	if clip == _loading:
		_loading = ""
		return ResourceLoader.load_threaded_get(path) as Animation
	return ResourceLoader.load(path, "Animation", ResourceLoader.CACHE_MODE_IGNORE) as Animation

func _exit_tree() -> void:
	if not _loading.is_empty():
		_read(_loading)

func _prepare(clip: String) -> bool:
	if not _native_library.has_animation(clip):
		var animation := _read(clip)
		if animation == null:
			push_error("Missing Zhao animation: " + clip)
			return false
		# Keep exported samples intact, but remove horizontal root displacement
		# at runtime: CharacterBody3D owns world movement and collision. Several
		# original evade clips otherwise pull the skin metres away from its body.
		for track in animation.get_track_count():
			if animation.track_get_type(track) != Animation.TYPE_POSITION_3D or str(animation.track_get_path(track)) != ".:Bip001" or animation.track_get_key_count(track) == 0:
				continue
			# Only this track is needed twice, not the whole clip.
			var original := Animation.new()
			original.length = animation.length
			original.loop_mode = animation.loop_mode
			animation.copy_track(track, original)
			_original_root_tracks[clip] = {"animation": original, "track": 0}
			for key in animation.track_get_key_count(track):
				var point: Vector3 = animation.track_get_key_value(track, key)
				point.x = 0.0
				point.z = 0.0
				if LEAP_SHARE.has(clip) and point.y > LEAP_FROM:
					point.y = LEAP_FROM + (point.y - LEAP_FROM) * float(LEAP_SHARE[clip])
				animation.track_set_key_value(track, key, point)
		_native_library.add_animation(clip, animation)
	return true

func play_original(clip: String, action: bool = true, blend_time: float = -1.0) -> float:
	if native_animator == null or not _prepare(clip):
		return 0.0
	_native_action = action
	if action:
		# Forget the previous walk/run. Without this, a run that was cut by a dash
		# still counted as "already running" and the idle pose slid along frozen.
		_locomotion_state = "action"
		if str(native_animator.current_animation) == clip:
			native_animator.seek(0.0, true)
	# A short manual crossfade keeps authored hands, sword and feet continuous
	# across action starts, recovery clips, locomotion and the return to idle.
	var blend := blend_time if blend_time >= 0.0 else 0.12
	native_animator.play(clip, blend)
	native_animator.speed_scale = FIXED_PACE.get(clip, 1.0)
	set_sword_visible(not clip.begins_with(CITY))
	return _native_library.get_animation(clip).length

# Advance exactly once per physics tick; attack horizontal displacement comes
# from the unmodified source track, while the displayed root stays in-place.
func advance_original(delta: float, freeze: bool = false) -> Vector3:
	if pose_mode != "none" and not _pose_transitioning_out:
		_pose_time += delta
		_pose_blend = minf(1.0, _pose_blend + delta * 2.5)
		_apply_custom_pose()
		return Vector3.ZERO
	if native_animator == null or not native_animator.is_playing() or freeze:
		return Vector3.ZERO
	var clip := str(native_animator.current_animation)
	var root_delta := Vector3.ZERO
	var coasts := clip.begins_with("MainCity_Run_End") or clip.begins_with("MainCity_Walk_End")
	if (coasts or clip.begins_with("Attack_") or clip.begins_with("SwitchIn_") or clip.begins_with("ParryAid")) and _original_root_tracks.has(clip):
		var source: Dictionary = _original_root_tracks[clip]
		var anim: Animation = source.animation
		var track: int = source.track
		var start := native_animator.current_animation_position
		var finish := minf(start + delta * native_animator.speed_scale, anim.length)
		var a := anim.position_track_interpolate(track, start)
		var b := anim.position_track_interpolate(track, finish)
		root_delta = b - a
		root_delta.y = 0.0
		root_delta = skeleton.global_basis * root_delta
		root_delta.y = 0.0
	native_animator.advance(delta)
	return root_delta

func _on_original_finished(clip: StringName) -> void:
	var name := str(clip)
	if NEXT.has(name) and _native_action:
		play_original(NEXT[name], true, 0.04)
	elif ATTACK_ENDS.has(name):
		# The strike is over, so control returns at once. The authored recovery is
		# only decoration while standing still; any input replaces it.
		_locomotion_state = "attack_end"
		play_original(ATTACK_ENDS[name], false, 0.14)
	elif _native_action:
		release_action()
	elif _locomotion_state in ["run_start", "turn_back"]:
		_enter("run", _of_set("Run_Loop"), 0.12)
	elif _locomotion_state in ["walk_start", "run_to_walk"]:
		# The unarmed starts end on the other foot.
		_enter("walk", _of_set("Walk_Loop"), 0.12, 0.5 if exploring else 0.0)
	else:
		_enter("idle", _of_set("Idle_Loop"), 0.16)

## Hand the body back to locomotion; update_pose() picks the clip this same tick.
func release_action() -> void:
	_native_action = false
	_locomotion_state = "free"

## The strike is over but its clip runs on as decoration; any input replaces it.
func settle() -> void:
	_native_action = false
	_locomotion_state = "attack_end"

## 0..1: the blade and its outline burn orange.
func heat_blade(amount: float) -> void:
	for blade in [weapon, weapon02]:
		var mesh_node := blade as MeshInstance3D
		if mesh_node == null:
			continue
		for surface in mesh_node.mesh.get_surface_count():
			var material := mesh_node.get_surface_override_material(surface) as ShaderMaterial
			if material == null:
				continue
			material.set_shader_parameter("glow", Vector3(1.0, 0.36, 0.04) * amount)
			var line := material.next_pass as ShaderMaterial
			if line != null:
				line.set_shader_parameter("line_color", Color(0.045, 0.055, 0.11).lerp(Color(1.0, 0.42, 0.06), amount))
				line.set_shader_parameter("line_pixels", lerpf(1.7, 4.6, amount))

func action_clip() -> String:
	return str(native_animator.current_animation) if native_animator != null and _native_action else ""

func skip_to(at: float) -> void:
	native_animator.seek(at, false)

## Any authored clip on the body, including the recovery clips after an attack.
func playing_clip() -> String:
	return str(native_animator.current_animation) if native_animator != null else ""

func action_position() -> float:
	return native_animator.current_animation_position if native_animator != null and native_animator.is_playing() else 0.0

func _of_set(clip: String) -> String:
	return CITY + clip if exploring else clip

func _enter(state: String, clip: String, blend: float, phase := 0.0) -> void:
	_locomotion_state = state
	_state_time = 0.0
	play_original(clip, false, blend)
	if phase > 0.0:
		native_animator.seek(phase * native_animator.current_animation_length, false)
	if TURN_SIDE.has(clip):
		_turned = 0.0

## Change gait on the same foot.
func _shift(state: String, clip: String, blend := 0.18) -> void:
	var old := playing_clip()
	var phase := 0.0
	if LEFT_FORWARD.has(old) and LEFT_FORWARD.has(clip):
		phase = fposmod(action_position() / native_animator.current_animation_length - float(LEFT_FORWARD[old]) + float(LEFT_FORWARD[clip]), 1.0)
	_enter(state, clip, blend, phase)

func _left_leads() -> bool:
	return skeleton.get_bone_global_pose(_feet[0]).origin.z > skeleton.get_bone_global_pose(_feet[1]).origin.z

## Standing in a calm pose (for the idle voice lines).
func resting() -> bool:
	return not _native_action and _locomotion_state == "idle"

func sprinting() -> bool:
	return not _native_action and _locomotion_state == "sprint"

func turning() -> bool:
	return not _native_action and _turned < 0.999 and _locomotion_state in ["turn", "turn_back"]

## The standing turn keeps her feet in place until she faces the new way.
func holds_feet() -> bool:
	return _locomotion_state == "turn" and turning()

## The heading of this tick while a turn clip plays: it follows the authored
## turn and always ends on `target`, also when that moves meanwhile.
func turn_toward(yaw: float, target: float) -> float:
	var clip := playing_clip()
	var curve: PackedFloat32Array = native_animator.get_animation(clip).get_meta("turn", PackedFloat32Array([0.0, 1.0]))
	var at := clampf(action_position() * 60.0, 0.0, curve.size() - 1.0)
	var done := lerpf(curve[int(at)], curve[mini(int(at) + 1, curve.size() - 1)], fmod(at, 1.0))
	var part := clampf((done - _turned) / maxf(1.0 - _turned, 0.001), 0.0, 1.0)
	_turned = maxf(_turned, done)
	var rest := angle_difference(yaw, target)
	if rest * float(TURN_SIDE[clip]) < -0.9:
		rest += TAU * float(TURN_SIDE[clip])
	return yaw + rest * part

## Locomotion follows the stick (0..1) first, so a held stick can never leave the
## body gliding in idle. `turn` is the angle from her heading to the stick;
## `explore` is false while enemies are near.
func update_pose(speed: float, input_strength: float, delta := 1.0 / 60.0, turn := 0.0, explore := false) -> void:
	if pose_mode != "none" or _pose_transitioning_out:
		exploring = explore
		return
	if native_animator == null or _native_action:
		exploring = explore
		return
	_state_time += delta
	if explore != exploring:
		exploring = explore
		_change_set()
	if input_strength > 0.1:
		_released = 0.0
		_move(speed, input_strength, turn)
	else:
		_released += delta
		_settle(speed)
	var clip := playing_clip()
	if PACE.has(clip):
		native_animator.speed_scale = clampf(speed / float(PACE[clip][0]), PACE[clip][1], PACE[clip][2])

# An enemy came near or the fight is over: same gait, other set of clips.
func _change_set() -> void:
	match _locomotion_state:
		"idle":
			_enter("idle", _of_set("Idle_Loop"), 0.28)
		"run", "sprint":
			_shift("run", _of_set("Run_Loop"))
		"walk", "run_to_walk":
			_shift("walk", _of_set("Walk_Loop"))

func _move(speed: float, stick: float, turn: float) -> void:
	var running := _locomotion_state in ["run", "run_start", "sprint", "turn_back"]
	var run := stick >= (0.45 if running else 0.55)
	if _locomotion_state == "turn_back" and turning():
		return
	# About-face at speed. The clip cannot blend with itself, so a second one
	# right behind the first is an ordinary quick turn.
	var back := _of_set("Run_TurnBack") if exploring else "TurnBack"
	if run and speed > 2.0 and absf(turn) > deg_to_rad(125.0) and (running or _locomotion_state == "run_end") and playing_clip() != back:
		_enter("turn_back", back, 0.10)
		return
	if run:
		if running:
			if exploring and _locomotion_state == "run" and stick >= 0.9 and _state_time > SPRINT_AFTER:
				_shift("sprint", "MainCity_Sprint_Loop")
			elif _locomotion_state == "sprint" and stick < 0.8:
				_shift("run", _of_set("Run_Loop"))
			return
		# Launch from a standstill, but resume at full stride after an action.
		var standing := _locomotion_state in ["idle", "run_end", "walk_end", "turn"] and speed < 2.0
		standing = standing or (_locomotion_state == "walk_start" and _state_time < 0.35 and speed < 3.0)
		if standing:
			_enter("run_start", _of_set("Run_Start"), 0.12)
		else:
			_shift("run", _of_set("Run_Loop"), 0.14)
		return
	match _locomotion_state:
		"walk", "walk_start", "run_to_walk":
			pass
		"turn":
			if not turning():
				_enter("walk_start", _of_set("Walk_Start"), 0.16)
		"run", "sprint", "run_start", "turn_back":
			if exploring and (_locomotion_state != "run_start" or _state_time > 0.4):
				_enter("run_to_walk", "MainCity_RunToWalk", 0.18)
			else:
				_shift("walk", _of_set("Walk_Loop"))
		"idle", "run_end", "walk_end":
			if exploring and absf(turn) > deg_to_rad(60.0) and speed < 1.0:
				_enter("turn", "MainCity_TurnAround_L" if turn > 0.0 else "MainCity_TurnAround_R", 0.12)
			else:
				_enter("walk_start", _of_set("Walk_Start"), 0.14)
		_:
			_shift("walk", _of_set("Walk_Loop"), 0.14)

func _settle(speed: float) -> void:
	match _locomotion_state:
		"run", "run_start", "sprint", "turn_back":
			if _locomotion_state == "turn_back" and _turned < 0.6:
				return
			if exploring:
				# A thumb crossing the middle of the stick is no stop yet.
				if _released < 0.07:
					return
				if _locomotion_state == "run_start" and _state_time < 0.3:
					_enter("idle", "MainCity_Idle_Loop", 0.22)
				else:
					_enter("run_end", "MainCity_Run_End_L" if _left_leads() else "MainCity_Run_End_R", 0.14)
			elif speed <= 0.3:
				_enter("run_end", "Run_End", 0.12)
		"walk", "walk_start", "run_to_walk":
			if _locomotion_state == "walk_start" and _state_time < 0.3:
				_enter("idle", _of_set("Idle_Loop"), 0.22)
			elif exploring:
				if _released >= 0.07:
					_enter("walk_end", "MainCity_Walk_End_L" if _left_leads() else "MainCity_Walk_End_R", 0.16)
			elif speed <= 0.3:
				_enter("walk_end", "Walk_End", 0.16)
		"idle":
			# Now and then she shifts to another calm pose.
			if exploring and playing_clip() == "MainCity_Idle_Loop" and _state_time > 14.0:
				_enter("idle", "MainCity_Stand_Idle01_Loop", 0.5)
			elif playing_clip() == "MainCity_Stand_Idle01_Loop" and _state_time > 6.4:
				_enter("idle", "MainCity_Idle_Loop", 0.5)
		"run_end", "walk_end", "attack_end", "turn":
			pass
		_:
			_enter("idle", _of_set("Idle_Loop"), 0.16)

func set_sword_visible(value: bool) -> void:
	var clip: String = playing_clip()
	var city_clip: bool = clip.is_empty() or clip.begins_with(CITY)
	var armed: bool = _native_action or _locomotion_state in ["attack_end", "action"] or not city_clip
	var effective: bool = value and pose_mode == "none" and (not exploring or armed)
	if is_instance_valid(weapon):
		weapon.visible = effective
	if is_instance_valid(weapon02):
		weapon02.visible = effective

## Switch Zhao cleanly between standing ("none"), seated ("sit"), and lying ("lie").
func set_pose_mode(mode: String) -> void:
	if mode == pose_mode and not _pose_transitioning_out:
		return
	if skeleton == null or native_animator == null:
		pose_mode = mode
		return
	if mode == "none":
		var was_posed := pose_mode != "none"
		pose_mode = "none"
		_pose_transitioning_out = false
		_pose_blend = 0.0
		_restore_rest_root()
		if was_posed:
			_native_action = false
			_locomotion_state = "idle"
			_enter("idle", _of_set("Idle_Loop"), 0.18)
		return
	if pose_mode == "none":
		# Sample a clean upright idle pose as our starting base.
		_native_action = false
		if exploring:
			play_original("MainCity_Idle_Loop", false, 0.0)
		else:
			play_original("Idle_Loop", false, 0.0)
		native_animator.seek(0.0, true)
		_save_rest_root()
	pose_mode = mode
	_pose_transitioning_out = false
	_pose_time = 0.0
	_pose_blend = 0.35
	set_sword_visible(false)
	_apply_custom_pose()
	_measure_active_pose_metrics()


func _cache_pose_bones() -> void:
	_bone_cache.clear()
	var names := {
		"root": "Bip001",
		"hips": "Bip001 Pelvis",
		"spine": "Bip001 Spine",
		"spine1": "Bip001 Spine1",
		"spine2": "Bip001 Spine2",
		"neck": "Bip001 Neck",
		"head": "Bip001 Head",
		"l_uarm": "Bip001 L UpperArm",
		"r_uarm": "Bip001 R UpperArm",
		"l_farm": "Bip001 L Forearm",
		"r_farm": "Bip001 R Forearm",
		"l_hand": "Bip001 L Hand",
		"r_hand": "Bip001 R Hand",
		"l_thigh": "Bip001 L Thigh",
		"r_thigh": "Bip001 R Thigh",
		"l_calf": "Bip001 L Calf",
		"r_calf": "Bip001 R Calf",
		"l_foot": "Bip001 L Foot",
		"r_foot": "Bip001 R Foot",
		"l_toe": "Bip001 L Toe0",
		"r_toe": "Bip001 R Toe0",
		"f_skirt": "Ctr_F_Skirt_01",
	}
	for k in names.keys():
		var idx := skeleton.find_bone(names[k])
		if idx >= 0:
			_bone_cache[k] = idx


func _save_rest_root() -> void:
	if skeleton == null:
		return
	_saved_base_rots.clear()
	var count := skeleton.get_bone_count()
	_saved_base_pos.resize(count)
	for i in range(count):
		_saved_base_rots.append(skeleton.get_bone_pose_rotation(i))
		_saved_base_pos[i] = skeleton.get_bone_pose_position(i)
	if _bone_cache.has("root"):
		_saved_rest_position = skeleton.get_bone_pose_position(_bone_cache["root"])
	_has_saved_rest = true


func _restore_rest_root() -> void:
	if skeleton == null or not _has_saved_rest:
		return
	var count := mini(skeleton.get_bone_count(), _saved_base_rots.size())
	for i in range(count):
		skeleton.set_bone_pose_rotation(i, _saved_base_rots[i])
		skeleton.set_bone_pose_position(i, _saved_base_pos[i])


func _rotate_bone_global(bone_idx: int, rot_basis: Basis) -> void:
	var parent := skeleton.get_bone_parent(bone_idx)
	var gp := skeleton.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var local_b := skeleton.get_bone_pose_rotation(bone_idx)
	var new_local := (gp.inverse() * rot_basis * gp * Basis(local_b)).orthonormalized()
	skeleton.set_bone_pose_rotation(bone_idx, new_local.get_rotation_quaternion())


func _aim_bone_child(bone_idx: int, child_idx: int, target_dir: Vector3) -> void:
	var from_v := skeleton.get_bone_global_pose(child_idx).origin - skeleton.get_bone_global_pose(bone_idx).origin
	if from_v.length_squared() < 0.00001:
		return
	var q := Quaternion(from_v.normalized(), target_dir.normalized())
	_rotate_bone_global(bone_idx, Basis(q))


func _model_dir(d: Vector3) -> Vector3:
	var axis_x := signf(skeleton.get_bone_global_rest(_bone_cache["l_thigh"]).origin.x - skeleton.get_bone_global_rest(_bone_cache["r_thigh"]).origin.x)
	if axis_x < 0.0:
		return Vector3(-d.x, d.y, d.z)
	return d


func standing_hip_above_origin() -> float:
	if skeleton == null or not _bone_cache.has("hips"):
		return 0.82
	var hip_y := skeleton.get_bone_global_pose(_bone_cache["hips"]).origin.y
	var foot_y := _rest_foot_y
	if _feet.size() == 2:
		foot_y = minf(skeleton.get_bone_global_pose(_feet[0]).origin.y, skeleton.get_bone_global_pose(_feet[1]).origin.y)
	return maxf(0.55, hip_y - foot_y)


func sitting_hip_above_origin() -> float:
	return _sit_hip_height


func lie_back_offset() -> float:
	return _lie_back_y


func lie_head_z_offset() -> float:
	return _lie_head_z


func _apply_custom_pose() -> void:
	if skeleton == null or not _bone_cache.has("root") or not _bone_cache.has("hips"):
		return
	# Reset cleanly to saved upright idle base before applying target pose so it never drifts.
	var root_idx: int = _bone_cache["root"]
	if _has_saved_rest:
		skeleton.set_bone_pose_position(root_idx, _saved_rest_position)
	var breath := sin(_pose_time * (1.5 if pose_mode == "lie" else 1.85))
	var w := smoothstep(0.0, 1.0, _pose_blend)

	_restore_rest_root()
	if pose_mode == "sit":
		_apply_sit_pose(breath, w)
	elif pose_mode == "lie":
		_apply_lie_pose(breath, w)


func _apply_sit_pose(breath: float, w: float) -> void:
	var root_idx: int = _bone_cache["root"]
	var hips_idx: int = _bone_cache["hips"]
	var hip_y := skeleton.get_bone_global_pose(hips_idx).origin.y
	var foot_y := _rest_foot_y
	if _feet.size() == 2:
		foot_y = minf(skeleton.get_bone_global_pose(_feet[0]).origin.y, skeleton.get_bone_global_pose(_feet[1]).origin.y)
	var thigh_len := 0.36
	if _bone_cache.has("l_thigh") and _bone_cache.has("l_calf"):
		thigh_len = skeleton.get_bone_global_pose(_bone_cache["l_thigh"]).origin.distance_to(skeleton.get_bone_global_pose(_bone_cache["l_calf"]).origin)
	var desired_sit_hip := clampf(thigh_len + 0.08, 0.40, 0.50)
	var drop := clampf((hip_y - foot_y) - desired_sit_hip, 0.24, 0.46) * w
	if _has_saved_rest:
		var base_pos := _saved_rest_position
		skeleton.set_bone_pose_position(root_idx, base_pos + Vector3(0.0, -drop, -0.06 * w))

	# Gentle relaxed upright torso with calm breathing
	if _bone_cache.has("spine"):
		_rotate_bone_global(_bone_cache["spine"], Basis(Vector3.RIGHT, deg_to_rad(5.0 * w)))
	if _bone_cache.has("spine1"):
		_rotate_bone_global(_bone_cache["spine1"], Basis(Vector3.RIGHT, deg_to_rad((3.0 + breath * 0.9) * w)))
	if _bone_cache.has("spine2"):
		_rotate_bone_global(_bone_cache["spine2"], Basis(Vector3.RIGHT, deg_to_rad((1.5 + breath * 0.6) * w)))
	if _bone_cache.has("head"):
		_rotate_bone_global(_bone_cache["head"], Basis(Vector3.RIGHT, deg_to_rad(-4.0 * w)))

	# Thighs horizontal forward, calves vertical down, feet flat on carriage floor
	if _bone_cache.has("l_thigh") and _bone_cache.has("l_calf"):
		_aim_bone_child(_bone_cache["l_thigh"], _bone_cache["l_calf"], _model_dir(Vector3(0.10, -0.05, 0.99)))
	if _bone_cache.has("r_thigh") and _bone_cache.has("r_calf"):
		_aim_bone_child(_bone_cache["r_thigh"], _bone_cache["r_calf"], _model_dir(Vector3(-0.10, -0.05, 0.99)))
	if _bone_cache.has("l_calf") and _bone_cache.has("l_foot"):
		_aim_bone_child(_bone_cache["l_calf"], _bone_cache["l_foot"], _model_dir(Vector3(0.02, -1.0, 0.06)))
	if _bone_cache.has("r_calf") and _bone_cache.has("r_foot"):
		_aim_bone_child(_bone_cache["r_calf"], _bone_cache["r_foot"], _model_dir(Vector3(-0.02, -1.0, 0.06)))
	if _bone_cache.has("l_foot") and _bone_cache.has("l_toe"):
		_aim_bone_child(_bone_cache["l_foot"], _bone_cache["l_toe"], _model_dir(Vector3(0.0, -0.06, 1.0)))
	if _bone_cache.has("r_foot") and _bone_cache.has("r_toe"):
		_aim_bone_child(_bone_cache["r_foot"], _bone_cache["r_toe"], _model_dir(Vector3(0.0, -0.06, 1.0)))

	# Arms resting calmly on lap/thighs
	if _bone_cache.has("l_uarm") and _bone_cache.has("l_farm"):
		_aim_bone_child(_bone_cache["l_uarm"], _bone_cache["l_farm"], _model_dir(Vector3(0.12, -0.82, 0.56)))
	if _bone_cache.has("l_farm") and _bone_cache.has("l_hand"):
		_aim_bone_child(_bone_cache["l_farm"], _bone_cache["l_hand"], _model_dir(Vector3(-0.20, -0.26, 0.94)))
	if _bone_cache.has("r_uarm") and _bone_cache.has("r_farm"):
		_aim_bone_child(_bone_cache["r_uarm"], _bone_cache["r_farm"], _model_dir(Vector3(-0.12, -0.82, 0.56)))
	if _bone_cache.has("r_farm") and _bone_cache.has("r_hand"):
		_aim_bone_child(_bone_cache["r_farm"], _bone_cache["r_hand"], _model_dir(Vector3(0.20, -0.26, 0.94)))

	_measure_active_pose_metrics()


func _apply_lie_pose(breath: float, w: float) -> void:
	var root_idx: int = _bone_cache["root"]
	var hips_idx: int = _bone_cache["hips"]
	var orig_hip_y := skeleton.get_bone_global_pose(hips_idx).origin.y
	if _has_saved_rest:
		skeleton.set_bone_pose_position(root_idx, _saved_rest_position)

	# Rotate pelvis into calm flat supine posture: head toward -Z (pillow), chest facing +Y (up)
	var tilt := deg_to_rad(-90.0) * w
	_rotate_bone_global(hips_idx, Basis(Vector3.RIGHT, tilt))
	# Rest pelvis low and level so her back and legs rest flat on the mattress
	var cur_hip := skeleton.get_bone_global_pose(hips_idx).origin
	var shift_y := (0.15 - cur_hip.y) * w
	var shift_z := (0.0 - cur_hip.z) * w
	var gp_root := skeleton.get_bone_global_pose(root_idx).basis
	var delta_local := gp_root.inverse() * Vector3(0.0, shift_y, shift_z)
	skeleton.set_bone_pose_position(root_idx, skeleton.get_bone_pose_position(root_idx) + delta_local)

	# Gentle calm breathing across chest, keeping back & head flat on the pillow
	if _bone_cache.has("spine"):
		_rotate_bone_global(_bone_cache["spine"], Basis(Vector3.RIGHT, deg_to_rad(breath * 0.45)))
	if _bone_cache.has("spine1"):
		_rotate_bone_global(_bone_cache["spine1"], Basis(Vector3.RIGHT, deg_to_rad(breath * 0.55)))
	if _bone_cache.has("spine2"):
		_rotate_bone_global(_bone_cache["spine2"], Basis(Vector3.RIGHT, deg_to_rad(breath * 0.45)))
	if _bone_cache.has("neck"):
		_rotate_bone_global(_bone_cache["neck"], Basis(Vector3.RIGHT, deg_to_rad(-2.5 * w)))
	if _bone_cache.has("head"):
		_rotate_bone_global(_bone_cache["head"], Basis(Vector3.RIGHT, deg_to_rad(-3.0 * w)))

	# Legs extended straight and flat along +Z (mattress length)
	if _bone_cache.has("l_thigh") and _bone_cache.has("l_calf"):
		_aim_bone_child(_bone_cache["l_thigh"], _bone_cache["l_calf"], _model_dir(Vector3(0.09, -0.04, 0.995)))
	if _bone_cache.has("r_thigh") and _bone_cache.has("r_calf"):
		_aim_bone_child(_bone_cache["r_thigh"], _bone_cache["r_calf"], _model_dir(Vector3(-0.09, -0.04, 0.995)))
	if _bone_cache.has("l_calf") and _bone_cache.has("l_foot"):
		_aim_bone_child(_bone_cache["l_calf"], _bone_cache["l_foot"], _model_dir(Vector3(0.04, -0.02, 0.998)))
	if _bone_cache.has("r_calf") and _bone_cache.has("r_foot"):
		_aim_bone_child(_bone_cache["r_calf"], _bone_cache["r_foot"], _model_dir(Vector3(-0.04, -0.02, 0.998)))
	if _bone_cache.has("l_foot") and _bone_cache.has("l_toe"):
		_aim_bone_child(_bone_cache["l_foot"], _bone_cache["l_toe"], _model_dir(Vector3(0.04, 0.45, 0.89)))
	if _bone_cache.has("r_foot") and _bone_cache.has("r_toe"):
		_aim_bone_child(_bone_cache["r_foot"], _bone_cache["r_toe"], _model_dir(Vector3(-0.04, 0.45, 0.89)))

	# Arms resting calmly flat beside torso on the mattress
	if _bone_cache.has("l_uarm") and _bone_cache.has("l_farm"):
		_aim_bone_child(_bone_cache["l_uarm"], _bone_cache["l_farm"], _model_dir(Vector3(0.22, -0.12, 0.97)))
	if _bone_cache.has("l_farm") and _bone_cache.has("l_hand"):
		_aim_bone_child(_bone_cache["l_farm"], _bone_cache["l_hand"], _model_dir(Vector3(-0.34, -0.14, 0.93)))
	if _bone_cache.has("r_uarm") and _bone_cache.has("r_farm"):
		_aim_bone_child(_bone_cache["r_uarm"], _bone_cache["r_farm"], _model_dir(Vector3(-0.22, -0.12, 0.97)))
	if _bone_cache.has("r_farm") and _bone_cache.has("r_hand"):
		_aim_bone_child(_bone_cache["r_farm"], _bone_cache["r_hand"], _model_dir(Vector3(0.34, -0.14, 0.93)))

	# Keep skirt flat and calm while lying
	if _bone_cache.has("f_skirt"):
		_rotate_bone_global(_bone_cache["f_skirt"], Basis(Vector3.RIGHT, deg_to_rad(-14.0 * w)))

	var _unused_y := orig_hip_y
	_measure_active_pose_metrics()


func _measure_active_pose_metrics() -> void:
	if skeleton == null or not _bone_cache.has("hips"):
		return
	if pose_mode == "sit":
		_sit_hip_height = skeleton.get_bone_global_pose(_bone_cache["hips"]).origin.y
	elif pose_mode == "lie":
		var hip_p := skeleton.get_bone_global_pose(_bone_cache["hips"]).origin
		var spine1_p := skeleton.get_bone_global_pose(_bone_cache["spine1"]).origin if _bone_cache.has("spine1") else hip_p
		var spine2_p := skeleton.get_bone_global_pose(_bone_cache["spine2"]).origin if _bone_cache.has("spine2") else spine1_p
		var head_p := skeleton.get_bone_global_pose(_bone_cache["head"]).origin if _bone_cache.has("head") else spine2_p
		# Approximate underside of torso/back/head bones (minus ~0.08 m body thickness)
		_lie_back_y = minf(minf(hip_p.y, spine1_p.y), head_p.y) - 0.08
		_lie_head_z = head_p.z

func _locate_blade_tip() -> void:
	var blade := weapon as MeshInstance3D
	var prop := skeleton.find_bone("Bip001 Prop1")
	if blade == null or blade.skin == null or prop < 0:
		return
	var grip := skeleton.get_bone_global_rest(prop).origin
	var farthest := 0.0
	for surface in blade.mesh.get_surface_count():
		var arrays := blade.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var stride := bones.size() / maxi(vertices.size(), 1)
		for v in vertices.size():
			var best := 0
			for k in stride:
				if weights[v * stride + k] > weights[v * stride + best]:
					best = k
			var bind := bones[v * stride + best]
			var bone := blade.skin.get_bind_bone(bind)
			if bone < 0:
				bone = skeleton.find_bone(blade.skin.get_bind_name(bind))
			if bone < 0:
				continue
			var offset := blade.skin.get_bind_pose(bind) * vertices[v]
			var distance := grip.distance_squared_to(skeleton.get_bone_global_rest(bone) * offset)
			if distance > farthest:
				farthest = distance
				_tip_bone = bone
				_tip_offset = offset

func sword_tip_position() -> Vector3:
	if skeleton == null:
		return global_position
	if _tip_bone < 0:
		return hand_position()
	return skeleton.global_transform * (skeleton.get_bone_global_pose(_tip_bone) * _tip_offset)

func sword_grip_position() -> Vector3:
	var prop := skeleton.find_bone("Bip001 Prop1") if skeleton != null else -1
	return skeleton.global_transform * skeleton.get_bone_global_pose(prop).origin if prop >= 0 else hand_position()

func hand_position() -> Vector3:
	if skeleton == null:
		return global_position + Vector3.UP * 0.6
	var hand := skeleton.find_bone("Bip001 R Hand")
	if hand < 0:
		return global_position + Vector3.UP * 0.6
	return skeleton.global_transform * (skeleton.get_bone_global_pose(hand) * Vector3(0.05, 0.0, 0.0))
