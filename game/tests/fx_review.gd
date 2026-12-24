extends SceneTree
## Zhao's sounds and attack effects in the real scene, through the real buttons:
## every file loads, each swing and hit sound falls on its strike, misses stay
## silent, the players never pile up, and what the effects cost to draw.
## godot --path game --fixed-fps 60 --resolution 1280x720 --script res://tests/fx_review.gd -- OUTDIR
# Loudest moment inside each swing file, measured from the files themselves.
const PEAKS := {
	"Skill_Attack_Rush_1": 0.13, "Skill_Attack_Rush_2": 0.12, "Skill_Attack_Rush_3": 0.03,
	"Skill_Attack_AssaultAid_1": 0.13, "Skill_Attack_AssaultAid_2": 0.15, "Skill_Attack_AssaultAid_3": 0.25,
	"Skill_SwitchIn_Attack_Ex_Start_v2": 1.46, # Measured from where playback starts.
	"Skill_SwitchIn_Attack_Ex_1": 0.06, "Skill_SwitchIn_Attack_Ex_2": 0.04, "Skill_SwitchIn_Attack_Ex_3": 0.07,
	"Skill_SwitchIn_Attack_Ex_4": 0.14, "Skill_SwitchIn_Attack_Ex_5": 0.06,
}
var _out := "/tmp/out"
var _player
var _enemy
var _sounds
var _view: Vector2
var _failed := false
var _heard: Array = []
var _drawn := DisplayServer.get_name() != "headless"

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

func _touch(at: Vector2, down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = 7
	touch.position = at
	touch.pressed = down
	root.push_input(touch, true)

func _stand(distance: float) -> void:
	var away: Vector3 = _enemy.global_basis.z
	_player.global_position = _enemy.global_position + away * distance + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player._visual.rotation.y = atan2(-away.x, -away.z)
	_player._yaw = atan2(away.x, away.z) + 0.5
	_player._pitch = -0.28
	_player._update_camera()

func _quiet() -> void:
	for i in 400:
		if _player._sword_time <= 0.0 and _player._shot_timer <= 0.0 and not _player._zhao._native_action and _player._sword_vfx.is_idle():
			break
		await _step()
	await _step(80)
	_enemy.hp = _enemy.max_hp
	_player.health = _player.max_health
	_sounds._voice.stop()
	_heard.clear()

func _times(prefix: String) -> Array:
	return _heard.filter(func(e): return e[0].begins_with(prefix))

func _in_sync(clip: String, strikes: Array) -> void:
	for entry in _heard:
		if entry[1] != clip or not PEAKS.has(entry[0]):
			continue
		var loud: float = entry[2] + PEAKS[entry[0]]
		var gap := INF
		for strike in strikes:
			gap = minf(gap, absf(loud - strike))
		_check(gap <= 0.035, "%s peaks at %.3f s of %s, %.0f ms from a strike" % [entry[0], loud, clip, gap * 1000.0])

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
	_sounds = _player._sounds
	_sounds.played.connect(func(sound, clip, at): _heard.append([sound, clip, at]))
	_enemy.max_hp = 5000.0
	_enemy.set_physics_process(false)
	var missing := 0
	for sound in _sounds.TRIM:
		if _sounds._stream(sound) == null or _sounds._streams[sound].get_length() < 0.15:
			missing += 1
	_check(missing == 0 and _sounds._waiting.is_empty(), "%d sounds load from raw files" % _sounds.TRIM.size())
	await _quiet()

	var calls_idle := 0.0
	var calls_most := 0.0
	var most := 0
	# Every combo step on an enemy, then the same button in the open air.
	_stand(1.75)
	await _step(60)
	calls_idle = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	for hit in 5:
		_stand(1.75)
		_heard.clear()
		_sounds._voice.stop() # Audio runs on the real clock, the test much faster.
		_touch(_player.sword_button_center(_view), true)
		_touch(_player.sword_button_center(_view), false)
		var strikes: Array = _player.ATTACK_TIMING["Attack_Normal_%02d" % (hit + 1)].strikes
		var hp: float = _enemy.hp
		var hits := 0
		var seen := 0
		var since := 100
		for i in 140 if hit < 4 else 110:
			await _step()
			calls_most = maxf(calls_most, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			most = maxi(most, _sounds.active_players())
			if _enemy.hp < hp:
				hp = _enemy.hp
				hits += 1
			if _player._sword_strikes != seen:
				seen = _player._sword_strikes
				since = 0
			since += 1
			if since in [1, 4, 8, 13]:
				await _shot("1%d_combo_s%d_f%02d" % [hit + 1, seen, since])
			if hit == 4 and seen == 4 and since in [20, 28, 36]:
				await _shot("1%d_combo_s%d_f%02d" % [hit + 1, seen, since])
			if hit < 4 and i > 4 and _player._sword_time <= 0.0:
				break
		var sounds := _times("Impact_Attack_Normal")
		_check(hits > 0 and sounds.size() == hits, "step %d: %d hits, %d hit sounds" % [hit + 1, hits, sounds.size()])
		for entry in sounds:
			var gap := INF
			for strike in strikes:
				gap = minf(gap, absf(entry[2] - strike))
			_check(gap <= 0.035, "step %d hit sound %.0f ms from its strike" % [hit + 1, gap * 1000.0])
	_check(_times("AttackCharge_2").size() >= 1, "the closing step has her shout")
	_check(_times("Impact_Attack_Counter_3").size() == 1, "the crystals have their sound")
	await _quiet()
	_stand(9.0)
	_touch(_player.sword_button_center(_view), true)
	_touch(_player.sword_button_center(_view), false)
	await _step(50)
	_check(_times("Impact").is_empty(), "a missed slash plays no hit sound")

	# Dash, then the attack out of the dash.
	await _quiet()
	_stand(4.2)
	_player.set_move_input(Vector2(-sin(0.5), -cos(0.5)))
	await _step(4)
	_touch(_player.evade_button_center(_view), true)
	_touch(_player.evade_button_center(_view), false)
	await _step(8)
	_check(_times("Skill_Attack_Counter_3").size() == 1, "the dash has its quiet sound")
	_touch(_player.sword_button_center(_view), true)
	_touch(_player.sword_button_center(_view), false)
	for i in 34:
		await _step()
		if i in [9, 13, 18, 24, 30]:
			await _shot("2_rush_f%02d" % i)
	_player.set_move_input(Vector2.ZERO)
	_check(_times("AttackRush").size() == 1 and _times("Skill_Attack_Rush").size() == 3, "the dash attack speaks once and has its three swings")
	_in_sync("Attack_Rush", _player.ATTACK_TIMING["Attack_Rush"].strikes)

	for skill in [["skill", _player.skill_button_center(_view), "Attack_Special_01", "AttackCounter_2", 80], ["ult", _player.ult_button_center(_view), "SwitchIn_Attack_Ex", "", 300]]:
		await _quiet()
		_stand(2.0)
		_heard.clear()
		var hp: float = _enemy.hp
		_player.energy = 1.0
		var impacts: int = _player.impacts
		var frozen := 0
		_touch(skill[1], true)
		await _step(3)
		_touch(skill[1], false)
		for i in int(skill[4]):
			await _step()
			calls_most = maxf(calls_most, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			most = maxi(most, _sounds.active_players())
			frozen += 1 if Engine.time_scale < 0.1 else 0
			if i % 4 == 0 and (skill[0] == "ult" or i < 45):
				await _shot("%d_%s_f%03d" % [3 if skill[0] == "skill" else 4, skill[0], i])
		_check(hp - _enemy.hp >= 12.0, "%s hurts with every slash (%.1f)" % [skill[0], hp - _enemy.hp])
		_check(_player._skill_beat == _player.SKILL_BEATS[skill[2]].size(), "%s shows all its slashes" % skill[0])
		_in_sync(skill[2], _player.SKILL_BEATS[skill[2]])
		if skill[0] == "skill":
			_check(_times("AttackCounter_2").size() == 1 and _times("Impact_Attack_AssaultAid").size() >= 1, "SKILL has voice and hit sound")
		else:
			_check(_times("QTE").size() + _times("SwitchInAttack").size() == 1, "ULT has one line")
			_check(_times("Skill_SwitchIn_Attack_Ex").size() == 6, "ULT has its opening and five swings")
			var land := _times("Impact_SwitchIn_Attack_Ex_1")
			_check(land.size() == 1 and absf(land[0][2] - 1.53) < 0.035, "ULT lands with its big ice sound")
			_check(_times("suara-ulti-zao-sayatan").size() == 1 and _times("suara-ulti-zao-akhir").size() == 1 and _times("yanagi").is_empty(), "ULT has its slashes and its boom")
			_check(_player.impacts == impacts + 1 and frozen > 30 and frozen < 45 and Engine.time_scale == 1.0, "%d frames of black and white" % frozen)
			_check(_times("Impact_SwitchIn_Attack_3").size() == 1, "the crystals shatter aloud")
		for entry in _heard:
			print("  HEARD %s %s %.3f" % entry)

	# The end of ULT from the side: the rows run on ahead of her.
	await _quiet()
	_enemy.remove_from_group("targetable_enemies")
	_stand(9.0)
	_player._visual.rotation.y += PI
	_player._yaw += PI * 0.5 - 0.5
	_player.energy = 1.0
	_touch(_player.ult_button_center(_view), true)
	_touch(_player.ult_button_center(_view), false)
	for i in 320:
		await _step()
		if _player.impact_age < INF and i % 4 == 0:
			await _shot("6_baris_f%03d" % i)
	_check(_player._sword_vfx.is_idle() and _player._row.is_empty(), "the rows melt away")
	_enemy.add_to_group("targetable_enemies")

	# ATK held: the charge attack, from standing and out of a combo.
	for combo in [false, true]:
		await _quiet()
		_stand(2.6)
		_heard.clear()
		_player.energy = 0.0
		var hp: float = _enemy.hp
		var charges: int = _player.charges
		var began := 0
		var ended := 0
		var frozen_floor := false
		_touch(_player.sword_button_center(_view), true)
		for i in 260:
			if i == (70 if combo else 45):
				_touch(_player.sword_button_center(_view), false)
			await _step()
			most = maxi(most, _sounds.active_players())
			frozen_floor = frozen_floor or _player._sword_vfx._floor.visible
			if began == 0 and _player.charges > charges:
				began = i
			if began > 0 and ended == 0 and _player._sword_time <= 0.0:
				ended = i
			if not combo and began > 0 and ended == 0 and (i - began) % 5 == 0:
				await _shot("5_charge_f%03d" % (i - began))
		_check(_player.charges == charges + 1 and began < 45, "ATK held for %.2f s charges once" % (began / 60.0))
		_check(ended - began > 90 and ended - began < 190, "the charge attack takes %.2f s" % ((ended - began) / 60.0))
		_check(hp - _enemy.hp >= 20.0 and _player.energy > 0.15, "it deals %.0f and gives %.2f energy" % [hp - _enemy.hp, _player.energy])
		_check(frozen_floor and _player._heat == 0.0 and _times("yanagi").size() >= 8, "the floor freezes, the blade cools down, %d swings heard" % _times("yanagi").size())
		for entry in _heard:
			print("  HEARD %s %s %.3f" % entry)

	# A dash cuts the long ULT sound.
	await _quiet()
	_stand(6.0)
	_player.energy = 1.0
	_touch(_player.ult_button_center(_view), true)
	_touch(_player.ult_button_center(_view), false)
	await _step(30)
	_touch(_player.evade_button_center(_view), true)
	_touch(_player.evade_button_center(_view), false)
	await _step(3)
	var bed := false
	for node in _sounds._sfx:
		bed = bed or (node.playing and node.stream == _sounds._streams["Skill_SwitchIn_Attack_Ex_Start_v2"])
	_check(not bed, "a dash cuts the long ULT sound")

	# Hurt, death, the rare idle line, and the player cap under a flood.
	await _quiet()
	_player.receive_enemy_damage(10.0)
	_check(_times("Impact_Attack_Counter_4").size() == 1, "being hit has a quiet sound and no voice")
	await _step(60)
	_sounds._voice.stop()
	_heard.clear()
	_player.receive_enemy_damage(99999.0)
	await _step(20)
	_check(_times("Death").size() == 1, "death has one voice")
	await _step(400)
	_sounds._voice.stop()
	_heard.clear()
	for i in 60 * 26:
		_sounds.rest(true, 1.0 / 60.0)
	_check(_times("Idle_v").size() == 1, "one idle line after 25 calm seconds")
	_sounds.rest(false, 0.016)
	_check(_times("Idle_End").size() == 1, "setting off cuts it")
	for i in 200:
		_sounds.play(_sounds.HIT_COMBO)
	_check(_sounds.active_players() <= 11 and _sounds.get_child_count() == 11, "never more than 11 players")
	print("COST idle %d draw calls, busiest frame %d; most players at once %d" % [calls_idle, calls_most, most])
	print("FX_REVIEW_FAILED" if _failed else "FX_REVIEW_OK")
	quit(1 if _failed else 0)
