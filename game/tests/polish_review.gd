extends SceneTree
## Photographs and times fixed views of the island. Runs unchanged on older
## versions, so both pictures of a pair come from exactly the same camera.
const VIEWS := {
	"1_rumah_ke_jalan": [Vector2(-51.9, 30.2), -0.873],
	"2_hutan_danau": [Vector2(-19.0, -2.0), 0.0],
	"3_arena_tenggara": [Vector2(43.5, 12.5), -2.36],
	"4_teleport": [Vector2(-37.5, 18.5), 0.55],
	"5_dalam_hutan": [Vector2(-42.0, -3.5), 0.4],
	"6_pantai": [Vector2(66.0, 33.0), -2.5],
	"7_area_musuh": [Vector2(-5.0, 31.5), 0.0],
}

# What each part of the picture costs in the two heaviest views.
func _parts(player: CharacterBody3D, world: Node3D) -> void:
	for label: String in ["1_rumah_ke_jalan", "7_area_musuh"]:
		var at: Vector2 = VIEWS[label][0]
		player.global_position = Vector3(at.x, world.ground_at(at) + 0.05, at.y)
		player._yaw = VIEWS[label][1]
		player._update_camera()
		player._pivot.global_position = player._camera_anchor()
		for i in 12:
			await RenderingServer.frame_post_draw
		var env: Environment = world.get_node("DayEnvironment").environment
		var line := "PARTS " + label
		for part in ["", "Grass", "Nature", "House", "IslandGround", "Ocean", "sky", "adjust", "glow", "Player"]:
			var toned := env.adjustment_enabled
			match part:
				"": pass
				"sky": env.background_mode = Environment.BG_COLOR
				"adjust": env.adjustment_enabled = false
				"glow": env.glow_enabled = false
				_: world.get_node(part).visible = false
			var times := []
			for i in 6:
				var began := Time.get_ticks_usec()
				await RenderingServer.frame_post_draw
				times.append((Time.get_ticks_usec() - began) / 1000.0)
			times = times.slice(1)
			times.sort()
			line += " | %s %.0f" % [part if part != "" else "all", times[2]]
			env.background_mode = Environment.BG_SKY
			env.adjustment_enabled = toned
			env.glow_enabled = true
			if world.has_node(part) and part != "":
				world.get_node(part).visible = true
		print(line)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 60:
		await physics_frame
	var player: CharacterBody3D = scene.find_child("Player", true, false)
	var world: Node3D = player.get_parent()
	for enemy in get_nodes_in_group("targetable_enemies"):
		enemy.set_physics_process(false)
	player._damage_invulnerability = 99999.0
	for label: String in VIEWS:
		var at: Vector2 = VIEWS[label][0]
		player.global_position = Vector3(at.x, world.ground_at(at) + 0.05, at.y)
		player.velocity = Vector3.ZERO
		player._yaw = VIEWS[label][1]
		player._visual.rotation.y = VIEWS[label][1] + PI
		player._update_camera()
		player._pivot.global_position = player._camera_anchor()
		for i in 12: # the grass looks for the camera every 0.12 s
			await RenderingServer.frame_post_draw
		var camera := root.get_camera_3d()
		print("CAMERA %s %v %v" % [label, camera.global_position, camera.global_rotation])
		if not args.is_empty():
			root.get_texture().get_image().save_png(args[0].path_join(label + ".png"))
		var times := []
		for i in 9:
			var began := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			times.append((Time.get_ticks_usec() - began) / 1000.0)
		times.sort()
		print("TIME %s %.1f ms, %d calls, %d triangles" % [label, times[4], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	if args.is_empty():
		await _parts(player, world)
	# Does this renderer apply the colour adjustment at all?
	var env: Environment = world.get_node("DayEnvironment").environment
	if env.adjustment_enabled:
		var tones := []
		for on in [true, false]:
			env.adjustment_enabled = on
			for i in 2:
				await RenderingServer.frame_post_draw
			var small := root.get_texture().get_image()
			small.resize(160, 90, Image.INTERPOLATE_BILINEAR)
			tones.append(small)
		var gap := 0.0
		for i in 160 * 90:
			var a: Color = tones[0].get_pixel(i % 160, i / 160)
			var b: Color = tones[1].get_pixel(i % 160, i / 160)
			gap += absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
		print("ADJUSTMENT changes a pixel by %.4f on average" % (gap / (160 * 90 * 3)))
	print("POLISH_REVIEW_OK")
	quit()
