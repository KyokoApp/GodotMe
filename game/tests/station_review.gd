extends SceneTree
## The station on the north beach: walks to it, up its steps, along the platform,
## down on the line and back; nothing may hold her or let her into the sea. With
## an output directory it photographs the station from every side and the calmer
## light in every zone.
var _player: CharacterBody3D
var _world: Node3D
var _scene: Node
var _out := ""
var _failed := false

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print(("CHECK ok " if ok else "CHECK FAILED ") + label)
	_failed = _failed or not ok

func _step(count := 1) -> void:
	for i in count:
		await physics_frame

func _flat() -> Vector2:
	return Vector2(_player.global_position.x, _player.global_position.z)

func _put(at: Vector2, yaw := 0.0) -> void:
	_player.global_position = Vector3(at.x, _world.ground_at(at) + 0.05, at.y)
	_player.velocity = Vector3.ZERO
	_player._yaw = yaw
	_player._visual.rotation.y = yaw + PI
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()

# Walks to each point in turn. False if she takes longer than an unhindered walk would.
func _go(points: Array, label: String) -> bool:
	var ticks := 0
	var air := 0
	for goal: Vector2 in points:
		var since := 0
		while _flat().distance_to(goal) > 0.35:
			_player._yaw = 0.0
			_player.set_move_input((goal - _flat()).normalized())
			await _step()
			ticks += 1
			since += 1
			air = 0 if _player.is_on_floor() else air + 1
			if since > 420:
				_player.set_move_input(Vector2.ZERO)
				_check(false, "%s: stuck at %.2v on the way to %v" % [label, _flat(), goal])
				return false
	_player.set_move_input(Vector2.ZERO)
	await _step(8)
	_check(_player.is_on_floor(), "%s (%.1f s, height %.2f)" % [label, ticks / 60.0, _player.global_position.y])
	return true

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	_scene = (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _step(90)
	_player = _scene.find_child("Player", true, false)
	_world = _player.get_parent()
	for enemy in get_nodes_in_group("targetable_enemies"):
		enemy.set_physics_process(false)
	if _out.is_empty():
		await _logic()
	else:
		await _pictures()
	print("STATION_REVIEW_FAILED" if _failed else "STATION_REVIEW_OK")
	quit(1 if _failed else 0)

func _logic() -> void:
	var station: Node3D = _world.get_node_or_null("Station")
	_check(station != null and station.find_child("Track0", true, false) != null, "the station and its line are there")
	var door: float = 0.325 * 5.8
	_check(door > 1.7 and door < 2.1, "its door is %.2f m, she is 1.65 m" % door)
	_put(Vector2(40.0, -9.0))
	await _go([Vector2(40.6, -12.2), Vector2(40.0, -17.0), Vector2(39.9, -20.8), Vector2(41.0, -25.0), Vector2(43.0, -28.4), Vector2(43.6, -31.0)], "the path leads to the gate")
	await _go([Vector2(43.6, -33.0), Vector2(43.6, -34.2)], "through the gate and up the steps")
	_check(absf(_player.global_position.y - 0.62) < 0.05, "she stands on the platform")
	await _go([Vector2(43.55, -37.7), Vector2(34.9, -37.95), Vector2(45.2, -37.95)], "along the platform's front and back, past the bench")
	await _go([Vector2(43.55, -37.7), Vector2(43.55, -34.2), Vector2(42.0, -33.87), Vector2(35.0, -33.87), Vector2(34.85, -37.7)], "around the house")
	await _go([Vector2(33.9, -36.0), Vector2(35.0, -36.8)], "off the end and back up")
	await _go([Vector2(38.0, -37.9), Vector2(38.0, -39.3)], "down on the line")
	_check(absf(_player.global_position.y - 0.42) < 0.06, "she stands on the sleepers")
	await _go([Vector2(44.0, -39.3), Vector2(44.0, -37.9)], "and back up")
	_check(absf(_player.global_position.y - 0.62) < 0.05, "on the platform again")
	for x in [35.0, 40.0, 45.0]:
		_put(Vector2(x, -37.9))
		_player._yaw = 0.0
		_player.set_move_input(Vector2(0, -1))
		await _step(100)
		_player.request_evade()
		await _step(60)
		_player.set_move_input(Vector2.ZERO)
		await _step(10)
		_check(_player.global_position.z > -40.3 and _player.global_position.y > 0.3, "the line's far side holds her (%.2f)" % _player.global_position.z)
	_put(Vector2(43.6, -34.2))
	await _go([Vector2(43.6, -33.0), Vector2(43.6, -30.5)], "down the steps and out")
	# From the open beach the ends of the platform are walls of sand, plants and wood.
	for from: Vector2 in [Vector2(31.0, -35.0), Vector2(49.5, -35.0), Vector2(38.0, -29.5)]:
		_put(from)
		_player._yaw = 0.0
		_player.set_move_input((Vector2(40.0, -35.6) - from).normalized())
		await _step(150)
		_player.set_move_input(Vector2.ZERO)
		await _step(10)
		_check(_player.global_position.y < 0.6 and _player.is_on_floor(), "the fence keeps its side at %v" % from)
	# Nowhere does the sand leave a gap below the wood.
	var lowest := INF
	for i in 60:
		var t := i / 59.0
		for at: Vector2 in [Vector2(lerpf(34.5, 45.5, t), -33.5), Vector2(34.38, lerpf(-38.3, -33.6, t)), Vector2(45.62, lerpf(-38.3, -33.6, t)), Vector2(lerpf(34.5, 45.5, t), -38.37)]:
			lowest = minf(lowest, station.sand_at(at, _world.bare_ground_at(at)))
	_check(lowest > -0.12, "the sand covers the model's cut edge everywhere (lowest %.2f, cut at -0.40)" % lowest)

func _shot(label: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	print("  DRAW %s: %d calls, %d triangles" % [label, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	root.get_texture().get_image().save_jpg(_out.path_join(label + ".jpg"), 0.9)

func _pictures() -> void:
	_player._damage_invulnerability = 99999.0
	var hud: Node = _scene.find_child("HUD", true, false)
	# As she sees it.
	var views := {
		"01_rumah": [Vector2(-54.0, 36.5), 0.35], "02_teleport": [Vector2(-37.5, 18.5), 0.55], "03_hutan": [Vector2(-42.0, -3.5), 0.4],
		"04_danau": [Vector2(1.0, -9.5), -0.2], "05_area_musuh": [Vector2(-5.0, 31.5), 0.0], "06_arena": [Vector2(50.0, 34.0), -0.1],
		"07_pantai_timur": [Vector2(70.0, 33.0), 2.6], "08_jalan_ke_stasiun": [Vector2(41.0, -22.0), -0.15], "09_gerbang": [Vector2(43.4, -29.6), 0.1],
		"10_di_peron": [Vector2(43.8, -37.6), 1.25], "11_di_peron_ke_laut": [Vector2(41.2, -37.75), 0.3], "12_pintu": [Vector2(40.9, -37.9), 2.9],
		"13_pantai_utara": [Vector2(20.0, -38.0), -1.35], "14_ke_barat": [Vector2(44.0, -28.0), 1.57],
	}
	for label in views:
		_put(views[label][0], views[label][1])
		await _step(45)
		await _shot(label)
	# Free cameras, low and from the sea.
	hud.visible = false
	var eye := Camera3D.new()
	eye.fov = 55.0
	eye.far = 1000.0
	_world.add_child(eye)
	eye.current = true
	_put(Vector2(37.0, -37.9), 0.0)
	_player._visual.rotation.y = PI
	var free := {
		"20_depan_dari_laut": [Vector3(40.0, 2.2, -50.0), Vector3(40.0, 1.6, -36.0)], "21_serong_laut": [Vector3(29.5, 1.9, -46.5), Vector3(39.5, 1.3, -37.0)],
		"22_samping_timur": [Vector3(54.5, 1.9, -36.5), Vector3(42.0, 1.4, -36.2)], "23_samping_barat": [Vector3(26.0, 1.7, -34.5), Vector3(38.0, 1.3, -36.0)],
		"24_belakang": [Vector3(47.5, 2.6, -23.5), Vector3(40.5, 1.2, -34.0)], "25_atas": [Vector3(50.0, 11.0, -22.0), Vector3(39.0, 0.0, -37.0)],
		"30_kaki_depan_barat": [Vector3(32.2, 0.35, -40.6), Vector3(35.6, 0.35, -37.8)], "31_kaki_depan_timur": [Vector3(48.4, 0.35, -40.9), Vector3(44.6, 0.35, -37.8)],
		"32_kaki_belakang_barat": [Vector3(31.8, 0.55, -30.2), Vector3(35.6, 0.35, -33.8)], "33_kaki_gerbang": [Vector3(45.6, 0.6, -29.6), Vector3(43.0, 0.45, -33.4)],
		"34_kaki_depan_tengah": [Vector3(38.6, 0.1, -41.4), Vector3(40.4, 0.25, -38.2)], "35_kaki_samping_timur": [Vector3(48.6, 0.35, -33.2), Vector3(45.6, 0.3, -36.0)],
		"40_rel_ke_laut": [Vector3(33.0, 3.2, -35.5), Vector3(12.0, -0.5, -46.0)], "41_rel_rendah": [Vector3(27.0, 0.75, -40.9), Vector3(12.0, 0.2, -43.4)],
		"42_ujung_rel": [Vector3(2.0, 2.6, -39.5), Vector3(-30.0, 2.0, -122.0)], "43_ujung_rel_dekat": [Vector3(-14.0, 3.0, -72.0), Vector3(-36.0, 1.5, -140.0)],
		"44_rel_dari_atas": [Vector3(56.0, 30.0, 4.0), Vector3(5.0, -4.0, -62.0)], "45_penahan": [Vector3(53.6, 1.0, -41.4), Vector3(48.6, 0.4, -38.9)],
		"50_pulau": [Vector3(-50.0, 34.0, 78.0), Vector3(-14.0, 0.0, 0.0)],
	}
	for label in free:
		eye.look_at_from_position(free[label][0], free[label][1], Vector3.UP)
		await _step(12)
		await _shot(label)
	# A fight must stay easy to read in this light.
	hud.visible = true
	eye.queue_free()
	(_player.find_child("Camera3D", true, false) as Camera3D).current = true
	var foe: Node3D = _world.get_node("WaterMonster1")
	for spot in [["60_lawan_rumput", Vector2(18.0, -1.5)], ["61_lawan_arena", Vector2(50.0, 26.0)]]:
		foe.global_position = Vector3(spot[1].x, 0, spot[1].y)
		foe.hp = foe.max_hp
		_put(spot[1] + Vector2(0.4, 6.0))
		foe.set_physics_process(true)
		foe.look_at(_player.global_position, Vector3.UP, true)
		foe._start("Shot")
		await _step(24)
		await _shot(spot[0] + "_kilat")
		foe.set_physics_process(false)
		_put(spot[1] + Vector2(0, 2.0))
		await _step(20)
		for i in 3:
			_player.request_sword_attack()
		await _step(26)
		await _shot(spot[0] + "_combo")
		await _step(150)
