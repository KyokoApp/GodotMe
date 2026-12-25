extends SceneTree
## Prints what the supplied FBX actually contains after the engine reads it:
## skeletons, bone names, meshes and every animation clip. Used while wiring her
## up; prints only, changes nothing.

const MODEL := "res://game/characters/leviathan/102701_tpose.fbx"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var document := FBXDocument.new()
	var state := FBXState.new()
	var error := document.append_from_file(MODEL, state)
	print("PROBE append=", error)
	var scene := document.generate_scene(state) as Node3D
	if scene == null:
		print("PROBE no scene")
		quit(1)
		return
	print("PROBE scene=", scene.get_class(), " name=", scene.name, " children=", scene.get_child_count())
	var rigs := scene.find_children("*", "Skeleton3D", true, false)
	print("PROBE skeletons=", rigs.size())
	if rigs.is_empty():
		quit(1)
		return
	var skeleton := rigs[0] as Skeleton3D
	var names: Array = []
	for i in skeleton.get_bone_count():
		names.append(skeleton.get_bone_name(i))
	print("PROBE bones=", names.size())
	var props: Array = names.filter(func(one: String) -> bool: return one.to_lower().contains("prop"))
	print("PROBE props=", props)
	var humanoid: Array = names.filter(func(one: String) -> bool: return one.begins_with("Bip001") and not one.contains("Finger") and not one.contains("Toe") and not one.contains("Nub") and not one.contains("Twist"))
	print("PROBE humanoid=", humanoid)
	var dynamic_bones: int = 0
	for one in names:
		if String(one).begins_with("d_"):
			dynamic_bones += 1
	print("PROBE dynamic=", dynamic_bones)
	var meshes: Array = []
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		meshes.append([String(part.name), part.mesh.get_surface_count(), part.mesh.get_aabb().size, part.skin != null])
	print("PROBE meshes=", meshes)
	for node in scene.find_children("*", "AnimationPlayer", true, false):
		var player := node as AnimationPlayer
		print("PROBE player=", player.name, " root=", player.root_node, " libs=", player.get_animation_library_list())
		for library_name in player.get_animation_library_list():
			var library := player.get_animation_library(library_name)
			var clips: Array = library.get_animation_list()
			print("PROBE lib[", library_name, "] clips=", clips.size())
			print("PROBE clip names=", clips)
			for wanted in ["stand", "run", "run_start", "stop", "attack1", "skill1", "avoid", "hit1", "dead", "skill_qte", "stand_battle"]:
				if library.has_animation(wanted):
					print("PROBE has ", wanted, " len=", library.get_animation(wanted).length, " tracks=", library.get_animation(wanted).get_track_count())
				else:
					print("PROBE MISSING ", wanted)
	print("PROBE_DONE")
	quit(0)
