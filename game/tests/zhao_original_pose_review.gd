extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	preload("res://tests/stage.gd").open_ground(scene)
	# These checks are about her alone; enemy_review.gd covers this enemy.
	scene.find_child("ComplexCorrupted", true, false).free()
	await create_timer(1.0).timeout
	var player = scene.find_child("Player", true, false)
	if player == null or player._zhao == null:
		printerr("POSE_REVIEW_ERROR player or Zhao missing")
		quit(1)
		return
	player.set_process(false)
	player.set_physics_process(false)
	player._zhao.native_animator.stop()
	var rig: Skeleton3D = player._zhao.skeleton
	for bone_name in ["Bip001", "Bip001 Pelvis", "Bip001 Spine", "Bip001 L UpperArm", "Bip001 R Hand", "Bip001 L Foot", "Bip001 Prop1"]:
		var idx := rig.find_bone(bone_name)
		var rest := rig.get_bone_rest(idx)
		print("REST_LOCAL ", bone_name, " pos=", rest.origin, " rot=", rest.basis.get_rotation_quaternion(), " scale=", rest.basis.get_scale())
	var animator := AnimationPlayer.new()
	animator.root_node = NodePath("..")
	rig.add_child(animator)
	var library := AnimationLibrary.new()
	for clip in ["Idle_Loop", "Attack_Normal_01"]:
		var source: Animation = load("res://game/characters/zhao/animations/" + clip + ".res")
		library.add_animation(clip, source)
		var flip := source.duplicate(true) as Animation
		for track in flip.get_track_count():
			var type := flip.track_get_type(track)
			for key in flip.track_get_key_count(track):
				if type == Animation.TYPE_POSITION_3D:
					var v: Vector3 = flip.track_get_key_value(track, key)
					v.x = -v.x
					flip.track_set_key_value(track, key, v)
				elif type == Animation.TYPE_ROTATION_3D:
					var q: Quaternion = flip.track_get_key_value(track, key)
					flip.track_set_key_value(track, key, Quaternion(q.x, -q.y, -q.z, q.w))
		library.add_animation(clip + "_flipped", flip)
	animator.add_animation_library("", library)
	var camera := Camera3D.new()
	camera.fov = 32.0
	player.add_child(camera)
	camera.global_position = player.global_position + Vector3(1.5, 1.15, -2.0)
	camera.look_at(player.global_position + Vector3(0, 0.65, 0), Vector3.UP)
	camera.current = true
	var hud = scene.get("_hud")
	if hud != null: hud.visible = false
	for clip in ["Idle_Loop", "Idle_Loop_flipped", "Attack_Normal_01", "Attack_Normal_01_flipped"]:
		animator.play(clip)
		animator.pause()
		animator.seek(0.0 if clip.begins_with("Idle") else 0.4, true)
		for i in range(3): await process_frame
		var head := rig.get_bone_global_pose(rig.find_bone("Bip001 Head")).origin
		var foot := rig.get_bone_global_pose(rig.find_bone("Bip001 L Foot")).origin
		var hand := rig.get_bone_global_pose(rig.find_bone("Bip001 R Hand")).origin
		print("ORIGINAL_POSE ", clip, " head=", head, " foot=", foot, " hand=", hand)
		await RenderingServer.frame_post_draw
		var err := root.get_texture().get_image().save_png("/tmp/zhao-original-" + clip + ".png")
		if err != OK:
			printerr("POSE_REVIEW_ERROR save failed ", err)
			quit(1)
			return
	# Capture the actual runtime Zhao rig in the middle of a combo clip and a
	# forward dash, using the same renderer and camera framing for comparison.
	for clip in ["Attack_Normal_03", "Evade_Front"]:
		player._zhao.play_original(clip)
		var action: Animation = player._zhao.native_animator.get_animation(clip)
		player._zhao.native_animator.seek(action.length * 0.48, true)
		for i in range(3): await process_frame
		await RenderingServer.frame_post_draw
		var label := "combo-middle" if clip == "Attack_Normal_03" else "dash"
		var err := root.get_texture().get_image().save_png("/tmp/zhao-" + label + ".png")
		if err != OK:
			printerr("POSE_REVIEW_ERROR gameplay capture failed ", label, " ", err)
			quit(1)
			return
	print("POSE_REVIEW_OK")
	quit(0)
