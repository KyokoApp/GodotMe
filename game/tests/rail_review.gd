extends SceneTree
## The train and the far island: the loop's line, both platforms, a ride out and
## a ride home from the inside, a walk through the far valley, and home by the
## small map from there and out of the moving train. With an output directory it
## photographs all of it.
var _player: CharacterBody3D
var _world: Node3D
var _scene: Node
var _train: Node3D
var _line: RefCounted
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

func _put(at: Vector2, yaw := 0.0, pitch := -0.22) -> void:
	_player.global_position = Vector3(at.x, _world.ground_at(at) + 0.05, at.y)
	_player.velocity = Vector3.ZERO
	_player._yaw = yaw
	_player._pitch = pitch
	_player._visual.rotation.y = yaw + PI
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()

func _go(points: Array, label: String) -> bool:
	var ticks := 0
	for goal: Vector2 in points:
		var since := 0
		while _flat().distance_to(goal) > 0.35:
			_player._yaw = 0.0
			_player.set_move_input((goal - _flat()).normalized())
			await _step()
			ticks += 1
			since += 1
			if since > 900:
				_player.set_move_input(Vector2.ZERO)
				_check(false, "%s: stuck at %.2v on the way to %v" % [label, _flat(), goal])
				return false
	_player.set_move_input(Vector2.ZERO)
	await _step(8)
	_check(_player.is_on_floor(), "%s (%.1f s, height %.2f)" % [label, ticks / 60.0, _player.global_position.y])
	return true

## Onto the platform in front of the open door, then walking in herself.
func _board_by_walking() -> void:
	var spot: Vector3 = _train.platform_spot()
	var coach: Node3D = (_train.get("_cars") as Dictionary)["Coach"]
	var out := Vector2(spot.x - coach.global_position.x, spot.z - coach.global_position.z).normalized()
	_put(Vector2(spot.x + out.x * 1.6, spot.z + out.y * 1.6))
	await _step(10)
	var target3: Vector3 = coach.global_transform * Vector3(0.0, 0.6, 0.9)
	var target := Vector2(target3.x, target3.z)
	for i in range(600):
		_player._yaw = 0.0
		_player.set_move_input((target - _flat()).normalized() * 0.7)
		await _step()
		if _train.walker != null:
			break
	_player.set_move_input(Vector2.ZERO)
	await _step(8)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	_scene = (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _step(90)
	_player = _scene.find_child("Player", true, false)
	_world = _player.get_parent()
	_train = _world.railway.train
	_line = _world.railway.line
	for enemy in get_nodes_in_group("targetable_enemies"):
		enemy.set_physics_process(false)
	if _out.is_empty():
		await _logic()
	else:
		await _pictures()
	print("RAIL_REVIEW_FAILED" if _failed else "RAIL_REVIEW_OK")
	quit(1 if _failed else 0)

# Waits until the train stands with open doors. Returns the seconds it took.
func _until_open(limit := 100.0) -> float:
	var ticks := 0
	while _train.state != _train.OPEN and ticks < limit * 60.0:
		await _step()
		ticks += 1
	_check(_train.state == _train.OPEN, "the doors open after %.1f s" % (ticks / 60.0))
	return ticks / 60.0

func _playing(sound: String) -> bool:
	return (_train.get_node("Sound_" + sound) as AudioStreamPlayer).playing

# Follows one ride and checks what it sounds and moves like.
func _ride(call_sound: String, other: String, label: String) -> void:
	_check(_train.state == _train.SHUT and _playing("door_close"), "%s: the doors shut first" % label)
	# Without a screen the ride runs faster than its sounds: silence the last ones.
	for sound: String in ["whistle", "bell", "door_open", "brakes"]:
		(_train.get_node("Sound_" + sound) as AudioStreamPlayer).stop()
	var heard := {}
	var top := 0.0
	var before: float = _train.speed
	var jolt := 0.0
	var together := 0
	var quiet := 0
	var wall := 0.0
	var ticks := 0
	while _train.state != _train.OPEN and ticks < 7000:
		await _step()
		ticks += 1
		for sound: String in ["rails", "wind", "brakes", "whistle", "bell", "door_open"]:
			if _playing(sound) and not heard.has(sound):
				heard[sound] = ticks / 60.0
		top = maxf(top, _train.speed)
		jolt = maxf(jolt, absf(_train.speed - before) * 60.0)
		before = _train.speed
		if _train.speed > 1.0 and not _playing("rails"):
			quiet += 1
		if _playing("brakes") and _playing("door_open") and _train.speed > 0.3:
			together += 1
		var inside: Vector3 = (_train._cars.Coach as Node3D).to_local(_train.eye.global_position)
		wall = maxf(wall, absf(inside.x))
	print("  RIDE %s: %.1f s from the doors shutting to the doors open, %.1f s rolling, top %.1f m/s, strongest pull %.2f m/s2, heard %s" % [label, ticks / 60.0, _train.ride_time, top, jolt, heard])
	_check(_train.state == _train.OPEN, "%s arrives" % label)
	_check(heard.has(call_sound) and not heard.has(other), "%s: only the %s calls" % [label, call_sound])
	_check(heard.has("rails") and heard.has("wind") and heard.has("brakes") and heard.has("door_open"), "%s: rails, wind, brakes and doors are heard" % label)
	if heard.has("brakes") and heard.has("door_open") and heard.has(call_sound):
		_check(heard[call_sound] < heard.rails and heard.rails < heard.brakes and heard.brakes < heard.door_open, "%s: in that order" % label)
	_check(quiet == 0 and together == 0, "%s: never silent, never all at once (%d, %d)" % [label, quiet, together])
	_check(jolt < 2.4, "%s: it speeds up and slows down gently" % label)
	_check(wall < 0.6, "%s: her eyes stay inside the wagon" % label)

func _logic() -> void:
	_check(_train != null, "the train is there")
	# The line: closed, smooth, over the sea or a beach, clear of the land.
	var closed: float = _line.at(0.01).distance_to(_line.at(_line.length - 0.01))
	_check(closed < 0.1, "the loop closes (%.3f m) after %.0f m; the far platform is at %.0f m" % [closed, _line.length, _line.far_stop])
	var sharpest := 0.0
	var deepest := INF
	for i in int(_line.length):
		sharpest = maxf(sharpest, absf(angle_difference(_line.turn(i), _line.turn(i + 1.0))))
		deepest = minf(deepest, _world.shore_distance(_line.at(i)))
	_check(1.0 / sharpest > 20.0, "its tightest bend has a radius of %.0f m" % (1.0 / sharpest))
	_check(deepest > -2.2, "it never crosses the land (%.1f m)" % deepest)
	_check(_line.at(0.0).distance_to(Vector2(43.6, -39.45)) < 0.05 and _line.at(_line.far_stop).distance_to(Vector2(-26.0, -303.6)) < 0.1, "both stops are at their platform's gate (%.2v)" % _line.at(_line.far_stop))
	for enemy in get_nodes_in_group("targetable_enemies"):
		enemy.set_physics_process(true)
	# Boarding.
	_put(Vector2(38.0, -30.0))
	await _step(20)
	_check(_train.offers().is_empty(), "nothing to board from the beach")
	await _go([Vector2(43.6, -31.0), Vector2(43.6, -34.0), Vector2(43.6, -37.2)], "to the open door")
	_player.set_move_input(Vector2(0, -1))
	await _step(150)
	_player.set_move_input(Vector2.ZERO)
	_check(_train.walker == _player and _player.global_position.y > 0.1, "she walks through the open door and does not fall under the train (%.2v, %.2f)" % [_flat(), _player.global_position.y])
	_check(_train.offers().size() == 3, "JALAN, DUDUK and KELUAR are offered once she is inside")
	var before: float = _player.health
	_train._walk_sit()
	await _step(20)
	_check(_player.ride == _train and _train.eye.current and _player._visual.visible and _train.seated and _player._zhao.pose_mode == "sit", "she can sit down inside the train")
	_train.stand_up()
	await _step(20)
	_check(not _train.seated and _player._zhao.pose_mode == "none" and _player.ride == null and _train.walker == _player, "she stands back up on her own feet inside the train")
	_train._walk_drive()
	_player.request_evade()
	await _ride("whistle", "bell", "out")
	_check(_player.health == before, "nothing hurts her on the way")
	_check(_train.offers().size() == 3, "DUDUK, BERDIRI and TURUN are offered when stopped at far platform")
	_train.get_off()
	await _step(30)
	_check(_player.ride == null and _player._visual.visible and _player.global_position.y > 0.55 and _player.is_on_floor(), "she stands on the far platform (%.2v, %.2f)" % [_flat(), _player.global_position.y])
	await _step(40)
	var a: Vector2 = _world.far.at
	await _go([Vector2(-20.0, -303.6), Vector2(-18.0, -303.6), Vector2(-13.0, -303.4), a + Vector2(-69, -1), a + Vector2(-60, 4.5), a + Vector2(-50, 7), a + Vector2(-40, 5), a + Vector2(-31, -1), a + Vector2(-22, -7.5), a + Vector2(-13, -10), a + Vector2(-6.5, -9)], "down the steps and through the valley")
	# The mountain, the sea and the ground hold her.
	for i in 16:
		var way := Vector2.from_angle(TAU * i / 16.0)
		_put(a + Vector2(-50, 0))
		_player.global_position = Vector3(a.x + way.x * 80.0, 2.0, a.y + way.y * 45.0)
		_player.set_move_input(way)
		await _step(100)
		_player.set_move_input(Vector2.ZERO)
		var sea: float = _world.shore_distance(_flat())
		_check(sea < 0.75 and _player.global_position.y > -1.2 and _player.global_position.y < 2.5, "the far beach holds her in direction %d (%.2f m, height %.2f)" % [i, sea, _player.global_position.y])
	_put(a + Vector2(-4, -8))
	_player.set_move_input(Vector2(1, 0.1).normalized())
	await _step(240)
	_player.set_move_input(Vector2.ZERO)
	var foot: float = (_flat() - _world.far._peak).length() - _world.far._rim_at(_flat() - _world.far._peak)
	_check(foot > 0.2 and foot < 6.0 and _player.global_position.y < 2.0, "the foot of the mountain stops her (%.2f m before it, height %.2f)" % [foot, _player.global_position.y])
	# Home by the small map; the train follows her.
	_check(_player.return_home(), "the small map takes her home from the far island")
	await _step(5)
	_check(_player.global_position.distance_to(_player.home) < 0.6, "she is at the diamond")
	_check(_train.state == _train.RUNNING and not _train.at_far, "the empty train comes to fetch her")
	await _until_open(40.0)
	# Out again from the first platform, then home by train on the eastern line.
	_put(Vector2(43.6, -37.3))
	_player.global_position.y = 0.7
	await _step(10)
	await _board_by_walking()
	_train._walk_drive()
	await _step(2)
	await _ride("whistle", "bell", "out2")
	_train.get_off()
	await _step(40)
	_check(_player.ride == null and _flat().distance_to(Vector2(-23.85, -303.6)) < 1.5, "she arrives back at the far platform (%.2v)" % _flat())
	# Now home by train on the eastern line from the far platform.
	await _board_by_walking()
	_train._walk_drive()
	await _step(2)
	await _ride("bell", "whistle", "home")
	_train.get_off()
	await _step(40)
	_check(_player.ride == null and _flat().distance_to(Vector2(43.6, -37.3)) < 0.4, "she is back on the first platform (%.2v)" % _flat())
	# Home by the small map in the middle of the sea.
	await _until_open(40.0)
	await _board_by_walking()
	_train._walk_drive()
	await _step(1000)
	_check(_player.ride == _train and _train.speed > 5.0, "under way once more")
	_check(_player.return_home(), "the small map takes her out of the moving train")
	await _step(10)
	_check(_player.global_position.distance_to(_player.home) < 0.6 and _player._visual.visible and (_player._pivot.get_node("SpringArm/Camera3D") as Camera3D).current, "she is at the diamond with her own camera")
	_player.set_move_input(Vector2(1, 0))
	await _step(40)
	_player.set_move_input(Vector2.ZERO)
	_check(_player.global_position.distance_to(_player.home) > 1.0, "she walks again")

func _shot(label: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	print("  DRAW %s: %d calls, %d triangles" % [label, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	root.get_texture().get_image().save_jpg(_out.path_join(label + ".jpg"), 0.9)

func _drawn() -> Vector2i:
	for i in 2:
		await RenderingServer.frame_post_draw
	return Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))

# The train set to a moment of its run, as if it had come there by itself.
func _during(far: bool, share: float) -> void:
	_train.at_far = not far
	if far:
		_train._start_run(0.0, _line.far_stop, _train.OUT)
	else:
		_train._start_run(_line.far_stop, _line.length, _train.HOME)
	_train.at_far = far
	_train.door = 0.0
	_train._clock = _train.ride_time * share

func _pictures() -> void:
	_player._damage_invulnerability = 99999.0
	var a: Vector2 = _world.far.at
	_put(Vector2(41.4, -36.9), 0.9)
	await _step(45)
	await _shot("01_kereta_di_peron_awal")
	_put(Vector2(43.6, -34.6), 0.35)
	await _step(45)
	await _shot("02_pintu_terbuka")
	_put(Vector2(43.6, -37.3))
	_player.global_position.y = 0.7
	await _step(10)
	await _board_by_walking()
	await _step(30)
	await _shot("03_di_dalam_gerbong")
	_train._walk_sit()
	await _step(45)
	await _shot("03b_di_dalam_gerbong_duduk")
	_train.set("seated", false)
	_train._mount_rider_visual(false)
	await _step(20)
	for look: Array in [["04_dalam_ke_depan", Vector2(0.0, -0.08)], ["05_dalam_ke_belakang", Vector2(PI, -0.05)], ["05b_dalam_kiri", Vector2(2.0, -0.10)]]:
		_train._look = look[1]
		_train._aim()
		await _step(3)
		await _shot(look[0])
	_train._look = Vector2.ZERO
	_train._aim()
	for part: Array in [["06_jendela_atas_air", true, 0.40], ["07_jendela_pulau_awal_menjauh", true, 0.52], ["08_jendela_mendekati_pulau_jauh", true, 0.74], ["09_jendela_gunung_utara", false, 0.30], ["10_jendela_gunung_timur", false, 0.56], ["11_jendela_pulang", false, 0.80]]:
		_during(part[1], part[2])
		if String(part[0]).begins_with("07"):
			_train._look = Vector2(-2.3, -0.10)
			_train._aim()
		await _step(20)
		await _shot(part[0])
		_train._look = Vector2.ZERO
		_train._aim()
	# From outside, over the water.
	var camera := Camera3D.new()
	camera.fov = 45.0
	camera.near = 0.05
	camera.far = 460.0
	_world.add_child(camera)
	for part: Array in [["12_riak_di_samping_kereta", true, 0.45, Vector3(9.0, 3.4, -13.0), Vector3(1.0, 0.0, 4.0)], ["13_kereta_dari_depan", true, 0.40, Vector3(8.0, 2.2, -32.0), Vector3(0.0, 1.2, -9.0)], ["14_buih_dekat", true, 0.55, Vector3(5.5, 1.3, 4.0), Vector3(1.0, -0.3, -4.0)], ["15_pulang_jalur_timur", false, 0.60, Vector3(-24.0, 9.0, -30.0), Vector3(0.0, 1.0, 2.0)], ["16_dari_atas", true, 0.45, Vector3(24.0, 30.0, 10.0), Vector3(0.0, 0.0, 0.0)]]:
		_during(part[1], part[2])
		camera.make_current()
		for i in 12:
			await _step()
			var coach: Transform3D = _line.frame(_train.s, 0.0)
			camera.look_at_from_position(coach * (part[3] as Vector3), coach * (part[4] as Vector3))
		await _shot(part[0])
	_train.let_go(_player.home)
	# The far island on foot.
	_train.at_far = true
	_train.state = _train.OPEN
	_train.s = _line.far_stop
	_train.door = 1.0
	_train.speed = 0.0
	for view: Array in [["20_stasiun_pulau_jauh", Vector2(-13.5, -298.0), 1.2], ["21_peron_jauh", Vector2(-23.2, -300.2), 0.3], ["22_gunung_dari_stasiun", Vector2(-19.6, -303.6), -1.57], ["23_lembah", a + Vector2(-50, 7), -1.45], ["24_lembah_ke_barat", a + Vector2(-12, -9), 1.6], ["25_kaki_gunung", a + Vector2(2.0, -8.0), -1.5], ["26_kaki_gunung_selatan", a + Vector2(12, 34), -0.9], ["27_pantai_selatan", a + Vector2(-26, 46), 3.1], ["28_pantai_utara", a + Vector2(-20, -49), -1.3], ["29_hutan", a + Vector2(-44, -24), 0.9]]:
		_put(view[1], view[2])
		if String(view[0]).begins_with("21") or String(view[0]).begins_with("22"):
			_player.global_position.y = 0.7
		await _step(45)
		await _shot(view[0])
	# Free cameras.
	for free: Array in [["30_pulau_jauh_dari_udara", Vector3(-75, 48, -120), Vector3(50, 0, -192)], ["31_stasiun_jauh_dari_laut", Vector3(-46, 5, -178), Vector3(-20, 2, -192)], ["32_kaki_gunung_dekat", Vector3(a.x + 4, 1.3, a.y - 8), Vector3(a.x + 20, 2.6, a.y - 9)], ["33_gunung_dari_laut_timur", Vector3(178, 7, -170), Vector3(100, 14, -192)]]:
		camera.make_current()
		camera.look_at_from_position(free[1], free[2])
		await _step(10)
		await _shot(free[0])
	# The first island, with the other one in the haze.
	_put(Vector2(20.0, -38.0), -0.3, -0.05)
	(_player._pivot.get_node("SpringArm/Camera3D") as Camera3D).make_current()
	await _step(45)
	await _shot("34_pulau_jauh_dari_pantai_utara")
	_put(Vector2(43.8, -37.2), 1.25)
	_player.global_position.y = 0.7
	await _step(30)
	await _shot("35_kereta_menjemput")
	_put(Vector2(-37.5, 18.5), 0.0)
	await _step(45)
	await _shot("36_dari_titik_pulang")
	_put(Vector2(66.0, -38.0), 1.4)
	_during(false, 0.93)
	await _step(60)
	await _shot("37_datang_dari_timur")
	# What the crossing and the other island cost where she fights and walks.
	for view: Array in [["hutan_danau", Vector3(-19, 1.996, 1.185), 0.0], ["area_musuh", Vector3(-5, 2.196, 35.67), 0.0], ["rumah_ke_jalan", Vector3(-54.34, 1.997, 32.25), -0.873]]:
		camera.make_current()
		camera.fov = 70.0
		camera.global_transform = Transform3D(Basis.from_euler(Vector3(-0.2, view[2], 0)), view[1])
		await _step(12)
		var whole := await _drawn()
		print("  COST %s all %d calls %d triangles" % [view[0], whole.x, whole.y])
		var groups := {}
		for part: Node in _world.far.get_children() + _world.railway.get_children() + [_world.station]:
			if part is Node3D and (part as Node3D).visible:
				var label := String(part.name).rstrip("0123456789")
				if not groups.has(label):
					groups[label] = []
				groups[label].append(part)
		for label: String in groups:
			for part: Node3D in groups[label]:
				part.visible = false
			var less := whole - await _drawn()
			if less.x > 0:
				print("  COST %s %s %d calls %d triangles" % [view[0], label, less.x, less.y])
			for part: Node3D in groups[label]:
				part.visible = true
