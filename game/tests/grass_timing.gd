extends SceneTree
## Frame time of the same views with the grass shown and hidden. Runs unchanged
## on 0.5.60 too, so both kinds of grass are timed on one machine in one job.
const VIEWS := {
	"rumah": [Vector2(-54.0, 36.5), 0.35], "teleport": [Vector2(-37.5, 18.5), 0.55],
	"hutan": [Vector2(-42.0, -3.5), 0.4], "danau": [Vector2(1.0, -9.5), -0.2],
	"jalan": [Vector2(-14.0, -4.5), -1.5], "area_musuh": [Vector2(-5.0, 31.5), 0.0],
}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 60:
		await physics_frame
	var player: CharacterBody3D = scene.find_child("Player", true, false)
	var world: Node3D = player.get_parent()
	for enemy in get_nodes_in_group("targetable_enemies"):
		enemy.set_physics_process(false)
	var grass: Array[Node] = []
	if world.has_node("Grass"):
		grass.append(world.get_node("Grass"))
	else:
		for part in world.get_node("Nature").get_children():
			if part is MultiMeshInstance3D and part.visibility_range_end > 0.0:
				grass.append(part)
	for label: String in VIEWS:
		var at: Vector2 = VIEWS[label][0]
		player.global_position = Vector3(at.x, world.ground_at(at) + 0.05, at.y)
		player.velocity = Vector3.ZERO
		player._yaw = VIEWS[label][1]
		player._update_camera()
		player._pivot.global_position = player._camera_anchor()
		for i in 20:
			await RenderingServer.frame_post_draw
		var times := {true: [], false: []}
		var triangles := {}
		for turn in 6:
			for shown: bool in [true, false]:
				for part in grass:
					part.visible = shown
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				for i in 4:
					var began := Time.get_ticks_usec()
					await RenderingServer.frame_post_draw
					times[shown].append((Time.get_ticks_usec() - began) / 1000.0)
				triangles[shown] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		times[true].sort()
		times[false].sort()
		print("TIME %s frame %.1f ms, without grass %.1f ms, triangles %d / %d" % [label, times[true][12], times[false][12], triangles[true], triangles[false]])
	print("GRASS_TIMING_OK")
	quit()
