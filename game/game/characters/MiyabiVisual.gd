extends "res://game/characters/GenericVisual.gd"
## Miyabi (miyabi-model-animasi.glb) playing her own 51 authored clips. The
## logical Zhao clip names Player asks for are mapped to her equivalents;
## skill beats ride on action_position, so the beat clips are time-scaled to
## Zhao's timeline (see _scaled_clips) while the rest play at authored speed.
## Her katana and scabbard stay rigged as authored and follow her animations.
## She keeps her natural GLB height.

const MODEL := "res://game/characters/miyabi/miyabi.glb"

const CLIP_MAP := {
	"Idle_Loop": "Idle",
	"MainCity_Idle_Loop": "MainCity_Stand_Idle",
	"MainCity_Stand_Idle01_Loop": "MainCity_Stand_Idle",
	"Walk_Loop": "Walk",
	"Walk_Start": "Walk_Start",
	"Walk_End": "Walk",
	"Run_Start": "Run_Start",
	"Run_Loop": "Run",
	"Run_End": "Run_End",
	"TurnBack": "TurnBack",
	"MainCity_Run_Start": "Run_Start",
	"MainCity_Run_Loop": "MainCity_Run_Loop",
	"MainCity_Sprint_Loop": "MainCity_Sprint",
	"MainCity_Run_End_L": "Run_End",
	"MainCity_Run_End_R": "Run_End",
	"MainCity_Run_TurnBack": "TurnBack",
	"MainCity_RunToWalk": "Walk",
	"MainCity_Walk_Start": "Walk_Start",
	"MainCity_Walk_Loop": "MainCity_Walk_Loop",
	"MainCity_Walk_End_L": "Walk",
	"MainCity_Walk_End_R": "Walk",
	"MainCity_TurnAround_L": "TurnBack",
	"MainCity_TurnAround_R": "TurnBack",
	"Attack_Normal_01": "Attack_01",
	"Attack_Normal_02": "Attack_02",
	"Attack_Normal_03": "Attack_03",
	"Attack_Normal_04": "Attack_04",
	"Attack_Normal_05": "Attack_05",
	"Attack_Normal_01_End": "Attack_01_End",
	"Attack_Normal_02_End": "Attack_02_End",
	"Attack_Normal_03_End": "Attack_03_End",
	"Attack_Normal_04_End": "Attack_04_End",
	"Attack_Normal_05_End": "Attack_05_End",
	"Attack_Rush": "Attack_Rush",
	"Attack_Rush_End": "Attack_06_End",
	"Attack_Special_01": "Attack_ChargeAttack_Attack01",
	"Attack_Special_01_End": "Attack_ChargeAttack_Attack03",
	"Attack_ExSpecial_01": "Attack_AssaultAid",
	"Attack_ExSpecial_01_End": "Attack_06_End",
	"Attack_Counter_01": "Attack_Counter",
	"Attack_Counter_01_End": "Attack_04_End",
	"Attack_Branch_01_Start": "Attack_Branch_01_Start",
	"Attack_Branch_01_End": "Attack_Branch_01_Attack_01",
	"Attack_Branch_02": "Attack_Branch_01_Attack_02",
	"ParryAid_Start": "Attack_ParryAid_Start",
	"ParryAid_H": "Attack_ParryAid_H",
	"ParryAid_H_End": "Attack_06_End",
	"SwitchIn_Attack_Ex_Start": "SwitchIn_Attack_Ex_Start",
	"SwitchIn_Attack_Ex": "SwitchIn_Attack_Ex",
	"SwitchIn_Attack_Ex_End": "Attack_05_End",
	"Evade_Front": "Evade_Front",
	"Evade_Front_01": "Evade_Front_Left",
	"Evade_Back": "Evade_Back",
	"Hit_Shake": "Hit_L_Front",
	"Death": "Die",
}

# Zhao clip lengths (seconds) for time-scaling and locomotion pacing.
const LOGICAL_LENGTHS := {
	"Idle_Loop": 3.15, "MainCity_Idle_Loop": 4.0167, "MainCity_Stand_Idle01_Loop": 6.5167,
	"Walk_Loop": 0.6167, "Walk_Start": 1.4833, "Walk_End": 3.3167,
	"Run_Start": 1.35, "Run_Loop": 0.3833, "Run_End": 3.75, "TurnBack": 1.6833,
	"MainCity_Walk_Loop": 1.15, "MainCity_Walk_Start": 2.7833, "MainCity_Walk_End_L": 3.35, "MainCity_Walk_End_R": 3.35,
	"MainCity_Run_Loop": 1.2833, "MainCity_Run_Start": 2.15, "MainCity_Run_End_L": 4.0167, "MainCity_Run_End_R": 4.0167,
	"MainCity_Run_TurnBack": 2.6833, "MainCity_RunToWalk": 2.9167, "MainCity_Sprint_Loop": 0.5833,
	"MainCity_TurnAround_L": 2.85, "MainCity_TurnAround_R": 2.85,
	"Attack_Special_01": 1.85, "SwitchIn_Attack_Ex_Start": 3.0167, "SwitchIn_Attack_Ex": 2.35,
	"ParryAid_Start": 0.7333, "Hit_Shake": 0.4333,
}

var _heat_mats: Array = [] # {mat, base}
var _worn_weapons: Array = [] # sheathed katana at her hip, always worn
var _drawn_weapons: Array = [] # blade in hand, only while attacking


func setup() -> bool:
	_bone_names = {
		"root": "Bip001 Pelvis", "hips": "Bip001 Pelvis", "spine": "Bip001 Spine",
		"spine1": "Bip001 Spine1", "spine2": "Bip001 Spine2",
		"neck": "Bip001 Neck", "head": "Bip001 Head",
		"l_uarm": "Bip001 L UpperArm", "r_uarm": "Bip001 R UpperArm",
		"l_farm": "Bip001 L Forearm", "r_farm": "Bip001 R Forearm",
		"l_hand": "Bip001 L Hand", "r_hand": "Bip001 R Hand",
		"l_thigh": "Bip001 L Thigh", "r_thigh": "Bip001 R Thigh",
		"l_calf": "Bip001 L Calf", "r_calf": "Bip001 R Calf",
		"l_foot": "Bip001 L Foot", "r_foot": "Bip001 R Foot",
		"l_toe": "Bip001 L Toe0", "r_toe": "Bip001 R Toe0",
	}
	_root_bone = "Bip001 Pelvis"
	_hand_bone = "Bip001 R Hand"
	_grip_bone = "Bn_katana_hilt"
	_clip_map = CLIP_MAP.duplicate()
	_logical_lengths = LOGICAL_LENGTHS.duplicate()
	_scaled_clips = ["Attack_Special_01", "SwitchIn_Attack_Ex_Start", "SwitchIn_Attack_Ex", "ParryAid_Start", "Hit_Shake"]
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(MODEL), "", state) != OK:
		push_error("Miyabi GLB load failed")
		return false
	var model := doc.generate_scene(state) as Node3D
	if model == null:
		push_error("Miyabi GLB scene is empty")
		return false
	model.name = "MiyabiModel"
	model.rotation.y = PI # Her bind faces -Z in world space; Zhao's rig faces +Z.
	add_child(model)
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if rigs.size() != 1 or players.is_empty():
		push_error("Miyabi skeleton or AnimationPlayer missing")
		return false
	skeleton = rigs[0] as Skeleton3D
	animator = players[0] as AnimationPlayer
	animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_tip_bone = skeleton.find_bone("Bn_katana_burst04")
	# Her loops must loop like Zhao's do.
	var lib := animator.get_animation_library("")
	if lib == null:
		push_error("Miyabi animation library missing")
		return false
	for actual in ["Idle", "MainCity_Stand_Idle", "Walk", "Run", "MainCity_Sprint"]:
		var anim := animator.get_animation(StringName(actual))
		if anim != null and anim.loop_mode != Animation.LOOP_LINEAR:
			var dup := anim.duplicate() as Animation
			dup.loop_mode = Animation.LOOP_LINEAR
			lib.remove_animation(StringName(actual))
			lib.add_animation(StringName(actual), dup)
	# Turn clips carry no "turn" meta in her GLB; give TurnBack a linear one.
	var turn_anim := animator.get_animation(StringName("TurnBack"))
	if turn_anim != null:
		var dup2 := turn_anim.duplicate() as Animation
		var samples := maxi(2, int(dup2.length * 60.0) + 1)
		var curve := PackedFloat32Array()
		curve.resize(samples)
		for i in samples:
			curve[i] = float(i) / float(samples - 1)
		dup2.set_meta("turn", curve)
		lib.remove_animation(StringName("TurnBack"))
		lib.add_animation(StringName("TurnBack"), dup2)
	for mi_v in model.find_children("*", "MeshInstance3D", true, false):
		var mi := mi_v as MeshInstance3D
		if not String(mi.name).begins_with("Unagi_Weapon"):
			continue
		_weapons.append(mi)
		# The GLB lost Unity's animator visibility toggles: Weapon02 is the
		# sheathed katana worn at her hip, Weapon01/04/05 are the drawn
		# blade set, and Weapon03 is a charge effect mesh. Show the sheath
		# always, the drawn set only while she fights, and never the effect.
		if String(mi.name) == "Unagi_Weapon02":
			_worn_weapons.append(mi)
		elif String(mi.name) == "Unagi_Weapon03":
			mi.visible = false
			continue
		else:
			_drawn_weapons.append(mi)
		for surface in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(surface) as StandardMaterial3D
			if base == null:
				continue
			var mat := base.duplicate() as StandardMaterial3D
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.36, 0.04)
			mat.emission_energy_multiplier = 0.0
			mi.set_surface_override_material(surface, mat)
			_heat_mats.append({"mat": mat, "base": base.albedo_color})
	_setup_rig_common()
	play_original("Idle_Loop", false)
	return true


func _load_clip(actual: String) -> Animation:
	var anim := animator.get_animation(StringName(actual)) if animator != null else null
	return anim.duplicate() as Animation if anim != null else null


func _register_clip(actual: String, anim: Animation) -> void:
	var lib := animator.get_animation_library("")
	if lib.has_animation(StringName(actual)):
		lib.remove_animation(StringName(actual))
	lib.add_animation(StringName(actual), anim)


func _pace_factor(clip: String) -> float:
	if not _logical_lengths.has(clip):
		return 1.0
	var logical_len := float(_logical_lengths[clip])
	if logical_len <= 0.0:
		return 1.0
	return clampf(_anim_len(_actual(clip)) / logical_len, 0.4, 2.5)


func set_sword_visible(_value: bool) -> void:
	# The sheath stays worn following her hip animations; the drawn blade
	# appears only for attacks. Bed/bench poses hide everything.
	var grown := pose_mode == "none"
	var drawn_on := grown and (_native_action or _locomotion_state in ["attack_end", "action"])
	for w in _worn_weapons:
		if is_instance_valid(w):
			(w as Node3D).visible = grown
	for w in _drawn_weapons:
		if is_instance_valid(w):
			(w as Node3D).visible = drawn_on


func heat_blade(amount: float) -> void:
	for entry in _heat_mats:
		var mat: StandardMaterial3D = entry.mat
		var base: Color = entry.base
		mat.albedo_color = base.lerp(Color(1.0, 0.45, 0.10), amount * 0.85)
		mat.emission_energy_multiplier = amount * 1.6
