extends SceneTree
## Mashing the real ATK button and the turn towards enemies, in the real scene.
## godot --path game --fixed-fps 60 --resolution 1280x720 --script res://tests/attack_review.gd -- OUTDIR
var _out := "/tmp/out"
var _player
var _enemy
var _view: Vector2
var _failed := false
var _drawn := DisplayServer.get_name() != "headless" # Slow: only what gets pictures.

func _initialize() -> void:
	call_deferred("_run")

func _step(count: int = 1) -> void:
	for i in count:
		await physics_frame
		await process_frame

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_out.path_join(name + ".jpg"), 0.9)

func _check(ok: bool, what: String) -> void:
	print("CHECK %s %s" % ["ok" if ok else "FAILED", what])
	_failed = _failed or not ok

func _touch(at: Vector2, down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = 7
	touch.position = at
	touch.pressed = down
	root.push_input(touch, true)

func _tap() -> void:
	_touch(_player.sword_button_center(_view), true)
	_touch(_player.sword_button_center(_view), false)

func _stand(distance: float, turned := 0.0) -> void:
	var away: Vector3 = _enemy.global_basis.z
	_player.global_position = _enemy.global_position + away * distance + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player._visual.rotation.y = atan2(-away.x, -away.z) + turned
	_player._yaw = atan2(away.x, away.z) + 0.35
	_player._pitch = -0.24
	_player._update_camera()

func _calm() -> void:
	_player.set_move_input(Vector2.ZERO)
	for i in 400:
		if _player._sword_time <= 0.0 and _player._shot_timer <= 0.0 and not _player._zhao._native_action:
			break
		await _step()
	await _step(90)
	_enemy.hp = _enemy.max_hp
	_enemy.cooldown = 1000.0
	_enemy.lash_cooldown = 1000.0
	_player.health = _player.max_health

func _gap() -> float:
	var offset: Vector3 = _enemy.global_position - _player.global_position
	return Vector2(offset.x, offset.z).length()

func _bearing() -> float:
	var offset: Vector3 = _player.global_position - _enemy.global_position
	return atan2(offset.x, offset.z)

func _facing() -> float:
	var offset: Vector3 = _enemy.global_position - _player.global_position
	offset.y = 0.0
	return _player._visual.global_basis.z.dot(offset.normalized())

# Taps every few ticks for a while and reports each swing that played.
func _mash(ticks: int, every: int, label: String, shots := false) -> Array:
	var swings: Array = []
	var clip := ""
	var last_strikes := 0
	var hp: float = _enemy.hp
	var queue := 0
	for i in 1200:
		if i < ticks and i % every == 0:
			_tap()
		await _step()
		queue = maxi(queue, _player._combo_queue.size())
		var now: String = _player._zhao.action_clip()
		if now != clip:
			clip = now
			if not now.is_empty():
				swings.append({"clip": now, "played": 0.0, "length": _player._sword_duration, "hits": 0, "from": _gap(), "gap": 0.0, "facing": 1.0, "bearing": _bearing(), "swerve": 0.0})
				last_strikes = 0
		if now.is_empty():
			if i > ticks and _player._combo_queue.is_empty() and _player._sword_time <= 0.0:
				break
			continue
		var swing: Dictionary = swings[-1]
		swing.played = _player._zhao.action_position()
		swing.gap = _gap()
		swing.swerve = maxf(swing.swerve, absf(angle_difference(swing.bearing, _bearing())))
		if _player._sword_strikes != last_strikes:
			last_strikes = _player._sword_strikes
			swing.facing = minf(swing.facing, _facing())
			if _enemy.hp < hp:
				swing.hits += 1
			hp = _enemy.hp
			if shots and last_strikes == 1:
				await _step(3)
				await _shot("%s_%d" % [label, swings.size()])
	for swing in swings:
		print("  SWING %s %s played %.2f of %.2f, hits %d, gap %.2f -> %.2f, facing %.2f, swerve %.0f" % [label, swing.clip, swing.played, swing.length, swing.hits, swing.from, swing.gap, swing.facing, rad_to_deg(swing.swerve)])
	_check(queue <= 4, "%s: presses wait up to the end of the chain (%d)" % [label, queue])
	# The next step starts at the chain point: after the strikes, before the clip ends.
	for i in swings.size() - 1:
		var chain: float = _player.ATTACK_TIMING[swings[i].clip].chain
		_check(swings[i].played >= chain - 0.05 and swings[i].played <= chain + 0.10, "%s: %s hands over at %.2f s (chain %.2f, clip %.2f)" % [label, swings[i].clip, swings[i].played, chain, swings[i].length])
	return swings

func _names(swings: Array) -> String:
	return ",".join(swings.map(func(s): return s.clip.right(2)))

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	preload("res://tests/stage.gd").open_ground(scene)
	await _step(90)
	_player = scene.find_child("Player", true, false)
	_enemy = scene.find_child("ComplexCorrupted", true, false)
	_view = root.get_visible_rect().size
	_enemy.max_hp = 5000.0
	_enemy.set_physics_process(false)

	var swings: Array = []
	if not _drawn:
		await _burst()
	# Never letting go of the button: the chain in order, always at the enemy.
	await _calm()
	_stand(2.5)
	swings = await _mash(420 if not _drawn else 200, 5, "2_mash", true)
	_check(_names(swings).begins_with("01,02,03,04,05,01" if not _drawn else "01,02,03,04,05"), "mashing plays the chain in order (%s)" % _names(swings))
	for swing in swings:
		_check(swing.hits == mini(4, _player.ATTACK_TIMING[swing.clip].strikes.size()) and swing.gap < 2.8 and swing.swerve < 0.8, "mashed %s hits %d times and ends %.2f m away" % [swing.clip, swing.hits, swing.gap])

	if not _drawn:
		await _moving()
	# One tap while looking elsewhere.
	for try in [[2.5, 1.4]] if _drawn else [[2.5, 0.0], [2.5, 0.8], [2.5, -0.8], [2.5, 1.4], [2.5, -1.4], [3.2, 0.8]]:
		await _calm()
		_stand(try[0], try[1])
		await _step(3)
		var picture: bool = try[1] == 1.4
		if picture:
			await _shot("4_turned_before")
		var hp: float = _enemy.hp
		_tap()
		for i in 60:
			await _step()
			if _player._sword_strikes > 0:
				break
		var facing := _facing()
		await _step(3)
		if picture:
			await _shot("4_turned_after")
		_check(facing > 0.95 and _enemy.hp < hp, "%.1f m away and turned %.0f degrees: faces it (%.2f) and hits" % [try[0], rad_to_deg(try[1]), facing])

	if not _drawn:
		await _others()
	# Of two enemies in front she takes the nearer one.
	await _calm()
	_enemy.global_position += Vector3(0, 0, -30)
	var pair: Array = []
	_player.global_position = Vector3(4.0, 0.05, 8.0)
	_player._visual.rotation.y = PI
	_player._yaw = 0.0
	_player._update_camera()
	for at in [Vector3(-2.6, 0, -2.6), Vector3(1.3, 0, -1.6)]:
		var small := CharacterBody3D.new()
		small.set_script(load("res://game/enemies/SkeletonEnemy.gd"))
		_player.get_parent().add_child(small)
		small.global_position = _player.global_position + at
		small.configure(_player)
		small.set_physics_process(false)
		small.hp = 500.0
		pair.append(small)
	_enemy = pair[1]
	await _step(20)
	await _shot("5_pair_before")
	_tap()
	for i in 60:
		await _step()
		if _player._sword_strikes > 0:
			break
	await _step(3)
	await _shot("5_pair_after")
	_check(pair[1].hp < 500.0 and _facing() > 0.95 and pair[0].hp == 500.0, "she picks the nearer of two")
	print("ATTACK_REVIEW_FAILED" if _failed else "ATTACK_REVIEW_OK")
	quit(1 if _failed else 0)

func _burst() -> void:
	# Ten taps inside the first swing: the whole chain follows, then she stops.
	await _calm()
	_stand(2.5)
	var swings: Array = await _mash(40, 4, "1_burst")
	_check(_names(swings) == "01,02,03,04,05", "ten quick taps give the whole chain (%s)" % _names(swings))
	_check(_gap() < 2.8, "and leave her at the enemy (%.2f m)" % _gap())

func _moving() -> void:
	# The enemy moves by itself.
	await _calm()
	_enemy.set_physics_process(true)
	_stand(3.0, 0.8)
	var swings: Array = await _mash(300, 5, "3_moving")
	_check(swings.all(func(s): return s.hits > 0), "every swing hits an enemy that walks")
	_enemy.set_physics_process(false)
	_enemy._enter("idle")

func _others() -> void:
	var before := 0.0
	# Out of a dash.
	await _calm()
	_stand(4.0, 0.7)
	await _step(3)
	before = _enemy.hp
	_player.request_evade()
	await _step(4)
	_tap()
	await _step(40)
	_check(_player._sword_clip == "Attack_Rush" and _facing() > 0.95, "the dash attack turns to it (%.2f, dealt %.1f)" % [_facing(), before - _enemy.hp])

	# The stick still decides: away from the enemy means away.
	await _calm()
	_stand(2.5)
	_player._yaw = 0.0
	var away: Vector3 = _enemy.global_basis.z
	_player.set_move_input(Vector2(away.x, away.z))
	before = _enemy.hp
	_tap()
	await _step(30)
	_check(_facing() < -0.9 and _enemy.hp == before, "with the stick pushed away she attacks away (%.2f)" % _facing())
	_player.set_move_input(Vector2.ZERO)

	# Behind her back, and too far: untouched.
	for try in [[5.0, PI], [8.0, 0.6]]:
		await _calm()
		_stand(try[0], try[1])
		await _step(3)
		var yaw: float = _player._visual.rotation.y
		_tap()
		await _step(20)
		_check(absf(angle_difference(yaw, _player._visual.rotation.y)) < 0.01, "an enemy %.1f m away at %.0f degrees does not turn her" % [try[0], rad_to_deg(try[1])])

	# SKILL and ULT turn as well.
	for button in [["SKILL", _player.skill_button_center(_view)], ["ULT", _player.ult_button_center(_view)]]:
		await _calm()
		_stand(4.0, 1.0)
		_player.energy = 1.0
		await _step(3)
		before = _enemy.hp
		_touch(button[1], true)
		await _step(3)
		_touch(button[1], false)
		await _step(150 if button[0] == "SKILL" else 300)
		_check(before - _enemy.hp >= 12.0, "%s from 4 m, turned 57 degrees, hits (%.1f)" % [button[0], before - _enemy.hp])
