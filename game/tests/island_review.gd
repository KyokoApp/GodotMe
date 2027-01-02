extends SceneTree
## Walks the island: borders on every side, the lake, solid trees and house, the
## path from the house to the sand, teleport, revival, the residents and the
## arena. With an output directory it also photographs every zone.
var _player: CharacterBody3D
var _world: Node3D
var _out := ""
var _failed := false

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	_failed = _failed or not ok

func _step(count := 1) -> void:
	for i in count:
		await physics_frame

func _flat(node: Node3D) -> Vector2:
	return Vector2(node.global_position.x, node.global_position.z)

func _teleport(at: Vector2, yaw := 0.0) -> void:
	_player.global_position = Vector3(at.x, _world.ground_at(at) + 0.05, at.y)
	_player.velocity = Vector3.ZERO
	_player._yaw = yaw
	_player._visual.rotation.y = yaw + PI
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()

func _walk(direction: Vector2, ticks: int) -> void:
	_player._yaw = 0.0
	_player.set_move_input(direction)
	await _step(ticks)
	_player.set_move_input(Vector2.ZERO)
	await _step(12)

func _shot(label: String) -> void:
	if _out.is_empty():
		return
	for i in 2:
		await RenderingServer.frame_post_draw
	print("  DRAW %s: %d calls, %d triangles" % [label, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	root.get_texture().get_image().save_jpg(_out.path_join(label + ".jpg"), 0.88)

func _tap(at: Vector2) -> void:
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 3
		touch.position = at
		touch.pressed = down
		root.push_input(touch, true)
		await _step(2)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var began := Time.get_ticks_msec()
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	print("  LOAD %d ms" % (Time.get_ticks_msec() - began))
	await _step(90)
	_player = scene.find_child("Player", true, false)
	_world = _player.get_parent()
	if _out.is_empty():
		await _logic(scene)
	else:
		await _pictures(scene)
	print("ISLAND_REVIEW_FAILED" if _failed else "ISLAND_REVIEW_OK")
	quit(1 if _failed else 0)

func _logic(scene: Node) -> void:
	var home := Vector2(_world.home.x, _world.home.z)
	_check(_flat(_player).distance_to(home) < 0.1 and _player.is_on_floor(), "she starts beside the diamond")
	# Straight out from the middle of the island in 24 directions.
	var steps := 0
	for i in 24:
		var out := Vector2.from_angle(TAU * i / 24.0)
		var edge := out
		while _world.shore_distance(edge) < -5.0:
			edge += out * 0.5
		_teleport(edge)
		_player.receive_enemy_damage(0.0)
		await _walk(out, 150)
		var at := _flat(_player)
		steps += 1
		var platform := Rect2(34.4, -38.35, 11.2, 4.82).has_point(at) # The station's house is in the way there.
		var basin: Array = _world.get("_basin")
		var rim := not basin.is_empty() and at.x <= float(basin[0]) + 0.5 and at.x > float(basin[0]) - 1.5 and at.y > float(basin[1]) - 1.0 and at.y < float(basin[3]) + 1.0 # stopped at the dredged basin's rim
		var wet: float = minf(_world.shore_distance(at), -_world.channel_distance(at))
		_check(_world.shore_distance(at) < 0.75 and (platform or rim or wet > -4.0) and _player.global_position.y > -0.95 and _player.is_on_floor(), "border %d: stops %.2f m from the water, %.2f m above the floor" % [i, wet, _player.global_position.y])
	_check(steps == 24, "every border was tried")
	# A dash and a lunge cannot cross it either.
	_teleport(Vector2(0, 40))
	_player.set_move_input(Vector2(0, 1))
	_player.request_evade()
	await _step(30)
	_player.request_sword_attack()
	await _step(60)
	_player.set_move_input(Vector2.ZERO)
	_check(_world.shore_distance(_flat(_player)) < 0.75, "dash and slash stay on the island")
	# The lake was filled in: the ground closed over it and grass grew there. In
	# its place the island is cut three times, so what the walk has to prove is
	# that she cannot wade a cut, and that the two a road runs along carry her over.
	for cut in _world._plan.cuts:
		var cx: float = float(cut.x)
		var cz: float = (float(cut.z0) + float(cut.z1)) * 0.5
		var quarter: float = (float(cut.z1) - float(cut.z0)) * 0.25
		for probe in [cz, cz + quarter, cz - quarter]:
			_check(_world.channel_distance(Vector2(cx, probe)) > 0.0,
				"%s holds water the whole way, at z %.0f" % [cut.name, probe])
		_check(_world.channel_distance(Vector2(cx + float(cut.half_w) + 3.0, cz)) < 0.0,
			"%s has a bank three metres past its edge" % cut.name)
		# and she is held there, at a point of the bank well clear of any bridge
		var bank := cz - (float(cut.z1) - float(cut.z0)) * 0.28
		for b in _world._plan.bridges:
			if String(b.cut) == String(cut.name) and absf(float(b.at[1]) - bank) < 12.0:
				bank = cz + 26.0
		_teleport(Vector2(cx - 12.0, bank))
		await _walk(Vector2(1, 0), 200)
		_check(absf(_flat(_player).x - cx) > float(cut.half_w) * 0.6,
			"%s: she is held at the bank, not wading it (stopped %.1f m off the centre)"
			% [cut.name, absf(_flat(_player).x - cx)])
	for b in _world._plan.bridges:
		if String(b.get("carry", "")) != "road":
			continue # the forest footbridge belongs to its own path, not to the road
		var bx: float = float(b.at[0])
		var bz: float = float(b.at[1])
		_teleport(Vector2(bx - float(b.span) * 0.5 - 4.0, bz))
		await _walk(Vector2(1, 0), 200)
		_check(_flat(_player).x > bx + 1.0,
			"the bridge on the road over %s carries her across" % b.cut)

	# House and trees are solid.
	var house: Vector3 = _world.place("house")
	# her front door opens for her, so solidity is proved at the side wall
	_teleport(Vector2(house.x + 9.0, house.z))
	await _walk(Vector2(-1, 0), 150)
	_check(_player.global_position.x > house.x + 4.0, "the house is solid")
	var tree: Array = _world._plan.solids[0]
	_teleport(Vector2(tree[0] + 3.0, tree[1]))
	await _step(3)
	var direct := true
	_player.set_move_input(Vector2(-1, 0))
	for i in 90:
		await _step()
		direct = direct and _flat(_player).distance_to(Vector2(tree[0], tree[1])) > 0.6
	_player.set_move_input(Vector2.ZERO)
	_check(direct, "a tree is solid")
	# The whole way on foot, along the roads the plan drew: out of the join field,
	# over both canals, down the village street to the square. This is the answer to
	# "jangan asal pasang" - a road she cannot walk is a road that should not be there.
	for enemy in get_nodes_in_group("targetable_enemies"):
		enemy.set_physics_process(false)
	var lanes: Array = _world._plan.roads.red
	_teleport(Vector2(float(lanes[0][0]), float(lanes[0][1])))
	var ticks := 0
	for i in range(1, lanes.size()):
		var goal := Vector2(float(lanes[i][0]), float(lanes[i][1]))
		while _flat(_player).distance_to(goal) > 2.4 and ticks < 6000:
			ticks += 1
			_player._yaw = 0.0
			_player.set_move_input((goal - _flat(_player)).normalized())
			await _step()
		_player.set_move_input(Vector2.ZERO)
		var short := _flat(_player).distance_to(goal)
		_check(short <= 2.4, "the red road is walkable as far as (%.0f, %.0f)%s"
			% [goal.x, goal.y, "" if short <= 2.4 else " - held at (%.0f, %.0f), %.0f m short"
			% [_flat(_player).x, _flat(_player).y, short]])
		if short > 2.4:
			break
	await _step(6)
	# and her own front door: a step off the street, through the swinging leaf, to the bed
	var plot: Dictionary = {}
	for b in _world._plan.buildings:
		if bool(b.get("player", false)):
			plot = b
			break
	var door: Dictionary = {}
	for d in _world._plan.doors:
		if String(d.name) == String(plot.name):
			door = d
			break
	_teleport(Vector2(float(door.at[0]), float(door.at[1])))
	await _step(30)
	var outward := Vector2(0.0, 1.0)
	match String(plot.door):
		"-z":
			outward = Vector2(0.0, -1.0)
		"+x":
			outward = Vector2(1.0, 0.0)
		"-x":
			outward = Vector2(-1.0, 0.0)
	await _walk(-outward, 90)
	_check(_world.is_in_house(_player.global_position),
		"her front door takes her in from the street (stopped %.1f m off the doorway)"
		% _flat(_player).distance_to(Vector2(float(door.at[0]), float(door.at[1]))))
	# the back stair inside her house climbs to the upper landing: from the
	# foot of the west stair she walks north and rises a full storey
	_teleport(Vector2(23.3, 12.0), 0.0)
	_player.global_position.y = 0.25
	await _walk(Vector2(0, -1), 150)
	_check(_player.global_position.y > 2.4 and _world.is_in_house(_player.global_position),
		"the back stair climbs to the upper floor (stopped %.1f m up)" % _player.global_position.y)
	# and the wall itself, at a side that has no door in it
	_teleport(Vector2(float(plot.at[0]) + float(plot.w) * 0.5 + 5.0, float(plot.at[1])))
	await _walk(Vector2(-1, 0), 150)
	_check(_flat(_player).x > float(plot.at[0]) + float(plot.w) * 0.5 - 0.3,
		"the walls of her house hold her outside the plot")
	# the cafe's door too: the street, the step, the terrace
	_teleport(Vector2(_world._plan.cafe[0], _world._plan.cafe[1] + 12.0))
	await _step(20)
	await _walk(Vector2(0, -1), 220)
	_check(_world.is_in_shop(_player.global_position), "the kafe opens on the street")

	# the south lane's new plots (0.5.144): she walks off the lane, up
	# the board ramp between the benches, through the counter gap of
	# the open fruit stall; and drives the same line into the garage
	# mouth up to the car's nose
	_teleport(Vector2(34.0, 36.5))
	await _step(20)
	await _walk(Vector2(0, 1), 220)
	_check(_flat(_player).y > 41.0,
		"the fruit stall opens off the south lane (stopped at z %.1f)" % _flat(_player).y)
	_teleport(Vector2(54.0, 35.5))
	await _step(20)
	await _walk(Vector2(0, 1), 220)
	_check(_flat(_player).y > 39.2,
		"the garage mouth takes her in off the lane (stopped at z %.1f)" % _flat(_player).y)

	# Teleport by the map, as it is used on the phone: the round map opens the big
	# one, and on that paper her own medallion carries her back to the diamond.
	var map: Control = scene.find_child("MiniMap", true, false)
	await _tap(map.get_global_rect().get_center())
	_check(_player.full_map_open, "a tap on the small map opens the big one")
	_check(_player.stick_touch == -1 and _player.look_touch == -1, "and moves neither stick nor camera")
	var paper: Control = _player.get_full_map() as Control
	_check(paper != null, "and the big map is there to be tapped")
	if paper != null:
		var spot: Vector2 = paper.call("_world_to_map", home)
		await _tap(spot)
		_check(_flat(_player).distance_to(home) < 0.3,
			"a tap on her medallion brings her home (off %.1f m)"
			% _flat(_player).distance_to(home))
		_player.open_full_map()
		await _step(10)
		_teleport(Vector2(40, -20))
		await _step(10)
		var sea: Vector2 = paper.call("_world_to_map", Vector2(-40.0, 130.0))
		await _tap(sea)
		_check(_flat(_player).distance_to(home) > 40.0, "a tap on empty paper does not")
	# and shut it again: while the paper is open she does not tick, so every probe
	# after this one would be measured on a frozen world
	_player.close_full_map()
	await _step(10)
	_check(not _player.full_map_open, "the map closes again for the walk")
	# Revival.
	_player._damage_invulnerability = 0.0
	_player.receive_enemy_damage(99999.0)
	await _step(900)
	_check(_flat(_player).distance_to(home) < 0.3,
		"defeated, she wakes beside the diamond (landed %.1f m away)"
		% _flat(_player).distance_to(home))
	_check(_player.health == _player.max_health, "and her health came back")
	# Residents: asleep from afar, awake nearby, home again when she leaves.
	var points: Array[Vector3] = _world.enemy_points()
	var residents: Array = [_world.get_node("ComplexCorrupted"), _world.get_node("WaterMonster1"), _world.get_node("WaterMonster2"), _world.get_node("Dullahan")]
	points.append(_world.place("arena") + _world.ARENA_GUARD)
	for i in 4:
		residents[i].set_physics_process(true)
		_check(residents[i].global_position.distance_to(points[i]) < 0.1, "resident %d stands on its point of the plan" % i)
	await _step(120)
	_check(range(4).all(func(i): return residents[i].global_position.distance_to(points[i]) < 0.1), "nobody chases her from afar")
	for i in 4:
		_player.health = _player.max_health
		_player._damage_invulnerability = 9999.0
		_teleport(Vector2(points[i].x, points[i].z) + Vector2(0, 5.0))
		var came := false
		for tick in 90:
			await _step(1)
			came = came or residents[i].global_position.distance_to(points[i]) > 0.5 or residents[i].state == "attack"
		_check(came, "resident %d comes for her nearby" % i)
		_teleport(Vector2(-50, 0))
		await _step(900)
		_check(residents[i].global_position.distance_to(points[i]) < 0.6, "resident %d walks back" % i)
	var small: Node = residents[1]
	small.receive_fireball_hit(500.0, _player, small.global_position, Vector3.FORWARD)
	_check(small.dead and not small.is_in_group("targetable_enemies"), "a water monster of the area can be defeated")
	await _step(700)
	_check(not small.dead and small.visible and small.hp == small.max_hp and small.is_in_group("targetable_enemies"), "and returns later")
	# Arena.
	var artifact: Node3D = _world.get_node("HologramArtifact")
	_teleport(_flat(artifact) + Vector2(0, 2.8))
	await _step(4)
	_check(artifact.can_start() and artifact.start_fight(), "the arena fight starts at its artifact")
	await _step(260)
	_check(artifact.remaining == 2, "its enemies appear")
	if not _player.full_map_open:
		_player.open_full_map()
		await _step(10)
	if paper != null:
		await _tap(paper.call("_world_to_map", home))
	await _step(120)
	_check(artifact.state == "idle" and artifact.remaining == 0,
		"leaving by the map ends that fight (state %s, %d left)"
		% [artifact.state, artifact.remaining])

func _pictures(scene: Node) -> void:
	_player._damage_invulnerability = 99999.0
	for enemy in get_nodes_in_group("targetable_enemies"):
		enemy.set_physics_process(false)
	await _step(18)
	await _shot("01_awal")
	var views := {
		"02_rumah": [Vector2(float(_world._plan.house[0]), 24.5), 0.0],
		"03_kafe": [Vector2(float(_world._plan.cafe[0]), 22.0), 0.0],
		"04_desa": [Vector2(88.0, 20.0), PI * 0.5],
		"05_parit": [Vector2(-16.0, 10.0), PI * 0.5],
		"06_kanal": [Vector2(-90.0, 7.0), PI * 0.5],
		"07_rel_pantai": [Vector2(164.0, -46.0), -0.66],
		"08_rel_viaduct": [Vector2(193.0, -36.0), -1.05],
		"09_stasiun": [Vector2(176.0, -25.0), -PI * 0.5],
		"10_titian": [Vector2(96.0, -44.0), 0.0],
		"11_arena": [Vector2(145.0, 8.0), PI],
		"12_pantai": [Vector2(150.0, -60.0), 0.0],
		"13_padang_join": [Vector2(-150.0, 34.0), 0.0],
	}
	for label in views:
		_teleport(views[label][0], views[label][1])
		# a settled frame is enough for a picture: the CI
		# budget is wall-clock, and a heavy view costs a second per frame
		await _step(12)
		await _shot(label)
	# Every village plot from its front, its back and one flank: no wall,
	# window, gable or roof may hide behind the camera side (0.5.138 HP
	# assessment: side walls invisible, window holes, open gables).
	for plot in _world._plan.buildings:
		var who: String = String(plot.get("name", "bangunan"))
		var centre := Vector2(float(plot.at[0]), float(plot.at[1]))
		var dir := Vector2(0.0, 1.0)
		match String(plot.get("door", "+z")):
			"-z":
				dir = Vector2(0.0, -1.0)
			"+x":
				dir = Vector2(1.0, 0.0)
			"-x":
				dir = Vector2(-1.0, 0.0)
		var reach := float(plot.get("d", 8)) * 0.5 if absf(dir.y) > 0.5 else float(plot.get("w", 8)) * 0.5
		var extra := 9.5 if who == "menara" else 5.5
		var perp := Vector2(-dir.y, dir.x) * 1.3
		var spots := [
			["depan", centre + dir * (reach + extra) + perp],
			["belakang", centre - dir * (reach + extra) + perp],
			["samping", centre + Vector2(float(plot.get("w", 8)) * 0.5 + 4.5, float(plot.get("d", 8)) * 0.5 + 4.5)],
		]
		for spot in spots:
			var at: Vector2 = spot[1]
			_teleport(at, atan2(at.x - centre.x, at.y - centre.y))
			# pitch positif menurunkan kamera dan mendongak: atap ikut
			# terpotret, bukan lantai (tanda lama terbalik, menara terpotong)
			_player._pitch = 0.24 if who == "menara" else 0.16
			_player._update_camera()
			_player._pivot.global_position = _player._camera_anchor()
			await _step(5)
			await _shot("b_%s_%s" % [who, spot[0]])
	# The south meadow and its two new plots (0.5.144): the open stall
	# and the garage off the new lane, plus close looks inside both -
	# the fruit display on the counters and the little car at rest.
	_teleport(Vector2(30.0, 30.0), atan2(30.0 - 44.0, 30.0 - 42.0))
	_player._pitch = 0.12
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()
	await _step(5)
	await _shot("padang_selatan")
	_teleport(Vector2(34.0, 38.6), PI)
	_player._pitch = 0.10
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()
	await _step(5)
	await _shot("toko_dalam")
	_teleport(Vector2(54.0, 39.6), PI)
	_player._pitch = 0.08
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()
	await _step(5)
	await _shot("garasi_dalam")
	# The station yard from the platform, the track side and the east end:
	# no blades on the wood, the ballast clear of the deck edge (0.5.139 HP).
	for spot in [["stasiun_peron", Vector2(190.0, -14.5), 0.0], ["stasiun_rel", Vector2(190.0, -35.5), PI], ["stasiun_ujung", Vector2(203.0, -24.0), PI * 0.5]]:
		var at: Vector2 = spot[1]
		_teleport(at, spot[2])
		_player._pitch = 0.10
		_player._update_camera()
		_player._pivot.global_position = _player._camera_anchor()
		await _step(5)
		await _shot(spot[0])
	# Zhao herself at night on the platform beside the lamps: she should sit
	# in the dark with the rest, readable but not lit like a lamp (0.5.139 HP).
	_world.weather.call("set_hour", 21.0)
	_teleport(Vector2(189.0, -23.2), -PI * 0.5)
	_player._pitch = 0.05
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()
	await _step(10)
	await _shot("zhao_malam")
	_world.weather.call("set_hour", 10.5) # back to morning for the rest
	# The fishing boat in her dredged berth and passing under the raised
	# east span: from the pier end she ties up in deep water, and mid
	# approach her mast clears the bed where the lane crosses (0.5.140 HP).
	var ship = _world.get_node("ShopShip")
	ship.call("debug_docked")
	_teleport(Vector2(198.0, 4.0), -PI * 0.5)
	_player._pitch = 0.06
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()
	await _step(8)
	await _shot("pelabuhan_perahu")
	ship.set("_off", 13.8)
	ship.set("_state", "sail_in")
	ship.call("boat_node").set("visible", true)
	_teleport(Vector2(198.0, 4.0), -PI * 0.5 + 0.18)
	_player._pitch = 0.04
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()
	await _step(16)
	await _shot("pelabuhan_jembatan")
	# Inside her own house: through the front door into the living room and
	# kitchen, the bedroom behind its partition, and the upstairs landing
	# with the stair void (0.5.142: denah dari aturan arsitektur).
	# yaw convention (the b_* shots): to face target T from P the yaw is
	# atan2(P.x - T.x, P.y - T.y) - the first attempt faced away from the
	# house and photographed blank walls (0.5.142 review pass).
	_teleport(Vector2(25.6, 12.2), atan2(25.6 - 26.9, 12.2 - 11.9))
	_player._pitch = -0.15
	_player._spring.spring_length = 1.5
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()
	await _step(8)
	await _shot("rumah_dalam_pintu")
	_teleport(Vector2(28.4, 8.6), atan2(28.4 - 27.2, 8.6 - 7.0))
	_player._pitch = -0.10
	_player._spring.spring_length = 1.3
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()
	await _step(8)
	await _shot("rumah_dalam_kamar")
	_teleport(Vector2(23.5, 7.9), atan2(23.5 - 26.0, 7.9 - 12.0))
	_player.global_position.y = 3.12
	_player._pitch = -0.15
	await _step(10)
	_player._spring.spring_length = 1.5
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()
	await _shot("rumah_tangga_atas")
	# Inside Kafe Lavender: her floor tiles must read as one flat plane,
	# with no bare ground showing through in patches (HP, 0.5.143).
	_teleport(Vector2(37.22, 10.5), PI)
	_player._pitch = -0.38
	_player._spring.spring_length = 2.6
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()
	await _step(8)
	await _shot("kafe_dalam_lantai")
	# The combat effects in daylight, on grass and on the arena's floor.
	var foe: Node3D = _world.get_node("ComplexCorrupted")
	for spot in [["11_combo_rumput", Vector2(20, -2)], ["12_combo_arena", Vector2(48, 24)]]:
		foe.global_position = Vector3(spot[1].x, 0, spot[1].y)
		foe.hp = foe.max_hp
		_teleport(spot[1] + Vector2(0, 2.4))
		await _step(12)
		for i in 5:
			_player.request_sword_attack()
		await _step(20)
		await _shot(spot[0] + "_a")
		await _step(25)
		await _shot(spot[0] + "_b")
		await _step(25)
	# Moving through the grass.
	# the walk-in shots need a moving body, not a loaded world: the
	# 420 frames here were seven minutes of software GL
	_teleport(Vector2(10, -2))
	await _step(40)
	for part in [["13_lari", Vector2.RIGHT, 40], ["14_sprint", Vector2.RIGHT, 45], ["15_berhenti_a", Vector2.ZERO, 12], ["15_berhenti_b", Vector2.ZERO, 14],
			["16_lari_lagi", Vector2.RIGHT, 45], ["17_balik_a", Vector2.LEFT, 8], ["17_balik_b", Vector2.LEFT, 14], ["17_balik_c", Vector2.LEFT, 24], ["18_jalan", Vector2(-0.3, 0), 70]]:
		_player.set_move_input(part[1])
		await _step(part[2])
		await _shot(part[0])
	_player.set_move_input(Vector2.ZERO)
	await _step(40)
	# From above, to compare with the plan.
	scene.find_child("HUD", true, false).visible = false
	for environment in _world.find_children("*", "WorldEnvironment", true, false):
		environment.environment.fog_enabled = false
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 112.0
	eye.far = 300.0
	_world.add_child(eye)
	eye.global_position = Vector3(0, 120, 0)
	eye.rotation_degrees = Vector3(-90, 0, 0)
	eye.current = true
	await _step(5)
	await _shot("00_dari_atas")
	eye.projection = Camera3D.PROJECTION_PERSPECTIVE
	eye.fov = 50.0
	eye.global_position = Vector3(-50, 34, 78)
	eye.look_at(Vector3(-14, 0, 0), Vector3.UP)
	await _step(5)
	await _shot("00_pulau")
