extends SceneTree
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
	print("SOURCE_PROBE_DONE")
	quit(0)
