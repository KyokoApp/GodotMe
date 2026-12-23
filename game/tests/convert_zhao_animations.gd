extends SceneTree
## Offline conversion of extracted Unity samples to native Godot Animation files.
## Input comes from tools/prepare_locomotion.py (which has the current clip list).
## Run after importing the project: --script res://tests/convert_zhao_animations.gd -- <input> <output>
const CLIPS := [
	"TurnBack",
	"Walk_Start",
	"Walk_End",
	"MainCity_Idle_Loop",
	"MainCity_Stand_Idle01_Loop",
	"MainCity_Run_Start",
	"MainCity_Run_Loop",
	"MainCity_Sprint_Loop",
	"MainCity_Run_End_L",
	"MainCity_Run_End_R",
	"MainCity_Run_TurnBack",
	"MainCity_RunToWalk",
	"MainCity_Walk_Start",
	"MainCity_Walk_Loop",
	"MainCity_Walk_End_L",
	"MainCity_Walk_End_R",
	"MainCity_TurnAround_L",
	"MainCity_TurnAround_R",
]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		_fail("expected input and output paths")
		return
	var doc := FBXDocument.new()
	var state := FBXState.new()
	if doc.append_from_file("res://game/characters/zhao/Zhao.fbx", state) != OK:
		_fail("could not load Zhao FBX")
		return
	var model := doc.generate_scene(state)
	root.add_child(model)
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if rigs.size() != 1:
		_fail("expected exactly one skeleton")
		return
	var rig := rigs[0] as Skeleton3D
	DirAccess.make_dir_recursive_absolute(args[1])
	var path_map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0].path_join("paths.json")))
	for clip_name in CLIPS:
		var bytes := FileAccess.get_file_as_bytes(args[0].path_join(clip_name + ".json.gz"))
		var data := bytes.decompress_dynamic(128 * 1024 * 1024, FileAccess.COMPRESSION_GZIP)
		if data.is_empty():
			_fail("cannot decompress " + clip_name)
			return
		var parsed: Variant = JSON.parse_string(data.get_string_from_utf8())
		if not parsed is Dictionary:
			_fail("invalid JSON in " + clip_name)
			return
		var anim := Animation.new()
		anim.resource_name = clip_name
		anim.loop_mode = Animation.LOOP_LINEAR if clip_name.ends_with("_Loop") else Animation.LOOP_NONE
		var length := 0.0
		var unknown := 0
		for kind in ["rotation", "position", "scale"]:
			var curves: Dictionary = parsed[kind]
			for key_path: String in curves:
				var path: String = path_map.get(key_path, key_path)
				if not path.begins_with("Bone_Root/Bip001"):
					continue
				var bone_name := path.get_file()
				if rig.find_bone(bone_name) < 0:
					unknown += 1
					continue
				var track_type := Animation.TYPE_ROTATION_3D if kind == "rotation" else (Animation.TYPE_POSITION_3D if kind == "position" else Animation.TYPE_SCALE_3D)
				var track := anim.add_track(track_type)
				anim.track_set_path(track, NodePath(".:" + bone_name))
				anim.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
				for key: Array in curves[key_path]:
					var t := float(key[0])
					var value: Variant
					if kind == "rotation":
						value = Quaternion(float(key[1]), -float(key[2]), -float(key[3]), float(key[4])).normalized()
					else:
						value = Vector3(-float(key[1]), float(key[2]), float(key[3])) if kind == "position" else Vector3(float(key[1]), float(key[2]), float(key[3]))
					anim.track_insert_key(track, t, value)
					length = maxf(length, t)
		anim.length = maxf(length, 0.001)
		if anim.get_track_count() < 30:
			_fail("too few mapped tracks in " + clip_name + ": " + str(anim.get_track_count()))
			return
		if parsed.has("turn"):
			# 0..1 at 60 per second; Player turns the body by it.
			anim.set_meta("turn", PackedFloat32Array(parsed.turn))
		var output: String = args[1].path_join(clip_name + ".res")
		var save_error := ResourceSaver.save(anim, output, ResourceSaver.FLAG_COMPRESS)
		if save_error != OK:
			_fail("saving " + output + ": " + str(save_error))
			return
		print("CONVERTED ", clip_name, " tracks=", anim.get_track_count(), " missing=", unknown, " length=", anim.length)
	print("ZHAO_CONVERT_OK")
	quit(0)

func _fail(message: String) -> void:
	printerr("ZHAO_CONVERT_ERROR ", message)
	quit(1)
