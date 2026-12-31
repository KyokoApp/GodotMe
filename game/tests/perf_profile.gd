extends SceneTree
## Where the time of a frame goes. Runs unchanged on older versions.
##   -- zones DIR   photo, frame time, draw calls and triangles of every zone
##   -- parts       the same without one part of the picture at a time
##   -- cpu         (headless) what the scripts cost per frame
##   -- hitch       longest frame of the first and the second use of each action
const VIEWS := {
	"1_rumah_ke_jalan": [Vector2(-51.9, 30.2), -0.873],
	"2_hutan_danau": [Vector2(-19.0, -2.0), 0.0],
	"3_arena_tenggara": [Vector2(43.5, 12.5), -2.36],
	"4_teleport": [Vector2(-37.5, 18.5), 0.55],
	"5_dalam_hutan": [Vector2(-42.0, -3.5), 0.4],
	"6_pantai": [Vector2(66.0, 33.0), -2.5],
	"7_area_musuh": [Vector2(-5.0, 31.5), 0.0],
	"8_rumah": [Vector2(-54.0, 36.5), 0.35],
}
var _player: CharacterBody3D
var _world: Node3D
var _scene: Node

func _initialize() -> void:
	call_deferred("_run")

func _go(label: String) -> void:
	var at: Vector2 = VIEWS[label][0]
	_player.global_position = Vector3(at.x, _world.ground_at(at) + 0.05, at.y)
	_player.velocity = Vector3.ZERO
	_player._yaw = VIEWS[label][1]
	_player._visual.rotation.y = VIEWS[label][1] + PI
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()

func _frames(count: int) -> void:
	for i in count:
		await RenderingServer.frame_post_draw

func _time(count: int) -> float:
	var times := []
	for i in count:
		var began := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		times.append((Time.get_ticks_usec() - began) / 1000.0)
	times.sort()
	return times[count / 2]

func _calls() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)

func _triangles() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_scene = (load("res://game/Main.tscn") as PackedScene).instantiate()
	_scene.set("force_world", "diorama") # Frame cost is profiled on the map plan's island.
	root.add_child(_scene)
	for i in 60:
		await physics_frame
	_player = _scene.find_child("Player", true, false)
	_world = _player.get_parent()
	_player._damage_invulnerability = 99999.0
	# Several loads run in the background; both versions finish them first.
	for i in 400 if args[0] == "cpu" else 90:
		await process_frame
	if args[0] != "hitch":
		for enemy in get_nodes_in_group("targetable_enemies"):
			enemy.set_physics_process(args[0] == "cpu")
	await call("_" + args[0], args)
	print("PERF_OK")
	quit()

func _zones(args: PackedStringArray) -> void:
	for label: String in VIEWS:
		_go(label)
		await _frames(16)
		var camera := root.get_camera_3d()
		print("CAMERA %s %v %v" % [label, camera.global_position, camera.global_rotation])
		if args.size() > 1:
			root.get_texture().get_image().save_png(args[1].path_join(label + ".png"))
		var ms := await _time(9)
		print("ZONE %s %.1f ms %d calls %d triangles" % [label, ms, _calls(), _triangles()])

func _parts(_args: PackedStringArray) -> void:
	var env: Environment = _world.get_node("DayEnvironment").environment
	var sun: DirectionalLight3D = _world.get_node("Sunlight")
	for label: String in ["1_rumah_ke_jalan", "3_arena_tenggara", "7_area_musuh"]:
		_go(label)
		await _frames(16)
		var line := "PARTS " + label
		for part in ["semua", "Grass", "Nature", "House", "IslandGround", "Ocean", "Player", "ComplexCorrupted", "WaterMonster1", "WaterMonster2", "Dullahan", "HUD", "langit", "poles", "bayangan", "msaa"]:
			var node: Node = _world.get_node_or_null(part) if part != "HUD" else _scene.get_node("HUD")
			match part:
				"semua": pass
				"langit": env.background_mode = Environment.BG_COLOR
				"poles": env.adjustment_enabled = false; env.glow_enabled = false
				"bayangan": sun.shadow_enabled = false
				"msaa": root.msaa_3d = Viewport.MSAA_DISABLED
				_:
					if node != null:
						node.set("visible", false)
			await _frames(2)
			var ms := await _time(5)
			line += " | %s %.0f ms %d dc %dk" % [part, ms, _calls(), _triangles() / 1000]
			env.background_mode = Environment.BG_SKY
			env.adjustment_enabled = true
			env.glow_enabled = true
			sun.shadow_enabled = true
			root.msaa_3d = Viewport.MSAA_2X
			if node != null:
				node.set("visible", true)
		print(line)

func _loop_ms() -> float:
	var began := Time.get_ticks_usec()
	for i in 300:
		await process_frame
	return (Time.get_ticks_usec() - began) / 300000.0

func _cpu(_args: PackedStringArray) -> void:
	var map: Node = _scene.find_child("MiniMap", true, false)
	var overlay: Node = _scene.find_child("TouchOverlay", true, false)
	for label: String in ["1_rumah_ke_jalan", "7_area_musuh", "3_arena_tenggara"]:
		_go(label)
		await _loop_ms()
		var line := "CPU %s semua %.3f ms" % [label, await _loop_ms()]
		var parts := {"minimap": map, "tombol": overlay, "Player": _player, "Grass": _world.get_node("Grass"), "ComplexCorrupted": _world.get_node("ComplexCorrupted"), "WaterMonster1": _world.get_node("WaterMonster1"), "Diorama": _world, "HologramArtifact": _world.get_node("HologramArtifact")}
		if _world.has_node("Dullahan"):
			parts["Dullahan"] = _world.get_node("Dullahan")
		for part: String in parts:
			parts[part].process_mode = Node.PROCESS_MODE_DISABLED
			line += " | -%s %.3f" % [part, await _loop_ms()]
			parts[part].process_mode = Node.PROCESS_MODE_INHERIT
		print(line)

func _hitch(_args: PackedStringArray) -> void:
	_go("7_area_musuh")
	await _frames(12)
	var steady := await _time(9)
	print("HITCH frame biasa %.0f ms" % steady)
	for round_ in 2:
		for action in ["combo", "skill", "ult", "dash", "lari"]:
			var worst := 0.0
			match action:
				"dash": _player.request_evade()
				"lari": _player.set_move_input(Vector2(0, -1))
				"skill", "ult":
					_player.select_skill(0 if action == "skill" else 1)
					_player.set("energy", 1.0)
					_player.request_shot()
			for i in 70 if action != "ult" else 230:
				if action == "combo" and i % 14 == 0:
					_player.request_sword_attack()
				var began := Time.get_ticks_usec()
				await RenderingServer.frame_post_draw
				worst = maxf(worst, (Time.get_ticks_usec() - began) / 1000.0)
			_player.set_move_input(Vector2.ZERO)
			print("HITCH %d %s terlama %.0f ms" % [round_ + 1, action, worst])
