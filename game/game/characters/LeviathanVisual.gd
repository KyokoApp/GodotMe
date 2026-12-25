extends "res://game/characters/ZhaoVisual.gd"
## Leviathan - the school-uniform girl with the giant anchor.
##
## She is imported straight from the supplied FBX: one skeleton (63 bones), the
## body, face, hair and anchor meshes already skinned to it, and the 96 original
## animation clips as imported animation stacks. Her own clips are played under
## the names the game already uses (the same names Zhao's clips answer to), so
## the whole combat suite - five-step combo, held ATK charge, SKILL, ULT, parry,
## counter, perfect dodge, sitting and lying down - runs on her unchanged.
##
## Everything the base visual does (poses, retargeting calibration, blade tip,
## sitting/lying metrics) only touches Bip001 humanoid bones, which her rig has.

const MODEL_PATH := "res://game/characters/leviathan/102701_tpose.fbx"
const TEXTURE_DIR := "res://game/characters/leviathan/textures/"
const HEIGHT := 1.62 # Metres from the sole to the top of her head.
const BONES := {
	"Root": "Bip001",
	"Hips": "Bip001 Pelvis",
	"Spine": "Bip001 Spine",
	"Chest": "Bip001 Spine1",
	"UpperChest": "Bip001 Spine1",
	"Neck": "Bip001 Neck",
	"Head": "Bip001 Head",
	"LeftShoulder": "Bip001 L Clavicle",
	"LeftUpperArm": "Bip001 L UpperArm",
	"LeftLowerArm": "Bip001 L Forearm",
	"LeftHand": "Bip001 L Hand",
	"RightShoulder": "Bip001 R Clavicle",
	"RightUpperArm": "Bip001 R UpperArm",
	"RightLowerArm": "Bip001 R Forearm",
	"RightHand": "Bip001 R Hand",
	"LeftUpperLeg": "Bip001 L Thigh",
	"LeftLowerLeg": "Bip001 L Calf",
	"LeftFoot": "Bip001 L Foot",
	"LeftToes": "Bip001 L Toe0",
	"RightUpperLeg": "Bip001 R Thigh",
	"RightLowerLeg": "Bip001 R Calf",
	"RightFoot": "Bip001 R Foot",
	"RightToes": "Bip001 R Toe0",
}
# The game's clip names on the left; her own authored clips on the right.
const CLIPS := {
	"Idle_Loop": "stand", "MainCity_Idle_Loop": "idle", "MainCity_Stand_Idle01_Loop": "stand_battle",
	"Run_Start": "run_start", "MainCity_Run_Start": "run_start",
	"Run_Loop": "run", "MainCity_Run_Loop": "run", "MainCity_Sprint_Loop": "run",
	"Run_End": "stop", "MainCity_Run_End_L": "stop", "MainCity_Run_End_R": "stop_near",
	"MainCity_Run_TurnBack": "run_turnround_left", "TurnBack": "run_turnround_left",
	"Walk_Start": "run_start", "MainCity_Walk_Start": "run_start",
	"Walk_Loop": "run", "MainCity_Walk_Loop": "run",
	"Walk_End": "stop", "MainCity_Walk_End_L": "stop", "MainCity_Walk_End_R": "stop_near",
	"MainCity_RunToWalk": "stop_near",
	"MainCity_TurnAround_L": "run_turnround_left", "MainCity_TurnAround_R": "run_turnround_right",
	"Attack_Normal_01": "attack1", "Attack_Normal_02": "attack2",
	"Attack_Normal_03": "attack3", "Attack_Normal_04": "attack4", "Attack_Normal_05": "attack2",
	"Attack_Normal_01_End": "stop", "Attack_Normal_02_End": "stop", "Attack_Normal_03_End": "stop",
	"Attack_Normal_04_End": "stop", "Attack_Normal_05_End": "stop",
	"Attack_Rush": "attack3", "Attack_Rush_End": "stop",
	"Attack_Special_01": "skill1", "Attack_Special_01_End": "stop",
	"Attack_ExSpecial_01": "skill2", "Attack_ExSpecial_01_End": "stop",
	"SwitchIn_Attack_Ex_Start": "skill_qte", "SwitchIn_Attack_Ex": "skill_qte_2", "SwitchIn_Attack_Ex_End": "stop",
	"Attack_Branch_01_Start": "stand_battle_re", "Attack_Branch_01_End": "attack2", "Attack_Branch_02": "skill3",
	"Attack_Counter_01": "skill4", "Attack_Counter_01_End": "stop",
	"ParryAid_Start": "stand_battle", "ParryAid_H": "attack1", "ParryAid_H_End": "stop",
	"Evade_Front": "avoid", "Evade_Front_01": "avoid1", "Evade_Back": "avoid1",
	"Hit_Shake": "hit", "Death": "dead",
}
# Ground speed each of her clips was authored for, and the paces she may play at.
const GAIT := {
	"Run_Start": [2.6, 1.2, 1.9], "MainCity_Run_Start": [2.6, 1.2, 1.9],
	"Run_Loop": [3.6, 0.9, 1.9], "MainCity_Run_Loop": [3.6, 0.9, 1.9], "MainCity_Sprint_Loop": [4.6, 0.9, 1.7],
	"Walk_Start": [1.1, 1.0, 2.0], "MainCity_Walk_Start": [1.1, 1.0, 2.0],
	"Walk_Loop": [1.1, 0.9, 2.0], "MainCity_Walk_Loop": [1.1, 0.9, 2.0],
	"MainCity_RunToWalk": [1.4, 1.0, 1.8],
}
# The textures her materials are painted with, by the name of the mesh part.
const SKIN := {
	"body": "body01.png", "face": "face01.png", "hair": "hair01.png",
	"eyes": "face01.png", "weapon": "weapon01_01.png",
}
# Parsed once for the whole session: her FBX is 45 MB and takes a moment. The
# geometry is generated from the parsed state whenever she is brought in.
static var _shared_state: FBXState
static var _shared_textures := {}

var _clips := {}
var _ready_clips := false


func setup(source: Skeleton3D, animator: AnimationPlayer) -> bool:
	_source = source
	var model := _open_model()
	if model == null:
		return false
	model.name = "LeviathanModel"
	add_child(model)
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty():
		push_error("Leviathan FBX must have one skeleton")
		return false
	skeleton = rigs[0] as Skeleton3D
	weapon = model.find_child("weapon01_01", true, false) as Node3D
	weapon02 = null
	_dress_parts(model)
	if weapon == null or skeleton.find_bone("Bip001 Prop1") < 0:
		push_error("Leviathan anchor or Prop1 bone is missing")
		return false
	var missing := PackedStringArray()
	for profile_bone in BONES:
		if skeleton.find_bone(BONES[profile_bone]) < 0:
			missing.append(BONES[profile_bone])
	if not missing.is_empty():
		push_error("Leviathan mapped bones missing: " + str(missing))
		return false
	# The animation player the FBX came with already targets this skeleton, so its
	# own clips are played through it, renamed to the names the game asks for.
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		push_error("Leviathan FBX has no animation player")
		return false
	native_animator = players[0] as AnimationPlayer
	native_animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	native_animator.animation_finished.connect(_on_original_finished)
	for library_name in native_animator.get_animation_library_list():
		var library := native_animator.get_animation_library(library_name)
		for clip_name in library.get_animation_list():
			_clips[str(clip_name)] = library.get_animation(clip_name)
	_native_library = native_animator.get_animation_library("")
	if _native_library == null:
		_native_library = AnimationLibrary.new()
		native_animator.add_animation_library("", _native_library)
	for game_clip in CLIPS:
		var source_clip: Animation = _clips.get(str(CLIPS[game_clip]), null)
		if source_clip == null:
			push_error("Leviathan clip missing: " + str(CLIPS[game_clip]))
			continue
		if not _native_library.has_animation(game_clip):
			_native_library.add_animation(game_clip, source_clip)
	# Calibrate the retargeting profile against her own rest pose, exactly as Zhao.
	animator.play("Idle_Loop")
	animator.seek(0.0, true)
	var names: Dictionary = SOURCE_MAP.QUATERNIUS.duplicate()
	names["Root"] = "root"
	for profile_bone in BONES:
		var source_index := source.find_bone(names[profile_bone])
		var target_index := skeleton.find_bone(BONES[profile_bone])
		if source_index < 0 or target_index < 0:
			continue
		_source_indices.append(source_index)
		_target_indices.append(target_index)
		_profile_bones.append(profile_bone)
		_baseline.append(source.get_bone_global_pose(source_index).basis.orthonormalized())
		_target_rest.append(skeleton.get_bone_global_rest(target_index).basis.orthonormalized())
	for foot_name in ["Bip001 L Foot", "Bip001 R Foot"]:
		var foot := skeleton.find_bone(foot_name)
		if foot < 0:
			push_error("Missing Leviathan foot: " + foot_name)
			return false
		_feet.append(foot)
	_rest_foot_y = minf(skeleton.get_bone_global_rest(_feet[0]).origin.y, skeleton.get_bone_global_rest(_feet[1]).origin.y)
	# Her hair, skirt and ears sway on their own dynamic bones.
	for i in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(i)
		if bone_name.begins_with("d_102701"):
			_secondary_indices.append(i)
	_cache_pose_bones()
	_locate_blade_tip()
	# Every clip she can use is already in memory: no files to stream in later.
	for clip in PRELOAD:
		_prepare(str(clip))
	_ready_clips = true
	set_process(false)
	play_original("Idle_Loop", false)
	set_sword_visible(true)
	return true


# The FBX is parsed once and kept; a fresh scene is generated for every switch.
func _open_model() -> Node3D:
	_load_textures()
	if _shared_state == null:
		if not FileAccess.file_exists(MODEL_PATH):
			push_error("Leviathan FBX is missing")
			return null
		var parser := FBXDocument.new()
		var state := FBXState.new()
		var error := parser.append_from_file(MODEL_PATH, state)
		if error != OK:
			push_error("Leviathan FBX import failed: %d" % error)
			return null
		_shared_state = state
	var document := FBXDocument.new()
	var scene := document.generate_scene(_shared_state) as Node3D
	if scene == null:
		push_error("Leviathan FBX scene is empty")
		return null
	# Her FBX is authored in centimetres; bring her to the height of the world.
	var box := AABB()
	var first := true
	for mesh_node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh == null or mesh_instance.name.to_lower().contains("weapon"):
			continue
		var mesh_box: AABB = mesh_instance.transform * mesh_instance.mesh.get_aabb()
		box = mesh_box if first else box.merge(mesh_box)
		first = false
	if not first and box.size.y > 0.001:
		var scale := HEIGHT / box.size.y
		scene.scale = Vector3.ONE * scale
		scene.position.y = -box.position.y * scale
	return scene


# Raw PNGs are packed, not imported, so the FBX's texture lookups are registered
# by hand: the loader then finds them by the same path the file names carry.
func _load_textures() -> void:
	var directory := DirAccess.open(TEXTURE_DIR)
	if directory == null:
		push_error("Leviathan texture directory is missing")
		return
	for file in directory.get_files():
		if not file.ends_with(".png"):
			continue
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(TEXTURE_DIR + file)) != OK:
			continue
		if image.get_width() > 1024 or image.get_height() > 1024:
			image.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
		image.generate_mipmaps()
		var texture := ImageTexture.create_from_image(image)
		texture.take_over_path(TEXTURE_DIR + file)
		_shared_textures[file] = texture


func _dress_parts(model: Node3D) -> void:
	for mesh_node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var part := String(mesh_instance.name).to_lower()
		var texture: Texture2D = null
		for key in SKIN:
			if part.contains(key):
				texture = _shared_textures.get(SKIN[key], null)
				break
		if texture == null:
			texture = _shared_textures.get("body01.png", null)
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for surface in mesh_instance.mesh.get_surface_count():
			var material := ShaderMaterial.new()
			material.shader = TOON
			material.set_shader_parameter("albedo_tint", Color(1, 1, 1))
			material.set_shader_parameter("rim_light", 0.24)
			material.set_shader_parameter("albedo_tex", texture)
			if part.contains("face"):
				material.set_shader_parameter("lit_edge", 0.10)
				material.set_shader_parameter("mid_edge", -0.35)
				material.set_shader_parameter("rim_gain", 0.0)
				material.set_shader_parameter("rim_light", 0.0)
			var line := ShaderMaterial.new()
			line.shader = OUTLINE
			material.next_pass = line
			mesh_instance.set_surface_override_material(surface, material)


# Her clips stay in memory: reading one is a lookup, never a disk load.
func _read(clip: String) -> Animation:
	return _clips.get(str(CLIPS.get(clip, "")), null)


func _prepare(clip: String) -> bool:
	if native_animator == null:
		return false
	if _native_library != null and _native_library.has_animation(clip):
		return true
	var animation := _read(clip)
	if animation == null:
		push_error("Missing Leviathan animation: " + clip)
		return false
	# The body is moved by the controller, so the authored root travel is removed
	# from the pose (kept aside for the strikes that lunge her forward).
	for track in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_POSITION_3D:
			continue
		var path := str(animation.track_get_path(track))
		if not path.ends_with("Bip001") or animation.track_get_key_count(track) == 0:
			continue
		var original := Animation.new()
		original.length = animation.length
		original.loop_mode = animation.loop_mode
		animation.copy_track(track, original)
		_original_root_tracks[clip] = {"animation": original, "track": 0}
		for key in animation.track_get_key_count(track):
			var point: Vector3 = animation.track_get_key_value(track, key)
			point.x = 0.0
			point.z = 0.0
			animation.track_set_key_value(track, key, point)
	if _native_library != null and not _native_library.has_animation(clip):
		_native_library.add_animation(clip, animation)
	return true


# Locomotion paces follow her own stride lengths.
func update_pose(speed: float, input_strength: float, delta := 1.0 / 60.0, turn := 0.0, explore := false) -> void:
	super.update_pose(speed, input_strength, delta, turn, explore)
	if native_animator == null or _native_action or pose_mode != "none":
		return
	var clip := playing_clip()
	if GAIT.has(clip):
		native_animator.speed_scale = clampf(speed / float(GAIT[clip][0]), GAIT[clip][1], GAIT[clip][2])


# Several of her clips are shorter than the moments the game skips to.
func skip_to(at: float) -> void:
	if native_animator == null:
		return
	native_animator.seek(clampf(at, 0.0, maxf(native_animator.current_animation_length - 0.02, 0.0)), false)
