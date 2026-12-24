extends SceneTree
## Photographs Zhao's own model for the HUD portrait: plain background, head and
## shoulders, a few angles. tools/build_hud.py makes the picture of the HUD from one.
## godot --path game --resolution 720x720 --script res://tests/portrait_capture.gd -- OUTDIR

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 100:
		await physics_frame
	var player: Node3D = scene.find_child("Player", true, false)
	for node in player.get_parent().get_children():
		if node is Node3D and node != player and not node is Light3D:
			node.visible = false
	for layer in scene.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	var camera := Camera3D.new()
	camera.fov = 13.0
	var plain := Environment.new()
	plain.background_mode = Environment.BG_COLOR
	plain.background_color = Color(1.0, 0.0, 1.0)
	plain.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	plain.ambient_light_color = Color(0.85, 0.88, 0.95)
	plain.ambient_light_energy = 0.8
	camera.environment = plain
	player.get_parent().add_child(camera)
	camera.current = true
	var skeleton: Skeleton3D = player._zhao.skeleton
	var head := skeleton.find_bone("Bip001 Head")
	print("HEAD ", head, " ", skeleton.global_transform * skeleton.get_bone_global_pose(head).origin)
	var shot := 0
	for turn: float in [0.0, 0.35, -0.35, 0.6, -0.6]:
		var at: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(head).origin + Vector3.UP * 0.06
		var ahead: Vector3 = player._visual.global_basis.z.normalized().rotated(Vector3.UP, turn)
		camera.global_position = at + ahead * 2.0 + Vector3.UP * 0.1
		camera.look_at(at)
		# The sun from her front, a little to one side, so her face is not in shade.
		for sun in scene.find_children("*", "DirectionalLight3D", true, false):
			sun.look_at_from_position(Vector3.ZERO, -(ahead.rotated(Vector3.UP, 0.45) + Vector3.UP * 0.35))
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("portrait_%d.png" % shot))
		shot += 1
	print("PORTRAIT_OK")
	quit()
