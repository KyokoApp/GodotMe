extends SceneTree
## Does every slash that visibly touches the enemy deal damage? The real blade
## and the enemy's real bones are compared on every tick, from many distances,
## directions and stick positions, against its real AI.
## godot --path game --fixed-fps 60 --resolution 1280x720 --script res://tests/hit_review.gd -- OUTDIR
const TOUCH := 0.32 # Blade to bone: the armour around a bone is at least this thick.
var _out := "/tmp/out"
var _player
var _enemy
var _view: Vector2
var _failed := false
var _drawn := DisplayServer.get_name() != "headless"
var _voices: Array = []
var _touched := 0
var _ghosts := 0
var _missed := 0
var _strikes := 0
var _silent := 0
var _spoken := 0

func _initialize() -> void:
	call_deferred("_run")

func _step(count: int = 1) -> void:
	for i in count:
		await physics_frame
		await process_frame

func _shot(name: String) -> void:
	if not _drawn:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_out.path_join(name + ".jpg"), 0.9)

func _check(ok: bool, what: String) -> void:
	print("CHECK %s %s" % ["ok" if ok else "FAILED", what])
	_failed = _failed or not ok

func _tap(at: Vector2) -> void:
	for down in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 7
		touch.position = at
		touch.pressed = down
		root.push_input(touch, true)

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
	for i in 500:
		if _player._sword_time <= 0.0 and _player._shot_timer <= 0.0 and not _player._zhao._native_action:
			break
		await _step()
	await _step(80)
	_player.global_position = _enemy.home + Vector3(0, 0.05, 5.0)
	_enemy.global_position = _enemy.home
	_enemy._enter("idle")
	_enemy.hp = _enemy.max_hp
	_enemy.cooldown = 0.0
	_enemy.lash_cooldown = 1000.0 if _drawn else 2.5
	_player.health = _player.max_health
	_player._sounds._voice.stop()
	await _step(4)

func _gap() -> float:
	var offset: Vector3 = _enemy.global_position - _player.global_position
	return Vector2(offset.x, offset.z).length()

# Shortest way from the drawn blade to any bone of the enemy.
func _blade_gap() -> float:
	var grip: Vector3 = _player._zhao.sword_grip_position()
	var tip: Vector3 = _player._zhao.sword_tip_position()
	tip += (tip - grip) * 0.1
	var best := INF
	var rig: Skeleton3D = _enemy.skeleton
	for bone in rig.get_bone_count():
		var point: Vector3 = rig.global_transform * rig.get_bone_global_pose(bone).origin
		best = minf(best, point.distance_to(Geometry3D.get_closest_point_to_segment(point, grip, tip)))
	return best

# Plays one input and reports every strike: touched by the blade, damaged or not.
func _watch(label: String, on_tick: Callable, ticks: int, shots: Array = []) -> Array:
	var strikes: Array = []
	var clip := ""
	var serial := 0
	var hp: float = _enemy.hp
	_voices.clear()
	var last_at := 0.0
	for i in ticks:
		on_tick.call(i)
		await _step()
		_player.health = _player.max_health
		var now: String = _player._zhao.action_clip()
		var at: float = _player._zhao.action_position()
		var times: Array = []
		if _player.SKILL_BEATS.has(now):
			times = _player.SKILL_BEATS[now]
		elif _player.ATTACK_TIMING.has(now):
			times = _player.ATTACK_TIMING[now].strikes
		if times.is_empty():
			clip = ""
		elif now != clip or at < last_at:
			clip = now
			serial = strikes.size()
			for n in times.size():
				strikes.append({"clip": now, "n": n + 1, "near": INF, "dealt": 0.0, "gap": 0.0, "at": 0.0, "tip": 0.0})
		last_at = at
		if not times.is_empty():
			var n := 0
			while n < times.size() - 1 and at >= (times[n] + times[n + 1]) * 0.5:
				n += 1
			var strike: Dictionary = strikes[serial + n]
			if _player._sword_trail.strength > 0.0:
				var near := _blade_gap()
				if near < strike.near:
					strike.near = near
					strike.at = at
			if at >= times[n] and strike.gap == 0.0:
				strike.gap = _gap()
				var tip: Vector3 = _player._zhao.sword_tip_position() - _enemy.global_position
				strike.tip = Vector2(tip.x, tip.z).length()
				if [now, n + 1] in shots:
					await _step(4)
					await _shot("%s_%s_%d" % [label, now.trim_prefix("Attack_"), n + 1])
			if _enemy.hp < hp:
				strike.dealt += hp - _enemy.hp
		hp = _enemy.hp
	# One line per attack started, before its first strike lands.
	for step in _player.ATTACK_TIMING:
		if not step.begins_with("Attack_Normal"):
			continue
		var first: float = _player.ATTACK_TIMING[step].strikes[0]
		var swings: int = strikes.filter(func(s): return s.clip == step and s.n == 1 and s.gap > 0.0).size()
		var heard: Array = _voices.filter(func(v): return v[1] == step and v[0].begins_with("Attack") and v[2] <= first)
		if swings > 0:
			_spoken += mini(swings, heard.size())
			_silent += maxi(0, swings - heard.size())
			print("  VOICE %s: %d swings, %s" % [step, swings, heard.map(func(v): return "%s@%.2f" % [v[0], v[2]])])
	for strike in strikes:
		var touched: bool = strike.near < TOUCH
		_strikes += 1
		_touched += 1 if touched else 0
		_missed += 1 if strike.dealt == 0.0 else 0
		var ghost: bool = touched and strike.dealt == 0.0
		_ghosts += 1 if ghost else 0
		print("  %s %s %s#%d gap %.2f blade-bone %.2f at %.2f tip %.2f dealt %.1f" % ["GHOST" if ghost else ("miss " if strike.dealt == 0.0 else "hit  "), label, strike.clip, strike.n, strike.gap, strike.near, strike.at, strike.tip, strike.dealt])
	return strikes

func _total(title: String) -> void:
	print("TOTAL %s: %d strikes, %d touch the body, %d of those without damage, %d without damage in all" % [title, _strikes, _touched, _ghosts, _missed])
	_check(_strikes > 0 and _touched > 0, "%s: strikes were measured" % title)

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
	_player._sounds.played.connect(func(sound, clip, at): _voices.append([sound, clip, at]))
	var atk: Vector2 = _player.sword_button_center(_view)
	var mash := func(i: int) -> void:
		if i % 7 == 0 and i < 300:
			_tap(atk)

	# Whole chains by mashing, the stick untouched.
	for try in [[1.8, 0.4]] if _drawn else [[1.4, 0.0], [1.8, 0.0], [2.2, 0.6], [2.8, -0.6], [3.5, 0.3], [4.2, 0.0], [5.0, 0.5], [2.0, 2.4], [1.6, PI]]:
		await _calm()
		_stand(try[0], try[1])
		_voices.clear()
		await _watch("mash_%.1fm_%.0f" % [try[0], rad_to_deg(try[1])], mash, 440, [["Attack_Normal_04", 2], ["Attack_Normal_05", 4]])
	_total("combo, stick free")
	_check(_silent == 0 and _spoken > 0, "every combo step has her voice (%d of %d silent)" % [_silent, _spoken + _silent])
	_check(_ghosts == 0, "combo: every slash that touches the body deals damage (%d of %d do not)" % [_ghosts, _touched])
	_check(_missed <= _strikes * 0.04, "combo: %d of %d strikes miss" % [_missed, _strikes])

	# The thumb stays on the stick, at some angle to the enemy.
	_strikes = 0; _touched = 0; _ghosts = 0; _missed = 0
	if not _drawn:
		for off in [0.0, 0.7, -0.7, 1.3, -1.3]:
			await _calm()
			_stand(2.4)
			var push := func(i: int) -> void:
				var to: Vector3 = (_enemy.global_position - _player.global_position)
				to = Vector3(to.x, 0, to.z).normalized().rotated(Vector3.UP, off)
				to = Basis(Vector3.UP, _player._yaw).inverse() * to
				_player.set_move_input(Vector2(to.x, to.z))
				mash.call(i)
			await _watch("stick_%.0f" % rad_to_deg(off), push, 440)
		_total("combo, stick held")
		_check(_ghosts == 0, "stick held: every slash that touches deals damage (%d of %d do not)" % [_ghosts, _touched])
		_check(_missed <= _strikes * 0.04, "stick held: %d of %d strikes miss" % [_missed, _strikes])

	_check(_silent == 0, "stick held too: %d of %d steps silent" % [_silent, _spoken + _silent])

	# SKILL and ULT, blade by blade, and the slam that ends ULT.
	for skill in [["SKILL", _player.skill_button_center(_view), 110], ["ULT", _player.ult_button_center(_view), 330]]:
		_strikes = 0; _touched = 0; _ghosts = 0; _missed = 0
		var slams := 0
		var tries := 0
		for try in [[2.4, 0.5]] if _drawn else [[1.6, 0.0], [2.2, 0.6], [3.0, -0.6], [4.0, 0.3], [5.0, 0.0], [2.0, PI]]:
			await _calm()
			_stand(try[0], try[1])
			var press := func(i: int) -> void:
				if i == 1:
					_player.energy = 1.0
					_tap(skill[1])
			var strikes: Array = await _watch("%s_%.1fm_%.0f" % [skill[0], try[0], rad_to_deg(try[1])], press, skill[2], [["Attack_Special_01", 2], ["SwitchIn_Attack_Ex", 3], ["SwitchIn_Attack_Ex", 5]])
			tries += 1
			slams += 1 if strikes[-1].dealt > 0.0 else 0
		_total(skill[0])
		_check(_ghosts == 0, "%s: every slash that touches deals damage (%d of %d do not)" % [skill[0], _ghosts, _touched])
		_check(slams == tries, "%s: its last blow deals damage in %d of %d" % [skill[0], slams, tries])
	print("HIT_REVIEW_FAILED" if _failed else "HIT_REVIEW_OK")
	quit(1 if _failed else 0)
