extends SceneTree
## Prints clip lengths, authored root travel, sword geometry and blade-tip speed,
## the data used to choose the strike moments in Player.gd.
const ROOT := "Bip001"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	preload("res://tests/stage.gd").open_ground(scene)
	# These checks are about her alone; enemy_review.gd covers this enemy.
	scene.find_child("ComplexCorrupted", true, false).free()
	await create_timer(0.5).timeout
	var player = scene.find_child("Player", true, false)
	player.set_process(false)
	player.set_physics_process(false)
	var zhao = player._zhao
	var rig: Skeleton3D = zhao.skeleton
	player._visual.rotation = Vector3.ZERO
	var visual_inverse: Transform3D = player._visual.global_transform.affine_inverse()
	print("RIG scale=", rig.global_basis.get_scale(), " facing_local=", (visual_inverse.basis * rig.global_basis))
	for part in [zhao.weapon, zhao.weapon02]:
		var mi := part as MeshInstance3D
		print("WEAPON ", part.name if part else "null", " skin=", mi.skin if mi else null, " parent=", mi.get_parent().name if mi else "")
		if mi == null: continue
		for surface in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones = arrays[Mesh.ARRAY_BONES]
			var box := {}
			for v in verts.size():
				var key := "none"
				var point := verts[v]
				if bones != null and mi.skin != null:
					var bind: int = bones[v * (bones.size() / verts.size())]
					key = str(mi.skin.get_bind_name(bind)) + "/" + str(mi.skin.get_bind_bone(bind))
					point = mi.skin.get_bind_pose(bind) * point
				if not box.has(key): box[key] = AABB(point, Vector3.ZERO)
				else: box[key] = (box[key] as AABB).expand(point)
			print("  surface ", surface, " verts=", verts.size(), " bone boxes=", box)
	var prop := rig.find_bone("Bip001 Prop1")
	var animator: AnimationPlayer = zhao.native_animator
	for file in DirAccess.get_files_at("res://game/characters/zhao/animations/"):
		if not file.ends_with(".res"): continue
		var clip := file.get_basename()
		var length: float = zhao.play_original(clip, true, 0.0)
		var line := "CLIP %s length=%.3f loop=%d" % [clip, length, animator.get_animation(clip).loop_mode]
		if zhao._original_root_tracks.has(clip):
			var src: Dictionary = zhao._original_root_tracks[clip]
			var a: Vector3 = src.animation.position_track_interpolate(src.track, 0.0)
			for f in [0.25, 0.5, 0.75, 1.0]:
				var b: Vector3 = src.animation.position_track_interpolate(src.track, length * f)
				line += " r%.2f=%s" % [f, str(visual_inverse.basis * rig.global_basis * (b - a)).left(40)]
		print(line)
		if not clip.begins_with("Attack"): continue
		var last := Vector3.ZERO
		var speeds := ""
		var steps := int(length * 30.0)
		for i in steps + 1:
			animator.seek(minf(i / 30.0, length), true)
			var pose := rig.global_transform * rig.get_bone_global_pose(prop)
			var tip: Vector3 = visual_inverse * (pose * Vector3(0.0, -0.55, 0.0))
			if i > 0: speeds += "%d:%.1f(%.2f,%.2f,%.2f) " % [i, tip.distance_to(last) * 30.0, tip.x, tip.y, tip.z]
			last = tip
		print("  TIP30 ", speeds)
	print("CLIP_PROBE_OK")
	quit(0)
