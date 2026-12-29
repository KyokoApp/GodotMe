extends Node3D
## Shared character-visual engine for Maid and Miyabi: the same locomotion
## state machine, action/settle rules and pose handling as ZhaoVisual, but
## driven by each character's own skeleton, clips and weapon. Player.gd only
## ever talks to this API (plus ZhaoVisual's), so the three visuals are
## interchangeable at runtime.
##
## Subclasses set the configuration in setup(): skeleton, animator, bone
## names, clip map (logical Zhao name -> this character's clip), root bone
## for the displacement strip, weapon nodes and tip/grip bones.

const CITY := "MainCity_"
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
const NEXT := {"SwitchIn_Attack_Ex_Start": "SwitchIn_Attack_Ex"}
const LEAP_FROM := 1.4
const LEAP_SHARE := {"Attack_Counter_01": 0.16, "SwitchIn_Attack_Ex_Start": 0.42, "SwitchIn_Attack_Ex": 0.42}
const LEFT_FORWARD := {"Walk_Loop": 0.887, "Run_Loop": 0.898, "MainCity_Walk_Loop": 0.531, "MainCity_Run_Loop": 0.373, "MainCity_Sprint_Loop": 0.919}
const PACE := {
	"MainCity_Run_Start": [2.6, 1.2, 1.9], "MainCity_Run_Loop": [2.43, 0.9, 2.1], "MainCity_Sprint_Loop": [3.67, 0.9, 1.8],
	"MainCity_Walk_Start": [0.78, 1.0, 2.2], "MainCity_Walk_Loop": [0.78, 0.9, 2.4], "MainCity_RunToWalk": [0.95, 1.2, 2.0],
}
const FIXED_PACE := {"MainCity_Run_TurnBack": 1.7, "TurnBack": 1.25, "MainCity_TurnAround_L": 1.7, "MainCity_TurnAround_R": 1.7, "Walk_Start": 1.2, "SwitchIn_Attack_Ex_Start": 1.25}
const TURN_SIDE := {"MainCity_Run_TurnBack": -1.0, "TurnBack": -1.0, "MainCity_TurnAround_L": 1.0, "MainCity_TurnAround_R": 1.0}
const SPRINT_AFTER := 1.1

var skeleton: Skeleton3D
var animator: AnimationPlayer
var exploring := false
var pose_mode: String = "none"

var _native_action := false
var _locomotion_state := "idle"
var _original_root_tracks: Dictionary = {}
var _prepared: Dictionary = {}
var _current_logical := ""
var _state_time := 0.0
var _released := 0.0
var _turned := 1.0
var _feet: Array[int] = []
var _rest_foot_up := 0.0
var _tip_bone := -1
var _tip_offset := Vector3.ZERO
var _weapons: Array[Node3D] = []
var _bone_cache: Dictionary = {}
var _pose_time := 0.0
var _pose_blend := 0.0
var _pose_transitioning_out := false
var _saved_base_rots: Array[Quaternion] = []
var _saved_base_pos: PackedVector3Array = PackedVector3Array()
var _has_saved_rest := false
var _saved_rest_root_pos := Vector3.ZERO
var _sit_hip_height := 0.44
var _lie_back_y := 0.0
var _lie_head_f := 0.0

# Configuration set by subclasses.
var _root_bone := ""
var _hand_bone := ""
var _grip_bone := ""
var _bone_names: Dictionary = {}
var _clip_map: Dictionary = {}
var _scaled_clips: Array[String] = []
var _logical_lengths: Dictionary = {}
var _frame_side := Vector3.RIGHT
var _frame_up := Vector3.UP
var _frame_forward := Vector3(0, 0, 1)


func _actual(logical: String) -> String:
	return String(_clip_map.get(logical, logical))


func _anim_len(actual: String) -> float:
	if animator == null:
		return 0.0
	var anim := animator.get_animation(StringName(actual))
	return anim.length if anim != null else 0.0


func _ratio(logical: String) -> float:
	if not _scaled_clips.has(logical):
		return 1.0
	var logical_len := float(_logical_lengths.get(logical, 0.0))
	if logical_len <= 0.0:
		return 1.0
	return _anim_len(_actual(logical)) / logical_len


func _pace_factor(clip: String) -> float:
	return 1.0


func _prepare(logical: String) -> bool:
	var actual := _actual(logical)
	if _prepared.has(actual):
		return true
	var anim := _load_clip(actual)
	if anim == null:
		push_error("Missing character animation: " + actual + " (logical " + logical + ")")
		return false
	for track in anim.get_track_count():
		if anim.track_get_type(track) != Animation.TYPE_POSITION_3D:
			continue
		var path := anim.track_get_path(track)
		if path.get_subname_count() == 0 or String(path.get_subname(0)) != _root_bone:
			continue
		if anim.track_get_key_count(track) == 0:
			continue
		var original := Animation.new()
		original.length = anim.length
		original.loop_mode = anim.loop_mode
		anim.copy_track(track, original)
		_original_root_tracks[logical] = {"animation": original, "track": 0}
		for key in anim.track_get_key_count(track):
			var point: Vector3 = anim.track_get_key_value(track, key)
			point.x = 0.0
			point.z = 0.0
			if LEAP_SHARE.has(logical) and point.y > LEAP_FROM:
				point.y = LEAP_FROM + (point.y - LEAP_FROM) * float(LEAP_SHARE[logical])
			anim.track_set_key_value(track, key, point)
	_register_clip(actual, anim)
	_prepared[actual] = true
	return true


func _load_clip(actual: String) -> Animation:
	push_error("GenericVisual has no clip loader")
	return null


func _register_clip(actual: String, anim: Animation) -> void:
	push_error("GenericVisual has no clip registry")


func play_original(clip: String, action: bool = true, blend_time: float = -1.0) -> float:
	if animator == null or not _prepare(clip):
		return 0.0
	var actual := _actual(clip)
	_current_logical = clip
	_native_action = action
	if action:
		_locomotion_state = "action"
		if str(animator.current_animation) == actual:
			animator.seek(0.0, true)
	var blend := blend_time if blend_time >= 0.0 else 0.12
	animator.play(StringName(actual), blend)
	var ratio := _ratio(clip)
	animator.speed_scale = float(FIXED_PACE.get(clip, 1.0)) * ratio
	set_sword_visible(not clip.begins_with(CITY))
	var len_actual := _anim_len(actual)
	return len_actual / ratio if ratio != 1.0 else len_actual


func advance_original(delta: float, freeze: bool = false) -> Vector3:
	if pose_mode != "none" and not _pose_transitioning_out:
		_pose_time += delta
		_pose_blend = minf(1.0, _pose_blend + delta * 2.5)
		_apply_custom_pose()
		return Vector3.ZERO
	if animator == null or not animator.is_playing() or freeze:
		return Vector3.ZERO
	var clip := _current_logical
	var root_delta := Vector3.ZERO
	var coasts := clip.begins_with("MainCity_Run_End") or clip.begins_with("MainCity_Walk_End")
	if (coasts or clip.begins_with("Attack_") or clip.begins_with("SwitchIn_") or clip.begins_with("ParryAid")) and _original_root_tracks.has(clip):
		var source: Dictionary = _original_root_tracks[clip]
		var anim: Animation = source.animation
		var track: int = source.track
		var start := animator.current_animation_position
		var finish := minf(start + delta * animator.speed_scale, anim.length)
		var a := anim.position_track_interpolate(track, start)
		var b := anim.position_track_interpolate(track, finish)
		root_delta = b - a
		root_delta.y = 0.0
		root_delta = skeleton.global_basis * root_delta
		root_delta.y = 0.0
	animator.advance(delta)
	return root_delta


func _on_original_finished(_clip: StringName) -> void:
	var name := _current_logical
	if NEXT.has(name) and _native_action:
		play_original(NEXT[name], true, 0.04)
	elif ATTACK_ENDS.has(name):
		_locomotion_state = "attack_end"
		play_original(ATTACK_ENDS[name], false, 0.14)
	elif _native_action:
		release_action()
	elif _locomotion_state in ["run_start", "turn_back"]:
		_enter("run", _of_set("Run_Loop"), 0.12)
	elif _locomotion_state in ["walk_start", "run_to_walk"]:
		_enter("walk", _of_set("Walk_Loop"), 0.12, 0.5 if exploring else 0.0)
	else:
		_enter("idle", _of_set("Idle_Loop"), 0.16)


func release_action() -> void:
	_native_action = false
	_locomotion_state = "free"


func settle() -> void:
	_native_action = false
	_locomotion_state = "attack_end"


func heat_blade(amount: float) -> void:
	for blade in _weapons:
		var mesh_node := blade as MeshInstance3D
		if mesh_node == null:
			continue
		for surface in mesh_node.mesh.get_surface_count():
			var material := mesh_node.get_surface_override_material(surface) as ShaderMaterial
			if material == null:
				continue
			material.set_shader_parameter("glow", Vector3(1.0, 0.36, 0.04) * amount)


func action_clip() -> String:
	return _current_logical if animator != null and _native_action else ""


func playing_clip() -> String:
	return _current_logical if animator != null else ""


func action_position() -> float:
	if animator == null or not animator.is_playing():
		return 0.0
	var ratio := _ratio(_current_logical)
	return animator.current_animation_position / ratio if ratio != 1.0 else animator.current_animation_position


func skip_to(at: float) -> void:
	if animator == null:
		return
	var ratio := _ratio(_current_logical)
	animator.seek(at * ratio, false)


func _of_set(clip: String) -> String:
	return CITY + clip if exploring else clip


func _enter(state: String, clip: String, blend: float, phase := 0.0) -> void:
	_locomotion_state = state
	_state_time = 0.0
	play_original(clip, false, blend)
	if phase > 0.0:
		var len_actual := _anim_len(_actual(clip))
		if len_actual > 0.0:
			animator.seek(phase * len_actual, false)
	if TURN_SIDE.has(clip):
		_turned = 0.0


func _shift(state: String, clip: String, blend := 0.18) -> void:
	var old := _current_logical
	var phase := 0.0
	if LEFT_FORWARD.has(old) and LEFT_FORWARD.has(clip):
		var old_len := _anim_len(_actual(old))
		var new_len := _anim_len(_actual(clip))
		if old_len > 0.0 and new_len > 0.0:
			phase = fposmod(animator.current_animation_position / old_len - float(LEFT_FORWARD[old]) + float(LEFT_FORWARD[clip]), 1.0)
	_enter(state, clip, blend, phase)


func _left_leads() -> bool:
	if skeleton == null or _feet.size() < 2:
		return false
	var a := skeleton.get_bone_global_pose(_feet[0]).origin
	var b := skeleton.get_bone_global_pose(_feet[1]).origin
	return (a - b).dot(_frame_forward) > 0.0


func resting() -> bool:
	return not _native_action and _locomotion_state == "idle"


func sprinting() -> bool:
	return not _native_action and _locomotion_state == "sprint"


func turning() -> bool:
	return not _native_action and _turned < 0.999 and _locomotion_state in ["turn", "turn_back"]


func holds_feet() -> bool:
	return _locomotion_state == "turn" and turning()


func turn_toward(yaw: float, target: float) -> float:
	var clip := _current_logical
	if not TURN_SIDE.has(clip):
		return yaw
	var anim := animator.get_animation(StringName(_actual(clip))) if animator != null else null
	var curve: PackedFloat32Array = anim.get_meta("turn", PackedFloat32Array([0.0, 1.0])) if anim != null else PackedFloat32Array([0.0, 1.0])
	var at := clampf(action_position() * 60.0, 0.0, float(curve.size() - 1))
	var done := lerpf(curve[int(at)], curve[mini(int(at) + 1, curve.size() - 1)], fmod(at, 1.0))
	var part := clampf((done - _turned) / maxf(1.0 - _turned, 0.001), 0.0, 1.0)
	_turned = maxf(_turned, done)
	var rest := angle_difference(yaw, target)
	if rest * float(TURN_SIDE[clip]) < -0.9:
		rest += TAU * float(TURN_SIDE[clip])
	return yaw + rest * part


func update_pose(speed: float, input_strength: float, delta := 1.0 / 60.0, turn := 0.0, explore := false) -> void:
	if pose_mode != "none" or _pose_transitioning_out:
		exploring = explore
		return
	if animator == null or _native_action:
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
	var clip := _current_logical
	var base := 1.0
	if PACE.has(clip):
		var pace: Array = PACE[clip]
		base = clampf(speed / float(pace[0]), float(pace[1]), float(pace[2]))
	animator.speed_scale = base * (float(FIXED_PACE.get(clip, 1.0)) if FIXED_PACE.has(clip) else 1.0) * _ratio(clip) * _pace_factor(clip) if PACE.has(clip) or _pace_factor(clip) != 1.0 else animator.speed_scale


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
	var back := _of_set("Run_TurnBack") if exploring else "TurnBack"
	if run and speed > 2.0 and absf(turn) > deg_to_rad(125.0) and (running or _locomotion_state == "run_end") and _current_logical != back:
		_enter("turn_back", back, 0.10)
		return
	if run:
		if running:
			if exploring and _locomotion_state == "run" and stick >= 0.9 and _state_time > SPRINT_AFTER:
				_shift("sprint", "MainCity_Sprint_Loop")
			elif _locomotion_state == "sprint" and stick < 0.8:
				_shift("run", _of_set("Run_Loop"))
			return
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
			if exploring and _current_logical == "MainCity_Idle_Loop" and _state_time > 14.0:
				_enter("idle", "MainCity_Stand_Idle01_Loop", 0.5)
			elif _current_logical == "MainCity_Stand_Idle01_Loop" and _state_time > 6.4:
				_enter("idle", "MainCity_Idle_Loop", 0.5)
		"run_end", "walk_end", "attack_end", "turn":
			pass
		_:
			_enter("idle", _of_set("Idle_Loop"), 0.16)


func set_sword_visible(value: bool) -> void:
	var effective := _sword_effective(value)
	for w in _weapons:
		if is_instance_valid(w):
			w.visible = effective


func _sword_effective(value: bool) -> bool:
	var clip := _current_logical
	var city_clip: bool = clip.is_empty() or clip.begins_with(CITY)
	var armed: bool = _native_action or _locomotion_state in ["attack_end", "action"] or not city_clip
	return value and pose_mode == "none" and (not exploring or armed)


func sword_tip_position() -> Vector3:
	if skeleton == null:
		return global_position
	if _tip_bone < 0:
		return hand_position()
	return skeleton.global_transform * (skeleton.get_bone_global_pose(_tip_bone) * _tip_offset)


func sword_grip_position() -> Vector3:
	if skeleton == null:
		return hand_position()
	var grip := skeleton.find_bone(_grip_bone) if not _grip_bone.is_empty() else -1
	if grip < 0:
		return hand_position()
	return skeleton.global_transform * skeleton.get_bone_global_pose(grip).origin


func hand_position() -> Vector3:
	if skeleton == null:
		return global_position + Vector3.UP * 0.6
	var hand := skeleton.find_bone(_hand_bone)
	if hand < 0:
		return global_position + Vector3.UP * 0.6
	return skeleton.global_transform * (skeleton.get_bone_global_pose(hand) * Vector3(0.05, 0.0, 0.0))


func _setup_rig_common() -> void:
	_cache_pose_bones()
	_feet.clear()
	for key in ["l_foot", "r_foot"]:
		if _bone_cache.has(key):
			_feet.append(int(_bone_cache[key]))
	if _feet.size() == 2:
		var fa := skeleton.get_bone_global_rest(_feet[0]).origin
		var fb := skeleton.get_bone_global_rest(_feet[1]).origin
		_rest_foot_up = minf(fa.dot(_frame_up), fb.dot(_frame_up))
	_compute_frame()
	animator.animation_finished.connect(_on_original_finished)


func _compute_frame() -> void:
	var hips_i := int(_bone_cache.get("hips", -1))
	var head_i := int(_bone_cache.get("head", -1))
	var lthigh_i := int(_bone_cache.get("l_thigh", -1))
	var rthigh_i := int(_bone_cache.get("r_thigh", -1))
	var lfoot_i := int(_bone_cache.get("l_foot", -1))
	var ltoe_i := int(_bone_cache.get("l_toe", -1))
	if hips_i >= 0 and head_i >= 0:
		var up := skeleton.get_bone_global_rest(head_i).origin - skeleton.get_bone_global_rest(hips_i).origin
		if up.length_squared() > 0.000001:
			_frame_up = up.normalized()
	if lfoot_i >= 0 and ltoe_i >= 0:
		var fwd := skeleton.get_bone_global_rest(ltoe_i).origin - skeleton.get_bone_global_rest(lfoot_i).origin
		fwd -= _frame_up * fwd.dot(_frame_up)
		if fwd.length_squared() > 0.000001:
			_frame_forward = fwd.normalized()
	if lthigh_i >= 0 and rthigh_i >= 0:
		var side := skeleton.get_bone_global_rest(lthigh_i).origin - skeleton.get_bone_global_rest(rthigh_i).origin
		side -= _frame_up * side.dot(_frame_up)
		side -= _frame_forward * side.dot(_frame_forward)
		if side.length_squared() > 0.000001:
			_frame_side = side.normalized()
	# Recompute foot rest height along up now that the frame is known.
	if _feet.size() == 2:
		var fa := skeleton.get_bone_global_rest(_feet[0]).origin
		var fb := skeleton.get_bone_global_rest(_feet[1]).origin
		_rest_foot_up = minf(fa.dot(_frame_up), fb.dot(_frame_up))


func _cache_pose_bones() -> void:
	_bone_cache.clear()
	for key in _bone_names.keys():
		var idx := skeleton.find_bone(String(_bone_names[key]))
		if idx >= 0:
			_bone_cache[key] = idx


func _model_dir(d: Vector3) -> Vector3:
	return (_frame_side * d.x + _frame_up * d.y + _frame_forward * d.z).normalized()


func standing_hip_above_origin() -> float:
	if skeleton == null or not _bone_cache.has("hips"):
		return 0.82
	var hip := skeleton.get_bone_global_pose(int(_bone_cache["hips"])).origin
	return maxf(0.55, hip.dot(_frame_up) - _rest_foot_up)


func sitting_hip_above_origin() -> float:
	return _sit_hip_height


func lie_back_offset() -> float:
	return _lie_back_y


func lie_head_z_offset() -> float:
	return _lie_head_f


func set_pose_mode(mode: String) -> void:
	if mode == pose_mode and not _pose_transitioning_out:
		return
	if skeleton == null or animator == null:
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
		_native_action = false
		play_original("MainCity_Idle_Loop" if exploring else "Idle_Loop", false, 0.0)
		animator.seek(0.0, true)
		_save_rest_root()
	pose_mode = mode
	_pose_transitioning_out = false
	_pose_time = 0.0
	_pose_blend = 0.35
	set_sword_visible(false)
	_apply_custom_pose()
	_measure_active_pose_metrics()


func _apply_custom_pose() -> void:
	if skeleton == null or not _bone_cache.has("root") or not _bone_cache.has("hips"):
		return
	var root_idx: int = int(_bone_cache["root"])
	if _has_saved_rest:
		skeleton.set_bone_pose_position(root_idx, _saved_rest_root_pos)
	var breath := sin(_pose_time * (1.5 if pose_mode == "lie" else 1.85))
	var w := smoothstep(0.0, 1.0, _pose_blend)
	_restore_rest_root()
	if pose_mode == "sit":
		_apply_sit_pose(breath, w)
	elif pose_mode == "lie":
		_apply_lie_pose(breath, w)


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
		_saved_rest_root_pos = skeleton.get_bone_pose_position(int(_bone_cache["root"]))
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
	var local_q := skeleton.get_bone_pose_rotation(bone_idx)
	var new_local := (gp.inverse() * rot_basis * gp * Basis(local_q)).orthonormalized()
	skeleton.set_bone_pose_rotation(bone_idx, new_local.get_rotation_quaternion())


func _aim_bone_child(bone_idx: int, child_idx: int, target_dir: Vector3) -> void:
	var from_v := skeleton.get_bone_global_pose(child_idx).origin - skeleton.get_bone_global_pose(bone_idx).origin
	if from_v.length_squared() < 0.00001:
		return
	var q := Quaternion(from_v.normalized(), target_dir.normalized())
	_rotate_bone_global(bone_idx, Basis(q))


func _aim(key_a: String, key_b: String, target: Vector3) -> void:
	if _bone_cache.has(key_a) and _bone_cache.has(key_b):
		_aim_bone_child(int(_bone_cache[key_a]), int(_bone_cache[key_b]), _model_dir(target))


func _spin(key: String, degrees: float) -> void:
	if _bone_cache.has(key):
		_rotate_bone_global(int(_bone_cache[key]), Basis(_frame_side, deg_to_rad(degrees)))


func _apply_sit_pose(breath: float, w: float) -> void:
	var root_idx: int = int(_bone_cache["root"])
	var hips_idx: int = int(_bone_cache["hips"])
	var hip_up := skeleton.get_bone_global_pose(hips_idx).origin.dot(_frame_up)
	var foot_up := _rest_foot_up
	if _feet.size() == 2:
		foot_up = minf(skeleton.get_bone_global_pose(_feet[0]).origin.dot(_frame_up), skeleton.get_bone_global_pose(_feet[1]).origin.dot(_frame_up))
	var thigh_len := 0.36
	if _bone_cache.has("l_thigh") and _bone_cache.has("l_calf"):
		thigh_len = skeleton.get_bone_global_pose(int(_bone_cache["l_thigh"])).origin.distance_to(skeleton.get_bone_global_pose(int(_bone_cache["l_calf"])).origin)
	var desired_sit_hip := clampf(thigh_len + 0.08, 0.40, 0.50)
	var drop := clampf((hip_up - foot_up) - desired_sit_hip, 0.24, 0.46) * w
	if _has_saved_rest:
		var lowered := _saved_rest_root_pos - _root_local_dir(_frame_up) * drop - _root_local_dir(_frame_forward) * (0.06 * w)
		skeleton.set_bone_pose_position(root_idx, lowered)
	_spin("spine", 5.0 * w)
	_spin("spine1", (3.0 + breath * 0.9) * w)
	_spin("spine2", (1.5 + breath * 0.6) * w)
	_spin("head", -4.0 * w)
	_aim("l_thigh", "l_calf", Vector3(0.10, -0.05, 0.99))
	_aim("r_thigh", "r_calf", Vector3(-0.10, -0.05, 0.99))
	_aim("l_calf", "l_foot", Vector3(0.02, -1.0, 0.06))
	_aim("r_calf", "r_foot", Vector3(-0.02, -1.0, 0.06))
	_aim("l_foot", "l_toe", Vector3(0.0, -0.06, 1.0))
	_aim("r_foot", "r_toe", Vector3(0.0, -0.06, 1.0))
	_aim("l_uarm", "l_farm", Vector3(0.12, -0.82, 0.56))
	_aim("l_farm", "l_hand", Vector3(-0.20, -0.26, 0.94))
	_aim("r_uarm", "r_farm", Vector3(-0.12, -0.82, 0.56))
	_aim("r_farm", "r_hand", Vector3(0.20, -0.26, 0.94))
	_measure_active_pose_metrics()


func _root_local_dir(dir_skel: Vector3) -> Vector3:
	# Bone pose position lives in the root bone's parent space; express a
	# skeleton-space direction in that space.
	var root_idx: int = int(_bone_cache["root"])
	var parent := skeleton.get_bone_parent(root_idx)
	var basis := skeleton.get_bone_global_rest(parent).basis if parent >= 0 else Basis.IDENTITY
	return basis.inverse() * dir_skel


func _apply_lie_pose(breath: float, w: float) -> void:
	var root_idx: int = int(_bone_cache["root"])
	var hips_idx: int = int(_bone_cache["hips"])
	if _has_saved_rest:
		skeleton.set_bone_pose_position(root_idx, _saved_rest_root_pos)
	_rotate_bone_global(hips_idx, Basis(_frame_side, deg_to_rad(-90.0) * w))
	var cur_hip := skeleton.get_bone_global_pose(hips_idx).origin
	var target_up := _rest_foot_up + 0.15
	var shift_up := (target_up - cur_hip.dot(_frame_up)) * w
	var shift_fwd := (0.0 - cur_hip.dot(_frame_forward)) * w
	var gp_root := skeleton.get_bone_global_pose(root_idx).basis
	var delta_local := gp_root.inverse() * (_frame_up * shift_up + _frame_forward * shift_fwd)
	skeleton.set_bone_pose_position(root_idx, skeleton.get_bone_pose_position(root_idx) + delta_local)
	_spin("spine", breath * 0.45)
	_spin("spine1", breath * 0.55)
	_spin("spine2", breath * 0.45)
	_spin("neck", -2.5 * w)
	_spin("head", -3.0 * w)
	_aim("l_thigh", "l_calf", Vector3(0.09, -0.04, 0.995))
	_aim("r_thigh", "r_calf", Vector3(-0.09, -0.04, 0.995))
	_aim("l_calf", "l_foot", Vector3(0.04, -0.02, 0.998))
	_aim("r_calf", "r_foot", Vector3(-0.04, -0.02, 0.998))
	_aim("l_foot", "l_toe", Vector3(0.04, 0.45, 0.89))
	_aim("r_foot", "r_toe", Vector3(-0.04, 0.45, 0.89))
	_aim("l_uarm", "l_farm", Vector3(0.22, -0.12, 0.97))
	_aim("l_farm", "l_hand", Vector3(-0.34, -0.14, 0.93))
	_aim("r_uarm", "r_farm", Vector3(-0.22, -0.12, 0.97))
	_aim("r_farm", "r_hand", Vector3(0.34, -0.14, 0.93))
	_measure_active_pose_metrics()


func _measure_active_pose_metrics() -> void:
	if skeleton == null or not _bone_cache.has("hips"):
		return
	var visual_origin := global_position
	if get_parent() != null:
		visual_origin = (get_parent() as Node3D).global_position
	if pose_mode == "sit":
		var hip_world: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(int(_bone_cache["hips"])).origin
		_sit_hip_height = maxf(0.2, hip_world.y - visual_origin.y)
	elif pose_mode == "lie":
		var low := 999.0
		for key in ["hips", "spine", "spine1", "spine2", "head"]:
			if _bone_cache.has(key):
				var wp: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(int(_bone_cache[key])).origin
				low = minf(low, wp.y - visual_origin.y)
		_lie_back_y = low - 0.08
		if _bone_cache.has("head"):
			var hp: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(int(_bone_cache["head"])).origin
			var fwd := Vector3(0, 0, 1)
			if get_parent() != null:
				fwd = (get_parent() as Node3D).global_basis.z
			_lie_head_f = (hp - visual_origin).dot(fwd)
