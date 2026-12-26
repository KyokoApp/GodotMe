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
	"Hit_Shake": "hit1", "Death": "dead",
}
# The ground speed each of her own clips carries, measured from the clip itself
# when she is set up (see _measure_gait), and the paces she may be played at.
# A clip that has not been measured keeps the pose rate the game gave it.
var _gait := {} # Game clip -> [metres per second at pace 1, slowest pace, fastest pace]
var _run_stride := 0.0 # What her own running cycle really covers in a second.
# The textures her materials are painted with, by the name of the mesh part.
const SKIN := {
	"body": "body01.png", "face": "face01.png", "hair": "hair01.png",
	"eyes": "face01.png", "weapon": "weapon01_01.png",
}
# Parsed once for the whole session: her FBX is 45 MB and takes a moment. The
# geometry is generated from the parsed state whenever she is brought in.
static var _shared_model: Node3D
static var _shared_textures := {}

var _clips := {}
var _trimmed := {} # Source clip name -> already cut to its motion.
var _root_travel := {} # Source clip name -> the authored root track, kept aside.
var anchor_mesh: MeshInstance3D
var _anchor_tip_local := Vector3.ZERO
var _anchor_grip_local := Vector3.ZERO
var _model: Node3D # The FBX instance; her clips carry authored node travel that she must not keep.
var _model_home := Vector3.ZERO
var _skeleton_home := Vector3.ZERO
var _self_home := Vector3.ZERO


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
	if weapon == null:
		push_error("Leviathan anchor mesh is missing")
		return false
	_hold_anchor()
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
		if not _shape(str(game_clip)):
			push_error("Leviathan clip missing: " + str(CLIPS[game_clip]))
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
	set_process(false)
	_measure_gait()
	play_original("Idle_Loop", false)
	_plant_feet()
	set_sword_visible(true)
	if _model != null:
		_model_home = _model.position
	if skeleton != null:
		_skeleton_home = skeleton.position
	_self_home = position
	_carry_anchor()
	return true


# The FBX is parsed and generated once; every switch takes a copy of that scene so
# the second body has all the meshes the first one had.
func _open_model() -> Node3D:
	_load_textures()
	if _shared_model == null:
		if not FileAccess.file_exists(MODEL_PATH):
			push_error("Leviathan FBX is missing")
			return null
		var parser := FBXDocument.new()
		var state := FBXState.new()
		var error := parser.append_from_file(MODEL_PATH, state)
		if error != OK:
			push_error("Leviathan FBX import failed: %d" % error)
			return null
		var document := FBXDocument.new()
		var generated := document.generate_scene(state) as Node3D
		if generated == null:
			push_error("Leviathan FBX scene is empty")
			return null
		_realise(generated)
		_shared_model = generated
	var scene := _shared_model.duplicate(true) as Node3D
	if scene == null:
		push_error("Leviathan FBX scene could not be copied")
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


# This loader hands back ImporterMeshInstance3D scaffolding, which is not a
# MeshInstance3D: no materials, no shadows, and its mesh is only reachable
# through the importer. Each one is swapped for a real MeshInstance3D, so her
# body, face, hair and anchor are ordinary scene meshes like everyone else's.
func _realise(scene: Node3D) -> void:
	for node in scene.find_children("*", "ImporterMeshInstance3D", true, false):
		var source := node as ImporterMeshInstance3D
		if source == null or source.get_parent() == null:
			continue
		var imported := source.mesh
		if imported == null:
			continue
		var real := MeshInstance3D.new()
		real.name = source.name
		real.mesh = imported.get_mesh()
		if real.mesh == null:
			continue
		real.skin = source.skin
		if not source.skeleton_path.is_empty():
			real.skeleton = source.skeleton_path
		real.transform = source.transform
		real.visible = source.visible
		real.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var parent := source.get_parent()
		var at := source.get_index()
		parent.remove_child(source)
		parent.add_child(real)
		parent.move_child(real, at)
		source.free()


# Her clips stay in memory: reading one is a lookup, never a disk load.
func _read(clip: String) -> Animation:
	return _clips.get(str(CLIPS.get(clip, "")), null)


func _prepare(clip: String) -> bool:
	if native_animator == null:
		return false
	if _native_library != null and _native_library.has_animation(clip):
		return true
	return _shape(clip)


# Files one of her authored takes under the name the game asks for: cut to the
# motion it holds, and freed of the root travel it was baked with, because the
# controller moves her body.
func _shape(clip: String) -> bool:
	if _native_library == null:
		return false
	var source_name := str(CLIPS.get(clip, ""))
	var animation: Animation = _clips.get(source_name, null)
	if animation == null:
		push_error("Missing Leviathan animation: " + clip)
		return false
	if not _trimmed.has(source_name):
		_trimmed[source_name] = true
		_trim_to_motion(animation)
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
			_root_travel[source_name] = original
			for key in animation.track_get_key_count(track):
				var point: Vector3 = animation.track_get_key_value(track, key)
				point.x = 0.0
				point.z = 0.0
				animation.track_set_key_value(track, key, point)
			break
	if not _native_library.has_animation(clip):
		_native_library.add_animation(clip, animation)
	if _root_travel.has(source_name):
		_original_root_tracks[clip] = {"animation": _root_travel[source_name], "track": 0}
	return true


# Her feet, not a guessed table, decide how fast she runs. The planted foot
# travels backwards through her own clip at exactly the speed the ground has to
# pass under her, so the body moves at the speed her legs actually stride - and
# the clip is played at pace 1 for it. Nothing slides and nothing lags behind.
func _measure_gait() -> void:
	if native_animator == null or _feet.size() < 2:
		return
	for clip in ["Run_Loop", "MainCity_Run_Loop", "MainCity_Sprint_Loop", "Walk_Loop", "MainCity_Walk_Loop", "Run_Start", "MainCity_Run_Start", "Walk_Start", "MainCity_Walk_Start", "MainCity_RunToWalk"]:
		if _native_library == null or not _native_library.has_animation(clip):
			continue
		var stride := _stride_speed(clip)
		if stride < 0.2:
			continue
		# A stride is played between just under and a little over its own pace,
		# so a half stick walks and a full stick runs, both without slipping.
		_gait[clip] = [stride, 0.55, 1.35]
		if clip in ["Run_Loop", "MainCity_Run_Loop"] and _run_stride < stride:
			_run_stride = stride


# The planted foot's own speed through the clip, in metres per second.
func _stride_speed(clip: String) -> float:
	var animation: Animation = _native_library.get_animation(clip)
	if animation == null or animation.length <= 0.08:
		return 0.0
	var steps := 24
	var dt: float = animation.length / float(steps)
	native_animator.play(clip, 0.0)
	native_animator.speed_scale = 1.0
	native_animator.seek(0.0, true)
	var travelled := 0.0
	var planted := 0.0
	var previous := Vector3.ZERO
	var previous_side := -1
	for i in steps + 1:
		if i > 0:
			native_animator.advance(dt)
		var left := _foot_point(_feet[0])
		var right := _foot_point(_feet[1])
		var side := 0 if left.y <= right.y else 1
		var here := left if side == 0 else right
		if i > 0 and side == previous_side:
			travelled += Vector2(here.x - previous.x, here.z - previous.z).length()
			planted += dt
		previous = here
		previous_side = side
	return travelled / planted if planted > 0.08 else 0.0


func _foot_point(bone: int) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin


# The fastest she may be moved while her legs still keep up with the ground: a
# little over her own stride, so the run reads as a run and not as a slip.
func move_speed_cap() -> float:
	if _run_stride > 0.2:
		return clampf(_run_stride * 1.25, 2.2, 5.2)
	return 0.0


# The anchor is carried, never dragged: every frame its grip is put back in her
# palm and its shaft is stood up over her shoulder. A two metre prop held in one
# hand would otherwise stand in the ground whenever the hand turns.
func _carry_anchor() -> void:
	if anchor_mesh == null or skeleton == null or pose_mode != "none":
		return
	var hand := skeleton.find_bone("Bip001 R Hand")
	if hand < 0:
		return
	var palm: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(hand).origin
	var along: Vector3 = (_anchor_tip_local - _anchor_grip_local).normalized()
	if along == Vector3.ZERO:
		return
	var carry: Vector3 = (global_basis * Vector3(0.7, 1.0, -0.4)).normalized()
	# Her FBX is authored tiny; the model carries the scale, so it is restated
	# here or the anchor would be carried at the size of a toy.
	var unit: float = skeleton.global_transform.basis.get_scale().x
	var basis := Basis(Quaternion(along, carry)).scaled(Vector3.ONE * unit)
	anchor_mesh.global_transform = Transform3D(basis, palm - basis * _anchor_grip_local)


# Her anchor is carried, never stowed: it stays in her hand while she stands,
# walks, runs, dashes, strikes, casts and ults. Only lying in a bed puts it away.
func set_sword_visible(value: bool) -> void:
	var carried: bool = pose_mode == "none"
	if is_instance_valid(anchor_mesh):
		anchor_mesh.visible = carried
	if is_instance_valid(weapon) and weapon != anchor_mesh:
		weapon.visible = carried


# Her takes were baked for the original rig, and its idle sits lower than the
# rest pose, which would leave her shins under the ground. Once the idle is
# playing, her feet are measured in world space and the body is lifted so they
# stand where the rest pose had them.
func _plant_feet() -> void:
	if skeleton == null or native_animator == null or _feet.size() < 2:
		return
	var model := get_node_or_null("LeviathanModel") as Node3D
	if model == null:
		return
	_model = model
	native_animator.advance(0.016)
	var posed := INF
	var rest := -INF
	for foot in _feet:
		posed = minf(posed, (skeleton.global_transform * skeleton.get_bone_global_pose(foot).origin).y)
		rest = maxf(rest, (skeleton.global_transform * skeleton.get_bone_global_rest(foot).origin).y)
	if not is_finite(posed) or not is_finite(rest):
		return
	var drop := posed - rest
	if absf(drop) < 0.02:
		return
	model.position.y -= drop


# The anchor comes in parented to the FBX's Prop1 helper, and this importer hangs
# that helper off the root bone, so the anchor would never follow her hand. It is
# handed to her right hand instead: the grip in her palm, the blade hanging down
# and a little forward, like the model sheet.
func _hold_anchor() -> void:
	anchor_mesh = weapon as MeshInstance3D
	if anchor_mesh == null or anchor_mesh.mesh == null:
		return
	var hand := skeleton.find_bone("Bip001 R Hand")
	if hand < 0:
		hand = skeleton.find_bone("Bip001 L Hand")
	if hand < 0:
		push_error("Leviathan has no hand bone for the anchor")
		return
	# Her anchor is a rigid mesh and its vertices, not its bounding box, say
	# where the handle is: the vertex nearest her origin is the grip, the one
	# farthest from it is the crown.
	_anchor_grip_local = Vector3.ZERO
	_anchor_tip_local = Vector3.UP
	var nearest := INF
	var farthest := 0.0
	for surface in anchor_mesh.mesh.get_surface_count():
		var arrays := anchor_mesh.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for point in points:
			var reach := point.length_squared()
			if reach < nearest:
				nearest = reach
				_anchor_grip_local = point
			if reach > farthest:
				farthest = reach
				_anchor_tip_local = point
	var along: Vector3 = (_anchor_tip_local - _anchor_grip_local).normalized()
	if along == Vector3.ZERO:
		along = Vector3.UP
	_anchor_tip_local = _anchor_grip_local + along * sqrt(farthest)
	var parent := anchor_mesh.get_parent()
	if parent != null:
		parent.remove_child(anchor_mesh)
	add_child(anchor_mesh)
	_carry_anchor()


# The anchor is a rigid prop in her hand, so its own ends say where the blade and
# the grip are - no skinned prop bone needed.
func sword_tip_position() -> Vector3:
	if anchor_mesh != null and anchor_mesh.mesh != null:
		return anchor_mesh.global_transform * _anchor_tip_local
	if skeleton == null:
		return global_position
	return super.sword_tip_position()


func sword_grip_position() -> Vector3:
	if anchor_mesh != null and anchor_mesh.mesh != null:
		return anchor_mesh.global_transform * _anchor_grip_local
	return super.sword_grip_position()


# Cuts a baked take down to the stretch of it where something actually moves.
func _trim_to_motion(animation: Animation) -> void:
	if animation == null:
		return
	var start := INF
	var finish := 0.0
	for track in animation.get_track_count():
		var count := animation.track_get_key_count(track)
		if count < 2:
			continue
		var head: Variant = animation.track_get_key_value(track, 0)
		for key in range(1, count):
			if not _same_key(head, animation.track_get_key_value(track, key)):
				start = minf(start, animation.track_get_key_time(track, 0))
				break
		if not is_finite(start):
			continue
		var tail: Variant = animation.track_get_key_value(track, count - 1)
		for key in range(count - 2, -1, -1):
			if not _same_key(tail, animation.track_get_key_value(track, key)):
				finish = maxf(finish, animation.track_get_key_time(track, key + 1))
				break
	if not is_finite(start) or finish - start < 0.08:
		return
	if start > 0.004:
		for track in animation.get_track_count():
			for key in animation.track_get_key_count(track):
				animation.track_set_key_time(track, key, maxf(animation.track_get_key_time(track, key) - start, 0.0))
	animation.length = clampf(finish - start + 0.04, 0.1, animation.length)


func _same_key(a: Variant, b: Variant) -> bool:
	if a is Quaternion and b is Quaternion:
		return (a as Quaternion).angle_to(b as Quaternion) < 0.001
	if a is Vector3 and b is Vector3:
		return (a - b).length() < 0.00004
	if a is float and b is float:
		return absf(a - b) < 0.00004
	if a is Transform3D and b is Transform3D:
		return (a as Transform3D).is_equal_approx(b as Transform3D)
	return a == b


# Locomotion paces follow her own stride lengths.
func update_pose(speed: float, input_strength: float, delta := 1.0 / 60.0, turn := 0.0, explore := false) -> void:
	super.update_pose(speed, input_strength, delta, turn, explore)
	if native_animator == null or _native_action or pose_mode != "none":
		return
	var clip := playing_clip()
	if _gait.has(clip):
		native_animator.speed_scale = clampf(speed / float(_gait[clip][0]), float(_gait[clip][1]), float(_gait[clip][2]))


# Her clips carry authored node travel from the Unity rig. The game moves her by
# her own measured stride instead, so that travel is cancelled here or the body
# would walk twice as far as her collision and slide out from under the camera.
func advance_original(delta: float, freeze: bool = false) -> Vector3:
	var moved := super.advance_original(delta, freeze)
	if _model != null:
		_model.position = _model_home
	if skeleton != null:
		skeleton.position = _skeleton_home
	if pose_mode == "none":
		position = _self_home
	_carry_anchor()
	return moved


# Several of her clips are shorter than the moments the game skips to.
func skip_to(at: float) -> void:
	if native_animator == null:
		return
	native_animator.seek(clampf(at, 0.0, maxf(native_animator.current_animation_length - 0.02, 0.0)), false)
