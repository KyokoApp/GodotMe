extends SceneTree
## Diagnostic only: this does not install a character or modify gameplay.
## Run in a Godot 4.7.2 project where the FBX and its textures have been imported:
## godot --headless --path PROJECT --script /path/to/zhao_pose_probe.gd -- \
##   --fbx=res://Avatar_Female_Size00_XiaoZhao_UI.fbx --source=res://traveller.glb
## The project must also contain the two map scripts at res://game/characters/.

const ZHAO = preload("res://game/characters/ZhaoBoneMap.gd")
const UAL = preload("res://game/characters/BowBoneMap.gd")
const CLIPS = ["Idle_Loop", "Walk_Loop", "Jog_Fwd_Loop", "Sword_Heavy_Combo", "Sword_Regular_A", "Sword_Regular_B", "Sword_Regular_C", "Sword_Block", "Sword_Dash"]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var fbx_path := ""
	var source_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--fbx="):
			fbx_path = arg.trim_prefix("--fbx=")
		elif arg.begins_with("--source="):
			source_path = arg.trim_prefix("--source=")
	if fbx_path.is_empty() or source_path.is_empty():
		printerr("Provide --fbx= and --source= paths")
		quit(2)
		return
	var document := FBXDocument.new()
	var state := FBXState.new()
	var err := document.append_from_file(fbx_path, state)
	if err != OK:
		printerr("FBX import failed: ", err)
		quit(1)
		return
	var target := document.generate_scene(state)
	var ual_document := GLTFDocument.new()
	var ual_state := GLTFState.new()
	err = ual_document.append_from_buffer(FileAccess.get_file_as_bytes(source_path), "", ual_state)
	if err != OK:
		printerr("UAL import failed: ", err)
		target.free()
		quit(1)
		return
	var source := ual_document.generate_scene(ual_state)
	root.add_child(source)
	root.add_child(target)
	await process_frame
	var target_rigs := target.find_children("*", "Skeleton3D", true, false)
	var source_rigs := source.find_children("*", "Skeleton3D", true, false)
	var players := source.find_children("*", "AnimationPlayer", true, false)
	if target_rigs.is_empty() or source_rigs.is_empty() or players.is_empty():
		printerr("Missing skeleton or animation player")
		quit(1)
		return
	var target_rig := target_rigs[0] as Skeleton3D
	var source_rig := source_rigs[0] as Skeleton3D
	var player := players[0] as AnimationPlayer
	var missing := ZHAO.missing_bones(target_rig)
	var source_missing := UAL.missing_bones(source_rig)
	if not missing.is_empty() or not source_missing.is_empty() or source_rig.find_bone("root") < 0:
		printerr("Missing target bones: ", missing, "; missing UAL bones: ", source_missing)
		quit(1)
		return
	print("FBX imported; Zhao bones: ", target_rig.get_bone_count(), "; Prop1 index: ", target_rig.find_bone("Bip001 Prop1"))
	for clip in CLIPS:
		if not player.has_animation(clip):
			printerr("Missing animation: ", clip)
			quit(1)
			return
		print("Available clip: ", clip, " (", player.get_animation(clip).length, "s)")
	var mapping: Dictionary = UAL.QUATERNIUS.duplicate()
	mapping["Root"] = "root"
	player.play("Idle_Loop")
	player.seek(0.0, true)
	var baseline := {}
	for key in ZHAO.ZHAO:
		baseline[key] = source_rig.get_bone_global_pose(source_rig.find_bone(mapping[key])).basis.orthonormalized()
	var wrist := target_rig.find_bone("Bip001 R Hand")
	var prop := target_rig.find_bone("Bip001 Prop1")
	var head := target_rig.find_bone("Bip001 Head")
	var foot := target_rig.find_bone("Bip001 L Foot")
	for clip in CLIPS:
		player.play(clip)
		for fraction in [0.0, 0.25, 0.5, 0.75]:
			player.seek(player.get_animation(clip).length * fraction, true)
			for key in ZHAO.ZHAO:
				var si := source_rig.find_bone(mapping[key])
				var ti := target_rig.find_bone(ZHAO.ZHAO[key])
				var parent := target_rig.get_bone_parent(ti)
				var animated := source_rig.get_bone_global_pose(si).basis.orthonormalized()
				var rest := target_rig.get_bone_global_rest(ti).basis.orthonormalized()
				var desired: Basis = animated * (baseline[key] as Basis).inverse() * rest
				var parent_pose := Basis.IDENTITY if parent < 0 else target_rig.get_bone_global_pose(parent).basis.orthonormalized()
				target_rig.set_bone_pose_rotation(ti, (parent_pose.inverse() * desired).get_rotation_quaternion())
			target_rig.set_bone_pose_position(prop, Vector3.ZERO)
			var hand_pos := target_rig.get_bone_global_pose(wrist).origin
			var prop_pos := target_rig.get_bone_global_pose(prop).origin
			var head_pos := target_rig.get_bone_global_pose(head).origin
			var foot_pos := target_rig.get_bone_global_pose(foot).origin
			print("POSE ", clip, " ", fraction, " wrist=", hand_pos, " prop_distance=", hand_pos.distance_to(prop_pos), " head=", head_pos, " foot=", foot_pos)
			if hand_pos.distance_to(prop_pos) > 0.001 or (clip == "Idle_Loop" and hand_pos.x > -0.05):
				printerr("Incorrect idle wrist or detached weapon")
				quit(1)
				return
	print("PROBE_OK: mapped idle, locomotion and sword poses sampled; visual and gameplay checks remain separate")
	source.queue_free()
	target.queue_free()
	await process_frame
	quit(0)
