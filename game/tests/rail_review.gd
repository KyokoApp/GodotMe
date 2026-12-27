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
	var coach: Node3D = (_train.get("_cars") as Dictionary)["Coach"]
	var spot: Vector3 = _train.platform_spot()
	_put(Vector2(spot.x, spot.z))
	await _step(10)
	var target3: Vector3 = coach.global_transform * Vector3(0.0, 0.6, 0.0)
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
	while _train.state != _train.OPEN and ticks < 13000:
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
	_check(closed < 0.1, "the loop closes (%.3f m) after %.0f m; cliff at %.0f m, far at %.0f m" % [closed, _line.length, _line.cliff_stop, _line.far_stop])
	var sharpest := 0.0
	var ashore := 0
	for i in int(_line.length):
		sharpest = maxf(sharpest, absf(angle_difference(_line.turn(i), _line.turn(i + 1.0))))
		var p: Vector2 = _line.at(float(i))
		var shaped: bool = Rect2(-78.0, -766.0, 44.0, 34.0).has_point(p) or absf(float(i) - _line.cliff_stop) <= 12.0 or (float(i) > _line.tunnel_a - 16.0 and float(i) < _line.tunnel_a) or (float(i) > _line.tunnel_b and float(i) < _line.tunnel_b + 16.0)
		if _world.shore_distance(p) < -2.2 and not _line.in_tunnel(i) and not shaped:
			ashore += 1
	_check(1.0 / sharpest > 17.0, "its tightest bend has a radius of %.0f m" % (1.0 / sharpest))
	_check(ashore == 0, "it never crosses the land outside the tunnel, its mouth cuttings and the cliff station pad (%d places)" % ashore)
	_check(_line.at(0.0).distance_to(Vector2(43.6, -39.45)) < 0.05 and _line.at(_line.cliff_stop).distance_to(Vector2(-60.0, -744.0)) < 0.4 and _line.at(_line.far_stop).distance_to(Vector2(156.4, -430.0)) < 0.4, "all three stops are at their platform's gate")
	# The bore is carved out of the heightfield, so the hill's cover is read
	# beside it: the land ten metres to either side stands over the tube.
	var thin := 0
	var s_cov: float = _line.tunnel_a + 10.0
	while s_cov < _line.tunnel_b - 10.0:
		var dir: Vector2 = _line.ahead(s_cov)
		var side := Vector2(-dir.y, dir.x)
		var cover: float = maxf(_world.ground_at(_line.at(s_cov) + side * 10.0), _world.ground_at(_line.at(s_cov) - side * 10.0))
		if cover < _line.height_at(s_cov) + 4.0:
			thin += 1
		s_cov += 20.0
	_check(thin == 0, "the hill stands over the tunnel the whole way (%d thin places)" % thin)
	# And the cap bridges the carved bore: straight down above the line, the
	# first thing met is the cap, well above the tube's crown.
	var space := _world.get_world_3d().direct_space_state
	var open_places := 0
	var s_cap: float = _line.tunnel_a + 30.0
	while s_cap < _line.tunnel_b - 30.0:
		var top: Vector2 = _line.at(s_cap)
		var ty2: float = _line.height_at(s_cap)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(top.x, ty2 + 12.0, top.y), Vector3(top.x, ty2 - 2.0, top.y))
		var hit: Dictionary = space.intersect_ray(ray)
		var hy := -INF
		if not hit.is_empty():
			hy = (hit.position as Vector3).y
		if hy < ty2 + 5.4:
			open_places += 1
		s_cap += 40.0
	_check(open_places == 0, "the cap covers the bore the whole way (%d open places)" % open_places)
	# Every island's grass plants its roots on the sampled ground heights, so
	# no patch hovers over a slope: the packed texture must match the land.
	for pair: Array in [[_world.get_node("Grass"), _world], [_world.far.get_node("FarGrass"), _world.far], [_world.cliff.get_node("CliffGrass"), _world.cliff]]:
		var g: Node = pair[0]
		var tex: ImageTexture = g.get("_height_tex")
		_check(tex != null, "the %s grass knows the ground under its blades" % g.name)
		if tex != null:
			var img := tex.get_image()
			var origin: Vector2 = g.get("_height_origin")
			var size: Vector2 = g.get("_height_size")
			var span: Vector2 = g.get("_height_range")
			var px := img.get_pixelv(img.get_size() / 2)
			var code := int(round(px.r * 255.0)) * 256 + int(round(px.g * 255.0))
			var decoded := lerpf(span.x, span.y, float(code) / 65535.0)
			var tp: Vector2 = origin + (Vector2(img.get_size() / 2) + Vector2.ONE * 0.5) / Vector2(img.get_size()) * size
			var want: float = pair[1].ground_at(tp)
			_check(absf(decoded - want) < 0.06, "the %s grass height at its middle matches the land (%.2f vs %.2f)" % [g.name, decoded, want])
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
	if not _train.seated:
		_train._walk_sit()
		await _step(20)
	_check(_player.ride == _train and _train.eye.current and _player._visual.visible and _train.seated and _player._zhao.pose_mode == "sit", "she can sit down inside the train (ride %s, eye %s, vis %s, seated %s, pose %s, busy %s)" % [_player.ride == _train, _train.eye.current, _player._visual.visible, _train.seated, _player._zhao.pose_mode, _train._busy])
	_train.stand_up()
	await _step(20)
	_check(not _train.seated and _player._zhao.pose_mode == "none" and _player.ride == null and _train.walker == _player, "she stands back up on her own feet inside the train")
	_train._walk_drive()
	_player.request_evade()
	await _ride("whistle", "bell", "out")
	_check(_player.health == before, "nothing hurts her on the way")
	_check(_train.offers().size() == 3, "DUDUK, BERDIRI and TURUN are offered when stopped at the cliff platform")
	_train.get_off()
	await _step(30)
	_check(_player.ride == null and _flat().distance_to(Vector2(-60.0, -746.2)) < 1.6 and _player.global_position.y > 8.9 and _player.is_on_floor(), "she stands on the cliff platform (%.2v, %.2f)" % [_flat(), _player.global_position.y])
	await _step(40)
	var a: Vector2 = _world.far.at
	# A walk on the cliff plateau to the south viewpoint.
	_put(Vector2(-52.0, -748.0))
	await _go([Vector2(-56.0, -751.0), Vector2(-60.0, -751.3), Vector2(-60.2, -754.5), Vector2(-68.0, -760.0), Vector2(-76.0, -768.0), Vector2(-78.0, -772.0)], "across the cliff station's pad to the viewpoint")
	# The peaks' foot holds her on the cliff island too.
	_put(_world.cliff._peak + Vector2(0.0, 70.0))
	_player.set_move_input(Vector2(0, -1))
	await _step(240)
	_player.set_move_input(Vector2.ZERO)
	var cfoot: float = (_flat() - _world.cliff._peak).length() - _world.cliff._rim_at(_flat() - _world.cliff._peak)
	_check(cfoot > 0.2 and cfoot < 6.0 and _player.global_position.y < 17.0, "the foot of the cliff peaks stops her (%.2f m before it, height %.2f)" % [cfoot, _player.global_position.y])
	# Home by the small map from the cliff island; the train follows her.
	_check(_player.return_home(), "the small map takes her home from the cliff island")
	await _step(5)
	_check(_player.global_position.distance_to(_player.home) < 0.6, "she is at the diamond")
	_check(_train.state == _train.RUNNING and _train.stop_index == 0, "the empty train comes to fetch her")
	await _until_open(40.0)
	# Out again from the first platform, through the tunnel to the cliff.
	_put(Vector2(43.6, -37.3))
	_player.global_position.y = 0.7
	await _step(10)
	await _board_by_walking()
	_train._walk_drive()
	await _step(2)
	await _ride("whistle", "bell", "out2")
	_train.get_off()
	await _step(40)
	_check(_player.ride == null and _flat().distance_to(Vector2(-60.0, -746.2)) < 1.6, "she arrives back at the cliff platform (%.2v)" % _flat())
	# On foot into the tunnel: down the cutting, through the portal mouth and
	# along the gravel bed under the hill, on her own feet the whole way.
	_put(_line.at(_line.tunnel_b + 18.0))
	await _step(20)
	var tw: Array = []
	var sw: float = _line.tunnel_b + 18.0
	while sw > _line.tunnel_b - 36.0:
		tw.append(_line.at(sw))
		sw -= 6.0
	tw.append(_line.at(_line.tunnel_b - 36.0))
	await _go(tw, "into the tunnel on foot, along the gravel bed")
	var s_end: float = _line.tunnel_b - 36.0
	_check(_flat().distance_to(_line.at(s_end)) < 1.6 and absf(_player.global_position.y - _line.height_at(s_end)) < 1.1 and _player.is_on_floor(), "she stands on the tunnel bed well inside (%.2v, %.2f vs track %.2f)" % [_flat(), _player.global_position.y, _line.height_at(s_end)])
	# Down from the cliff station to the far island.
	await _board_by_walking()
	_train._walk_drive()
	await _step(2)
	await _ride("bell", "whistle", "tofar")
	_train.get_off()
	await _step(40)
	_check(_player.ride == null and _flat().distance_to(Vector2(158.5, -430.0)) < 1.6 and _player.global_position.y > 0.55, "she stands on the far platform (%.2v, %.2f)" % [_flat(), _player.global_position.y])
	await _step(40)
	await _go([Vector2(163.0, -430.0), Vector2(168.0, -428.0), a + Vector2(-69, -1), a + Vector2(-60, 4.5), a + Vector2(-50, 7), a + Vector2(-40, 5), a + Vector2(-31, -1), a + Vector2(-22, -7.5), a + Vector2(-13, -10), a + Vector2(-6.5, -9)], "down the steps and through the valley")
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
	# Home by train from the far platform, around the far island and down the sea snake.
	await _board_by_walking()
	_train._walk_drive()
	await _step(2)
	await _ride("bell", "whistle", "home")
	_train.get_off()
	await _step(40)
	_check(_player.ride == null and _flat().distance_to(Vector2(43.6, -37.3)) < 0.4, "she is back on the first platform (%.2v)" % _flat())
	# She got off clean, not wedged: a walk along the platform front, past
	# the bench and its corner against the house wall.
	await _go([Vector2(41.5, -38.0), Vector2(38.0, -37.95), Vector2(36.0, -37.8)], "along the first platform, past the bench")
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

# The train set to a moment of its run to a platform, as if it had come there
# by itself. Stops: 0 first island, 1 cliff, 2 far.
func _during_to(to_i: int, share: float) -> void:
	var from_i := (to_i + 2) % 3
	_train.stop_index = from_i
	var to_s: float = _line.length if to_i == 0 else float(_line.stops[to_i])
	_train._start_run(float(_line.stops[from_i]), to_s, _train.OUT if to_i != 0 else _train.HOME)
	_train.stop_index = to_i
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
	for part: Array in [["06_jendela_atas_air", 1, 0.40], ["07_jendela_pulau_awal_menjauh", 1, 0.30], ["08_jendela_mendekati_goa", 1, 0.68], ["09b_di_terowongan", 1, 0.82], ["09_jendela_gunung_jauh", 2, 0.55], ["10_jendela_gunung_timur", 2, 0.75], ["11_jendela_pulang", 0, 0.80]]:
		_during_to(int(part[1]), float(part[2]))
		if String(part[0]).begins_with("07"):
			_train._look = Vector2(-2.3, -0.10)
		elif String(part[0]).begins_with("10"):
			_train._look = Vector2(2.6, -0.05)
		_train._aim()
		if String(part[0]).begins_with("08") or String(part[0]).begins_with("09b"):
			_player.visible = false # She stands in the aisle, dead ahead of the eye camera.
		await _step(20)
		await _shot(part[0])
		_player.visible = true
		_train._look = Vector2.ZERO
		_train._aim()
	# From outside, over the water.
	var camera := Camera3D.new()
	camera.fov = 45.0
	camera.near = 0.05
	camera.far = 460.0
	_world.add_child(camera)
	for part: Array in [["12_kereta_di_atas_laut", 1, 0.45, Vector3(9.0, 3.4, -13.0), Vector3(1.0, 0.0, 4.0)], ["13_kereta_dari_depan", 1, 0.50, Vector3(8.0, 2.2, -32.0), Vector3(0.0, 1.2, -9.0)], ["14_buih_dekat", 0, 0.55, Vector3(5.5, 1.3, 4.0), Vector3(1.0, -0.3, -4.0)], ["15_pulang_jalur_timur", 0, 0.60, Vector3(-24.0, 9.0, -30.0), Vector3(0.0, 1.0, 2.0)], ["16_dari_atas", 1, 0.35, Vector3(24.0, 30.0, 10.0), Vector3(0.0, 0.0, 0.0)]]:
		_during_to(int(part[1]), float(part[2]))
		camera.make_current()
		for i in 12:
			await _step()
			var coach: Transform3D = _line.frame(_train.s, 0.0)
			camera.look_at_from_position(coach * (part[3] as Vector3), coach * (part[4] as Vector3))
		await _shot(part[0])
	_train.let_go(_player.home)
	# The far island on foot.
	_train.stop_index = 2
	_train.state = _train.OPEN
	_train.s = _line.far_stop
	_train.door = 1.0
	_train.speed = 0.0
	for view: Array in [["20_stasiun_pulau_jauh", Vector2(172.0, -432.0), 1.2], ["21_peron_jauh", Vector2(159.0, -433.2), 0.3], ["22_gunung_dari_stasiun", Vector2(162.0, -430.0), -1.57], ["23_lembah", a + Vector2(-50, 7), -1.45], ["24_lembah_ke_barat", a + Vector2(-12, -9), 1.6], ["25_kaki_gunung", a + Vector2(2.0, -8.0), -1.5], ["26_kaki_gunung_selatan", a + Vector2(12, 34), -0.9], ["27_pantai_selatan", a + Vector2(-26, 46), 3.1], ["28_pantai_utara", a + Vector2(-20, -49), -1.3], ["29_hutan", a + Vector2(-44, -24), 0.9]]:
		_put(view[1], view[2])
		if String(view[0]).begins_with("21") or String(view[0]).begins_with("22"):
			_player.global_position.y = 0.7
		await _step(45)
		await _shot(view[0])
	# Free cameras.
	for free: Array in [["30_pulau_jauh_dari_udara", Vector3(112, 48, -250), Vector3(237, 0, -322)], ["31_stasiun_jauh_dari_laut", Vector3(141, 5, -308), Vector3(167, 2, -322)], ["32_kaki_gunung_dekat", Vector3(a.x + 4, 1.3, a.y - 8), Vector3(a.x + 20, 2.6, a.y - 9)], ["33_gunung_dari_laut_timur", Vector3(365, 7, -300), Vector3(287, 14, -322)]]:
		camera.make_current()
		camera.look_at_from_position(free[1], free[2])
		await _step(10)
		await _shot(free[0])
	# The cliff island: its platform with the train, the cave mouth, the
	# island from the sea, then all three islands and the descent between them.
	_train.stop_index = 1
	_train.state = _train.OPEN
	_train.s = _line.cliff_stop
	_train.door = 1.0
	_train.speed = 0.0
	_put(Vector2(-51.0, -748.5), 1.85)
	camera.make_current()
	camera.look_at_from_position(Vector3(-26.0, 14.0, -728.0), Vector3(-62.0, 9.0, -748.0))
	await _step(45)
	await _shot("40_stasiun_tebing")
	camera.make_current()
	camera.look_at_from_position(Vector3(-335.0, 16.0, -695.0), Vector3(-283.0, 8.0, -752.0))
	await _step(10)
	await _shot("41_goa")
	# The mouth from the track itself, and inside the bore on foot: portal
	# arch open, no mound across the rails, rock tube and gravel bed all
	# the way under the hill.
	var mouth: Transform3D = _line.frame(_line.tunnel_a - 30.0, _line.height_at(_line.tunnel_a - 30.0) + 2.0)
	var mouth_a: Transform3D = _line.frame(_line.tunnel_a, _line.height_at(_line.tunnel_a) + 2.4)
	camera.look_at_from_position(mouth.origin, mouth_a.origin)
	await _step(10)
	await _shot("45_mulut_goa_dari_rel")
	var mid_s: float = _line.tunnel_a + 95.0
	_put(_line.at(mid_s), PI * 0.5 - _line.turn(mid_s))
	_player.global_position.y = _line.height_at(mid_s) - 0.29
	(_player._pivot.get_node("SpringArm/Camera3D") as Camera3D).make_current()
	await _step(25)
	await _shot("46_dalam_terowongan_jalan_kaki")
	camera.make_current()
	var mid_fr: Transform3D = _line.frame(mid_s, _line.height_at(mid_s))
	camera.look_at_from_position(mid_fr * Vector3(17.0, 23.0, 12.0), mid_fr * Vector3(0.0, 5.0, 0.0))
	await _step(10)
	await _shot("47_cap_di_atas_tunnel")
	# Grass roots on the steep hill north of the tunnel, close enough to
	# see whether any blade hovers off the slope.
	var slope_p := Vector2(-172.0, -824.0)
	var slope_q := Vector2(-184.0, -834.0)
	camera.look_at_from_position(Vector3(slope_p.x, _world.ground_at(slope_p) + 2.4, slope_p.y), Vector3(slope_q.x, _world.ground_at(slope_q) + 0.4, slope_q.y))
	await _step(10)
	await _shot("48_rumput_di_lereng_tunnel")
	camera.look_at_from_position(Vector3(-35.0, 42.0, -650.0), Vector3(-185.0, 12.0, -860.0))
	await _step(10)
	await _shot("42_pulau_tebing")
	var weather_node = _world.weather
	weather_node.set_process(false)
	(_world.get_node("DayEnvironment") as WorldEnvironment).environment.fog_density = 0.0004
	camera.far = 4000.0
	camera.look_at_from_position(Vector3(330.0, 160.0, 190.0), Vector3(-40.0, 0.0, -520.0))
	await _step(10)
	await _shot("43_tiga_pulau")
	camera.look_at_from_position(Vector3(170.0, 55.0, -430.0), Vector3(30.0, 4.0, -700.0))
	await _step(10)
	await _shot("44_jalur_turun")
	# Back at the first platform: where the train puts her down, beside the
	# bench flush with the house wall (shot 49's spot comes from the train).
	_train.stop_index = 0
	_train.s = 0.0
	var bench_spot: Vector3 = _train.platform_spot()
	_put(Vector2(bench_spot.x, bench_spot.z), PI * 0.5)
	(_player._pivot.get_node("SpringArm/Camera3D") as Camera3D).make_current()
	await _step(30)
	await _shot("49_turun_di_bangku_stasiun")
	camera.far = 460.0
	(_world.get_node("DayEnvironment") as WorldEnvironment).environment.fog_density = 0.0052
	weather_node.set_process(true)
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
	_during_to(0, 0.93)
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
		for part: Node in _world.far.get_children() + _world.cliff.get_children() + _world.railway.get_children() + [_world.station]:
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
