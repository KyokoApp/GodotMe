extends SceneTree
## Load exactly the raw PCKs the installed launcher would mount, then confirm
## the actual game scene builds its camera and 3D tree meshes.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_fail("Missing directory containing packages")
		return
	var dir := String(args[0])
	for name in ["core", "characters", "enemies", "world", "ui", "audio"]:
		var path := dir.path_join("%s_100.pck" % name)
		if not ProjectSettings.load_resource_pack(path):
			_fail("Unable to mount " + path)
			return
	var scene := load("res://game/Main.tscn") as PackedScene
	if scene == null:
		_fail("Main scene did not load")
		return
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var cameras := root.find_children("CameraRig", "Node3D", true, false)
	var trees := root.find_children("Tree3D_*", "Node3D", true, false)
	if cameras.size() != 1 or trees.size() < 4:
		_fail("Expected camera and 3D trees; got %d cameras, %d trees" % [cameras.size(), trees.size()])
		return
	var meshes := 0
	for tree in trees:
		meshes += tree.find_children("*", "MeshInstance3D", true, false).size()
	if meshes < trees.size():
		_fail("Some trees have no 3D meshes")
		return
	print("CONTENT_SMOKE_OK cameras=%d trees=%d meshes=%d" % [cameras.size(), trees.size(), meshes])
	game.queue_free()
	await process_frame
	quit(0)

func _fail(message: String) -> void:
	printerr("CONTENT_SMOKE_FAILED: " + message)
	quit(1)
