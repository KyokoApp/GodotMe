extends SceneTree
## Contact sheets of clips that are not in the game yet: every tenth of a second
## from the side and from the front, to choose what an attack uses and when.
## godot --path game --resolution 320x320 --script res://tests/clip_sheet.gd -- CLIPS_DIR OUTDIR
const COLUMNS := 10
const STEP := 0.1

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 60:
		await process_frame
	var player = scene.find_child("Player", true, false)
	player.set_process(false)
	player.set_physics_process(false)
	for node in player.get_parent().get_children():
		if node is Node3D and node != player and not node is Light3D:
			node.visible = false
	for layer in scene.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	var rig: Skeleton3D = player._zhao.skeleton
	player._zhao.native_animator.stop()
	player._visual.rotation = Vector3.ZERO
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	floor_mesh.mesh = plane
	player.get_parent().add_child(floor_mesh)
	floor_mesh.global_position = player.global_position
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.6
	player.get_parent().add_child(camera)
	camera.current = true
	var animator := AnimationPlayer.new()
	rig.add_child(animator)
	animator.root_node = NodePath("..")
	var library := AnimationLibrary.new()
	animator.add_animation_library("", library)
	for file in DirAccess.get_files_at(args[0]):
		if not file.ends_with(".res"):
			continue
		var clip := file.get_basename()
		var animation: Animation = load(args[0].path_join(file))
		library.add_animation(clip, animation)
		var count := int(animation.length / STEP) + 1
		var sheet := Image.create(COLUMNS * 320, ceili(count / float(COLUMNS)) * 640, false, Image.FORMAT_RGB8)
		animator.play(clip)
		animator.pause()
		for i in count:
			animator.seek(minf(i * STEP, animation.length), true)
			for side in 2:
				var at: Vector3 = player.global_position + Vector3(0, 1.5, 0)
				var away := Vector3(8, 0.8, 0) if side == 0 else Vector3(0, 0.8, 8)
				camera.look_at_from_position(at + away, at)
				await process_frame
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				image.convert(Image.FORMAT_RGB8)
				image.resize(320, 320)
				sheet.blit_rect(image, Rect2i(0, 0, 316, 316), Vector2i(i % COLUMNS * 320, i / COLUMNS * 640 + side * 320))
		sheet.save_jpg(args[1].path_join(clip + ".jpg"), 0.85)
	print("SHEETS_OK")
	quit(0)
