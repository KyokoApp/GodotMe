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
		_check(_world.shore_distance(at) < 0.75 and (platform or _world.shore_distance(at) > -4.0) and _player.global_position.y > -0.95 and _player.is_on_floor(), "border %d: stops %.2f m from the waterline at height %.2f" % [i, _world.shore_distance(at), _player.global_position.y])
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
	# The lake from four sides.
	var lake: Vector3 = _world.place("lake")
	for from in [Vector2(-22, 0), Vector2(22, 0), Vector2(0, 14), Vector2(0, -13.5)]:
		_teleport(Vector2(lake.x, lake.z) + from)
		await _walk(-from.normalized(), 200)
		var depth: float = _world.lake_distance(_flat(_player))
		_check(depth > -0.75 and depth < 2.6, "the lake stops her (%.2f m)" % depth)
	# House and trees are solid.
	var house: Vector3 = _world.place("house")
	_teleport(Vector2(house.x, house.z + 8.0))
	await _walk(Vector2(0, -1), 150)
	_check(_player.global_position.z > house.z + 4.0, "the house is solid")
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
	# The whole path on foot, from the door to the sand.
	for enemy in get_nodes_in_group("targetable_enemies"):
		enemy.set_physics_process(false)
	_teleport(Vector2(-57.6, 31.5))
	var road := [Vector2(-46, 33.8), Vector2(-31, 27.6), Vector2(-26, 14.6), Vector2(-20, -1.4), Vector2(-8.6, -6), Vector2(4, -2.4), Vector2(14, 7.6), Vector2(22.6, 13.8), Vector2(33, 7.6), Vector2(39, -6.4), Vector2(47, -16.4), Vector2(56.8, -21.2)]
	var ticks := 0
	for goal: Vector2 in road:
		while _flat(_player).distance_to(goal) > 0.8 and ticks < 6000:
			_player._yaw = 0.0
			_player.set_move_input((goal - _flat(_player)).normalized())
			await _step()
			ticks += 1
	_player.set_move_input(Vector2.ZERO)
	_check(_flat(_player).distance_to(road[-1]) < 1.0, "the path leads from the house to the sand (%.0f s on foot)" % (ticks / 60.0))
	# Teleport by the small map.
	var map: Control = scene.find_child("MiniMap", true, false)
	await _tap(map.get_global_rect().get_center())
	_check(_flat(_player).distance_to(home) < 0.3, "a tap on the map brings her home")
	_check(_player.stick_touch == -1 and _player.look_touch == -1, "and moves neither stick nor camera")
	_teleport(Vector2(40, -20))
	await _tap(Vector2(300, 600))
	_check(_flat(_player).distance_to(home) > 40.0, "a tap elsewhere does not")
	# Revival.
	_player._damage_invulnerability = 0.0
	_player.receive_enemy_damage(99999.0)
	await _step(400)
	_check(_flat(_player).distance_to(home) < 0.3 and _player.health == _player.max_health, "defeated, she revives beside the diamond")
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
	await _tap(map.get_global_rect().get_center())
	_check(artifact.state == "idle" and artifact.remaining == 0, "leaving by the map ends that fight")

func _pictures(scene: Node) -> void:
	_player._damage_invulnerability = 99999.0
	for enemy in get_nodes_in_group("targetable_enemies"):
		enemy.set_physics_process(false)
	await _step(30)
	await _shot("01_awal")
	var views := {
		"02_rumah": [Vector2(-54.0, 36.5), 0.35],
		"03_teleport": [Vector2(-37.5, 18.5), 0.55],
		"04_hutan": [Vector2(-42.0, -3.5), 0.4],
		"05_danau": [Vector2(1.0, -9.5), -0.2],
		"06_jalan": [Vector2(-14.0, -4.5), -1.5],
		"07_area_musuh": [Vector2(-5.0, 31.5), 0.0],
		"08_pasir": [Vector2(38.0, -5.5), -0.9],
		"09_arena": [Vector2(50.0, 34.0), -0.1],
		"10_pantai": [Vector2(70.0, 33.0), 2.6],
	}
	for label in views:
		_teleport(views[label][0], views[label][1])
		await _step(50)
		await _shot(label)
	# The combat effects in daylight, on grass and on the arena's floor.
	var foe: Node3D = _world.get_node("ComplexCorrupted")
	for spot in [["11_combo_rumput", Vector2(20, -2)], ["12_combo_arena", Vector2(48, 24)]]:
		foe.global_position = Vector3(spot[1].x, 0, spot[1].y)
		foe.hp = foe.max_hp
		_teleport(spot[1] + Vector2(0, 2.4))
		await _step(20)
		for i in 5:
			_player.request_sword_attack()
		await _step(20)
		await _shot(spot[0] + "_a")
		await _step(66)
		await _shot(spot[0] + "_b")
		await _step(200)
	# Moving through the grass.
	_teleport(Vector2(10, -2))
	await _step(420)
	for part in [["13_lari", Vector2.RIGHT, 40], ["14_sprint", Vector2.RIGHT, 90], ["15_berhenti_a", Vector2.ZERO, 12], ["15_berhenti_b", Vector2.ZERO, 14],
			["16_lari_lagi", Vector2.RIGHT, 60], ["17_balik_a", Vector2.LEFT, 8], ["17_balik_b", Vector2.LEFT, 14], ["17_balik_c", Vector2.LEFT, 24], ["18_jalan", Vector2(-0.3, 0), 100]]:
		_player.set_move_input(part[1])
		await _step(part[2])
		await _shot(part[0])
	_player.set_move_input(Vector2.ZERO)
	await _step(60)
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
