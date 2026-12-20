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
	var grass := root.find_children("Grass3D_*", "MultiMeshInstance3D", true, false)
	var rocks := root.find_children("Rock3D_*", "MultiMeshInstance3D", true, false)
	var players := root.find_children("Player", "CharacterBody3D", true, false)
	if grass.is_empty() or rocks.is_empty() or players.size() != 1:
		_fail("Missing player, 3D grass or rocks")
		return
	var player = players[0]
	var visuals := player.find_children("TravellerModel", "Node3D", true, false)
	if visuals.is_empty() or visuals[0].find_children("*", "MeshInstance3D", true, false).is_empty():
		_fail("3D character did not load")
		return
	# Send real multitouch events through the viewport, not only direct calls.
	var view_size := root.get_visible_rect().size
	var down := InputEventScreenTouch.new()
	down.index = 3
	down.position = Vector2(view_size.x * 0.2, view_size.y * 0.75)
	down.pressed = true
	root.push_input(down, true)
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = down.position + Vector2(0, -50)
	drag.relative = Vector2(0, -50)
	root.push_input(drag, true)
	if player.move_input.y > -0.3:
		_fail("Touch joystick did not respond; viewport=%s pos=%s stick=%d input=%s processing=%s" % [view_size, down.position, player.stick_touch, player.move_input, player.is_processing_input()])
		return
	var up := InputEventScreenTouch.new()
	up.index = 3
	up.position = drag.position
	up.pressed = false
	root.push_input(up, true)
	if player.move_input.length() > 0.01:
		_fail("Touch joystick did not reset")
		return
	for i in range(10):
		await physics_frame
	var start: Vector3 = player.global_position
	player.set_move_input(Vector2(0, -1))
	for i in range(30):
		await physics_frame
	player.set_move_input(Vector2.ZERO)
	if player.global_position.distance_to(start) < 0.2:
		_fail("Player did not move")
		return
	# The avatar's local +Z is its facing direction; it must follow motion,
	# not point back towards the camera while moving forward.
	var visual := player.get_node("CharacterVisual") as Node3D
	var facing := visual.global_transform.basis.z.normalized()
	var travelled: Vector3 = (player.global_position - start).normalized()
	if facing.dot(travelled) < 0.8:
		_fail("Character is facing away from its movement direction")
		return
	var before_jump: float = player.global_position.y
	player.request_jump()
	for i in range(12):
		await physics_frame
	if player.global_position.y < before_jump + 0.05:
		_fail("Player did not jump")
		return
	print("CONTENT_SMOKE_OK cameras=%d trees=%d player_moved=true player_jumped=true" % [cameras.size(), trees.size()])
	game.queue_free()
	await process_frame
	quit(0)

func _fail(message: String) -> void:
	printerr("CONTENT_SMOKE_FAILED: " + message)
	quit(1)
