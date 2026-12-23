extends Node3D
## Zhao is imported directly from the supplied FBX using Godot's ufbx module.
## The UAL skeleton remains an invisible animation driver; only the explicitly
## mapped humanoid joints are copied. Gameplay and projectile timing stay on Player.
const MODEL := "res://game/characters/zhao/Zhao.fbx"
const TEXTURES := "res://game/characters/zhao/Textures/"
const TARGET_MAP := preload("res://game/characters/ZhaoBoneMap.gd")
const SOURCE_MAP := preload("res://game/characters/BowBoneMap.gd")
const DIFFUSE := ["XiaoZhao_Body_Map1_D.png", "XiaoZhao_Body_Map2_D.png", "XiaoZhao_Face_D.png", "XiaoZhao_Weapon_D.png", "XiaoZhao_WeaponFX_A.png"]
const TOON := preload("res://game/characters/zhao_toon.gdshader")
const OUTLINE := preload("res://game/characters/zhao_outline.gdshader")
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
	"Attack_ExSpecial_01": "Attack_ExSpecial_01_End",
	"Attack_Rush": "Attack_Rush_End",
}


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

# The supplied vertex colours and alpha are Unity shader masks, not albedo or
# opacity, so only the diffuse map reaches the toon shader.
func _toon_material(original: BaseMaterial3D, outlined: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TOON
	material.set_shader_parameter("albedo_tint", original.albedo_color)
	var texture := original.albedo_texture
	if texture != null:
		material.set_shader_parameter("albedo_tex", texture)
		if "Face" in texture.resource_path:
			# Keep small facial features clean: fewer light steps across the cheeks.
			material.set_shader_parameter("lit_edge", 0.10)
			material.set_shader_parameter("mid_edge", -0.35)
			material.set_shader_parameter("rim_gain", 0.0)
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
	instance.mesh = rebuilt
	return rebuilt.get_surface_count() > 0

func play_original(clip: String, action: bool = true, blend_time: float = -1.0) -> float:
	if native_animator == null:
		return 0.0
	if not _native_library.has_animation(clip):
		var animation := load(NATIVE_CLIPS + clip + ".res") as Animation
		if animation == null:
			push_error("Missing Zhao animation: " + clip)
			return 0.0
		# Keep exported samples intact, but remove horizontal root displacement
		# at runtime: CharacterBody3D owns world movement and collision. Several
		# original evade clips otherwise pull the skin metres away from its body.
		var original := animation
		animation = animation.duplicate(true) as Animation
		for track in animation.get_track_count():
			if animation.track_get_type(track) != Animation.TYPE_POSITION_3D or str(animation.track_get_path(track)) != ".:Bip001" or animation.track_get_key_count(track) == 0:
				continue
			_original_root_tracks[clip] = {"animation": original, "track": track}
			for key in animation.track_get_key_count(track):
				var point: Vector3 = animation.track_get_key_value(track, key)
				point.x = 0.0
				point.z = 0.0
				animation.track_set_key_value(track, key, point)
		_native_library.add_animation(clip, animation)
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
	return _native_library.get_animation(clip).length

# Advance exactly once per physics tick; attack horizontal displacement comes
# from the unmodified source track, while the displayed root stays in-place.
func advance_original(delta: float, freeze: bool = false) -> Vector3:
	if native_animator == null or not native_animator.is_playing() or freeze:
		return Vector3.ZERO
	var clip := str(native_animator.current_animation)
	var root_delta := Vector3.ZERO
	if clip.begins_with("Attack_") and _original_root_tracks.has(clip):
		var source: Dictionary = _original_root_tracks[clip]
		var anim: Animation = source.animation
		var track: int = source.track
		var start := native_animator.current_animation_position
		var finish := minf(start + delta, anim.length)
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
	if ATTACK_ENDS.has(name):
		# The strike is over, so control returns at once. The authored recovery is
		# only decoration while standing still; any input replaces it.
		_locomotion_state = "attack_end"
		play_original(ATTACK_ENDS[name], false, 0.14)
	elif name == "Run_Start":
		_locomotion_state = "run"
		play_original("Run_Loop", false, 0.12)
	elif name.ends_with("_End"):
		_locomotion_state = "idle"
		play_original("Idle_Loop", false, 0.14)
	else:
		release_action()

## Hand the body back to locomotion; update_pose() picks the clip this same tick.
func release_action() -> void:
	_native_action = false
	_locomotion_state = "free"

func action_clip() -> String:
	return str(native_animator.current_animation) if native_animator != null and _native_action else ""

## Any authored clip on the body, including the recovery clips after an attack.
func playing_clip() -> String:
	return str(native_animator.current_animation) if native_animator != null else ""

func action_position() -> float:
	return native_animator.current_animation_position if native_animator != null and native_animator.is_playing() else 0.0

## Locomotion follows the stick (0..1) first, so a held stick can never leave the
## body gliding in idle. Speed only decides when a released run has stopped.
func update_pose(speed: float, input_strength: float) -> void:
	if native_animator == null or _native_action:
		return
	if input_strength > 0.1:
		var running := _locomotion_state in ["run", "run_start"]
		if input_strength >= (0.45 if running else 0.55):
			if not running:
				# Launch from a standstill, but resume at full stride after an action.
				var standing := _locomotion_state in ["idle", "run_end"] and speed < 2.0
				_locomotion_state = "run_start" if standing else "run"
				play_original("Run_Start" if standing else "Run_Loop", false)
		elif _locomotion_state != "walk":
			_locomotion_state = "walk"
			play_original("Walk_Loop", false)
	elif speed > 0.3 and _locomotion_state in ["run", "run_start", "walk"]:
		return
	elif _locomotion_state in ["run", "run_start"]:
		_locomotion_state = "run_end"
		play_original("Run_End", false)
	elif _locomotion_state not in ["idle", "run_end", "attack_end"]:
		_locomotion_state = "idle"
		play_original("Idle_Loop", false, 0.16)

func set_sword_visible(value: bool) -> void:
	if is_instance_valid(weapon):
		weapon.visible = value
	if is_instance_valid(weapon02):
		weapon02.visible = value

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
