extends SceneTree
## The sea's edge at several moments: the same stretch of beach a few seconds
## apart, close by, from far and from above, plus the lake, which stays calm.
var _player: CharacterBody3D
var _world: Node3D
var _out := ""

func _initialize() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_out.path_join(label + ".jpg"), 0.92)

func _stand(at: Vector2, yaw: float) -> void:
	_player.global_position = Vector3(at.x, _world.ground_at(at) + 0.05, at.y)
	_player.velocity = Vector3.ZERO
	_player._yaw = yaw
	_player._visual.rotation.y = yaw + PI
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()

func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(40)
	_player = scene.find_child("Player", true, false)
	_world = _player.get_parent()
	for enemy in get_nodes_in_group("targetable_enemies"):
		enemy.set_physics_process(false)
	# Along the south-east beach, along the south one, and out to sea.
	for view in [["1_menyusur", Vector2(74.0, 0.0), 2.75, 6], ["2_selatan", Vector2(20.0, 36.5), -1.25, 2], ["3_ke_laut", Vector2(20.0, 33.0), PI, 2], ["4_danau", Vector2(1.0, -9.5), -0.2, 1]]:
		_stand(view[1], view[2])
		await _frames(20)
		for i in view[3]:
			await _shot("%s_%d" % [view[0], i])
			await _frames(75) # 2.5 seconds at 30 frames a second.
	scene.find_child("HUD", true, false).visible = false
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 24.0
	_world.add_child(eye)
	eye.global_position = Vector3(20, 30, 38)
	eye.rotation_degrees = Vector3(-90, 0, 0)
	eye.current = true
	for i in 6:
		await _frames(2)
		await _shot("5_atas_%d" % i)
		await _frames(43)
	print("SHORE_REVIEW_OK")
	quit()
