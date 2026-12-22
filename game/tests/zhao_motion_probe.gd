extends SceneTree

const ZHAO_VISUAL = preload("res://game/characters/ZhaoVisual.gd")
## Investigate the supplied model and capture the actual game retarget.
func _initialize() -> void:
	call_deferred("_probe")

func _probe() -> void:
	var doc := FBXDocument.new()
	var state := FBXState.new()
	var error := doc.append_from_file("res://game/characters/zhao/Zhao.fbx", state)
	if error != OK:
		printerr("FBX_LOAD_ERROR ", error)
		quit(1)
		return
	var model := doc.generate_scene(state)
	root.add_child(model)
	for player in model.find_children("*", "AnimationPlayer", true, false):
		print("SOURCE_FBX_ANIMATIONS ", player.get_animation_list())
	var rig := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for name in ["Bip001 Head", "Bip001 Neck", "Bip001 L Clavicle", "Bip001 R Clavicle", "Bip001 L Hand", "Bip001 R Hand", "Bip001 L Foot", "Bip001 R Foot", "Bip001 Prop1"]:
		var i := rig.find_bone(name)
		if i < 0:
			printerr("MISSING_BONE ", name)
			quit(1)
			return
		print("BIND ", name, " ", rig.get_bone_global_rest(i).origin)
	model.queue_free()
	var source_doc := GLTFDocument.new()
	var source_state := GLTFState.new()
	if source_doc.append_from_buffer(FileAccess.get_file_as_bytes("res://game/characters/traveller.glb"), "", source_state) != OK:
		printerr("SOURCE_GLTF_ERROR")
		quit(1)
		return
	var source := source_doc.generate_scene(source_state)
	root.add_child(source)
	var source_rig := source.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var animator := source.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var zhao := ZHAO_VISUAL.new()
	root.add_child(zhao)
	if not zhao.setup(source_rig, animator):
		printerr("ZHAO_SETUP_ERROR")
		quit(1)
		return
	for clip in ["Idle_Loop", "Jog_Fwd_Loop", "Sword_Heavy_Combo"]:
		animator.play(clip)
		for fraction in [0.0, 0.25, 0.5, 0.75]:
			animator.seek(animator.get_animation(clip).length * fraction, true)
			for iteration in range(6):
				zhao.update_pose(0.1, 4.8 if clip == "Jog_Fwd_Loop" else 0.0, clip == "Sword_Heavy_Combo", true)
			var zr: Skeleton3D = zhao.skeleton
			var hand := zr.get_bone_global_pose(zr.find_bone("Bip001 R Hand")).origin
			var neck := zr.get_bone_global_pose(zr.find_bone("Bip001 Neck")).origin
			var head := zr.get_bone_global_pose(zr.find_bone("Bip001 Head")).origin
			var left := zr.get_bone_global_pose(zr.find_bone("Bip001 L Foot")).origin
			var right := zr.get_bone_global_pose(zr.find_bone("Bip001 R Foot")).origin
			var prop := zr.get_bone_global_pose(zr.find_bone("Bip001 Prop1")).origin
			var floor_gap: float = minf(left.y, right.y) + zhao.position.y - zhao._rest_foot_y
			print("POSE ", clip, " ", fraction, " hand=", hand, " head=", head, " neck=", neck, " feet=", left, "/", right, " floor_gap=", floor_gap, " prop_gap=", hand.distance_to(prop))
			if clip != "Idle_Loop" and absf(floor_gap) > 0.01:
				printerr("POSE_ERROR lower foot not near floor: ", floor_gap)
				quit(1)
				return
			if hand.distance_to(prop) > 0.001 or head.distance_to(neck) < 0.01:
				printerr("POSE_ERROR disconnected weapon or collapsed neck")
				quit(1)
				return
	print("SOURCE_PROBE_DONE")
	quit(0)
