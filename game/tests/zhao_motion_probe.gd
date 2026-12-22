extends SceneTree

const ZHAO_VISUAL = preload("res://game/characters/ZhaoVisual.gd")
const CLIPS := ["Idle_Loop", "Walk_Loop", "Run_Start", "Run_Loop", "Run_End", "Attack_Normal_01", "Attack_Normal_01_End", "Attack_Normal_02", "Attack_Normal_02_End", "Attack_Normal_03", "Attack_Normal_03_End", "Attack_Normal_04", "Attack_Normal_04_End", "Attack_Normal_05", "Attack_Normal_05_End", "Attack_Special_01", "Attack_Special_01_End", "Attack_ExSpecial_01", "Attack_ExSpecial_01_End", "Attack_Rush", "Attack_Rush_End", "Evade_Front", "Evade_Back", "Hit_Shake", "Death"]

func _initialize() -> void:
	call_deferred("_probe")

func _probe() -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_buffer(FileAccess.get_file_as_bytes("res://game/characters/traveller.glb"), "", state) != OK:
		printerr("SOURCE_GLTF_ERROR")
		quit(1)
		return
	var source := document.generate_scene(state)
	root.add_child(source)
	var source_rig := source.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var animator := source.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var zhao := ZHAO_VISUAL.new()
	root.add_child(zhao)
	if not zhao.setup(source_rig, animator):
		printerr("ZHAO_SETUP_ERROR")
		quit(1)
		return
	for clip in CLIPS:
		var duration: float = zhao.play_original(clip, true)
		if duration <= 0.0:
			printerr("POSE_ERROR missing ", clip)
			quit(1)
			return
		var ap: AnimationPlayer = zhao.native_animator
		ap.play(clip, 0.0)
		ap.pause()
		for fraction in [0.0, 0.25, 0.5, 0.75]:
			ap.seek(duration * fraction, true)
			var rig: Skeleton3D = zhao.skeleton
			var hand := rig.get_bone_global_pose(rig.find_bone("Bip001 R Hand")).origin
			var neck := rig.get_bone_global_pose(rig.find_bone("Bip001 Neck")).origin
			var head := rig.get_bone_global_pose(rig.find_bone("Bip001 Head")).origin
			var left := rig.get_bone_global_pose(rig.find_bone("Bip001 L Foot")).origin
			var right := rig.get_bone_global_pose(rig.find_bone("Bip001 R Foot")).origin
			print("ORIGINAL_POSE ", clip, " ", fraction, " hand=", hand, " head=", head, " feet=", left, "/", right)
			if absf(left.z) > 2.0 or absf(right.z) > 2.0:
				printerr("POSE_ERROR visual root detached from collider: ", clip, " ", left, " ", right)
				quit(1)
				return
			if not hand.is_finite() or not head.is_finite() or not left.is_finite() or not right.is_finite() or head.distance_to(neck) < 0.01:
				printerr("POSE_ERROR non-finite pose or collapsed neck: ", clip)
				quit(1)
				return
	print("SOURCE_PROBE_DONE")
	quit(0)
