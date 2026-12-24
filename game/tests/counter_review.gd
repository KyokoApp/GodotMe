extends SceneTree
## Parry, counter and perfect dodge against every kind of enemy, through the real
## buttons: what counts as in time, what does not, and that the slow motion ends.
## Only the frames that are saved are drawn in 3D.
## godot --path game --fixed-fps 60 --resolution 1920x864 --script res://tests/counter_review.gd -- OUTDIR
const HIT := 8.0 # A whole combo step.
var _out := "/tmp/out"
var _player
var _enemy
var _hud
var _view: Vector2
var _failed := false
var _sounds: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _step(count: int = 1) -> void:
	for i in count:
		await physics_frame
		await process_frame

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	root.disable_3d = false
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_out.path_join(name + ".jpg"), 0.9)
	root.disable_3d = true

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

func _attack() -> void:
	_tap(_player.sword_button_center(_view))

func _evade() -> void:
	_tap(_player.evade_button_center(_view))

# Everybody at rest, she in front of the enemy with the camera on both.
func _reset(distance: float, turn := 0.55) -> void:
	for i in 500:
		if _player._sword_time <= 0.0 and _player._shot_timer <= 0.0 and not _player._zhao._native_action:
			break
		await _step()
	_player._end_tricks()
	_player._cancel_sword()
	_player._slow_rest = 0.0
	_player._evade_cooldown = 0.0
	_player.health = _player.max_health
	_enemy.hp = _enemy.max_hp
	_enemy.global_position = _enemy.home
	_enemy.cooldown = 1000.0
	if _enemy.get("state") != null:
		_enemy._armour = 0.0
		_enemy._staggers = 0
		_enemy.set("lash_cooldown", 1000.0)
		_enemy._enter("idle")
	else:
		_enemy.attack_time = 0.0
		_enemy._daze = 0.0
	var away := Vector3(sin(_enemy.rotation.y), 0.0, cos(_enemy.rotation.y))
	_player.global_position = _enemy.global_position + away * distance + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player._visual.rotation.y = atan2(-away.x, -away.z)
	_player._yaw = atan2(away.x, away.z) + turn
	_player._pitch = -0.24
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()
	await _step(40)
	_player._damage_invulnerability = 0.0
	_player._attack_quiet = 10.0
	_player._sounds._voice.stop() # Undrawn, the game outruns the sound card.
	_sounds.clear()

func _strike(kind: String, distance: float) -> void:
	match kind:
		"slam":
			_enemy._start("Attack_L")
		"tail":
			_enemy._start("Range_Attack")
		"blade":
			_enemy._queue = ["Attack_01_01", "Attack_01_02", "Attack_01_03"]
			_enemy._strike_next(distance, 0.1)
		"leap":
			_enemy._queue = ["Attack_03"]
			_enemy._strike_next(distance, 0.1)
		"scratch":
			_enemy.attack_time = 1.0
			_enemy.attack_done = false
			_enemy._play("Zombie_Scratch", false)

# Runs until the blow is `left` seconds away.
func _wait_blow(left: float) -> bool:
	for i in 200:
		if _enemy.blow_in() <= left:
			return true
		await _step()
	return false

func _heard(part: String) -> bool:
	return _sounds.any(func(sound: String) -> bool: return sound.begins_with(part))

func _parry_and_counter(who: String, kind: String, distance: float) -> void:
	var label := "%s %s" % [who, kind]
	await _reset(distance)
	_strike(kind, distance)
	var flashes: int = _player._threat_flash.flashes
	await _wait_blow(0.42)
	await _step(2)
	_check(_player._threat_flash.flashes == flashes + 1 and _player._threat_flash.last_lead > 0.20, "%s: a flash %.2f s ahead" % [label, _player._threat_flash.last_lead])
	await _shot("%s_%s_0_kilat" % [who, kind])
	var coming := await _wait_blow(0.22)
	var parries: int = _player.parries
	if kind == "slam":
		await _shot("%s_%s_0_datang" % [who, kind])
	_attack()
	_check(coming and _player._zhao.action_clip() == "ParryAid_Start", "%s: ATK in time braces" % label)
	var from: Vector3 = _enemy.global_position
	for i in 40:
		await _step()
		if _player.parries > parries:
			break
	_check(_player.parries == parries + 1 and _player.health == _player.max_health, "%s: parried, no damage (%.0f)" % [label, _player.max_health - _player.health])
	_check(_player._zhao.action_clip() == "ParryAid_H" and _heard("Parry_2") and _heard("parry_aid_heavy_sword_hit_1"), "%s: recoil clip, voice and clash" % label)
	await _step(2)
	await _shot("%s_%s_1_parry" % [who, kind])
	_check(_player._sword_vfx._large.flash.visible, "%s: ice flash" % label)
	await _step(14)
	var pushed := from.distance_to(_enemy.global_position)
	var open: bool = _enemy.state == "hit" if _enemy.get("state") != null else _enemy._daze > 1.0
	_check(open and (pushed > 0.35 or kind == "tail"), "%s: it reels, open, pushed %.2f m" % [label, pushed])
	_check(_player.counter_share() > 0.0 and _hud._had_marks, "%s: the hint is on" % label)
	await _step(6)
	await _shot("%s_%s_2_isyarat" % [who, kind])
	_player.health = _player.max_health
	var gap: float = _player._flat_offset(_enemy).length()
	var before: float = _enemy.hp
	_enemy.max_hp += 200.0 # Survives, so the whole counter can be measured.
	_enemy.hp += 200.0
	before = _enemy.hp
	var counters: int = _player.counters
	_attack()
	_check(_player.counters == counters + 1 and _player._sword_clip == "Attack_Counter_01", "%s: the next ATK counters" % label)
	var biggest := 0.0
	var heavy := false
	var last := before
	var highest := 0.0
	for i in 75:
		await _step()
		highest = maxf(highest, _player._zhao.sword_grip_position().y - _player.global_position.y)
		if _enemy.hp < last:
			biggest = maxf(biggest, last - _enemy.hp)
			last = _enemy.hp
		if i in [8, 21, 43, 52]:
			for number in _hud._damage:
				heavy = heavy or number.heavy and number.text == str(roundi(_player.COUNTER_HITS[2] * _hud.DAMAGE_DISPLAY))
			await _shot("%s_%s_3_counter_%02d" % [who, kind, i])
	_check(before - last > HIT and biggest > HIT, "%s: counter from %.1f m deals %.0f, slam %.0f" % [label, gap, before - last, biggest])
	_check(heavy and _heard("AttackCounter_1") and _heard("Skill_Attack_Counter") and _heard("Impact_Attack_Counter_6"), "%s: large number and its sounds" % label)
	_check(_player._flat_offset(_enemy).length() < 3.2 and highest < 4.2, "%s: she ends beside it, highest %.1f m" % [label, highest])
	_check(_player.health == _player.max_health and Engine.time_scale == 1.0, "%s: unhurt, normal pace" % label)
	_enemy.max_hp -= 200.0
	_enemy.hp = _enemy.max_hp

func _dodge(who: String, kind: String, distance: float, stick: Vector2) -> void:
	var label := "%s %s" % [who, kind]
	await _reset(distance)
	_strike(kind, distance)
	await _wait_blow(0.2)
	var count: int = _player.slowmos
	_player.set_move_input(stick)
	_evade()
	_check(_player.slowmos == count + 1 and Engine.time_scale < 0.3, "%s: a dodge in time slows the world" % label)
	_check(_heard("Skill_SwitchIn_Attack_5") and _heard("Guard"), "%s: its own sound" % label)
	var clock: float = _enemy.clock if _enemy.get("clock") != null else -_enemy.attack_time
	var place: Vector3 = _player.global_position
	await _step(4)
	await _shot("%s_%s_5_hindar_a" % [who, kind])
	await _step(14)
	_player.set_move_input(Vector2.ZERO)
	await _shot("%s_%s_5_hindar_b" % [who, kind])
	var passed: float = (_enemy.clock if _enemy.get("clock") != null else -_enemy.attack_time) - clock
	_check(passed < 0.1 and place.distance_to(_player.global_position) > 1.0, "%s: 0.3 s of hers are %.2f s for it, she moved %.1f m" % [label, passed, place.distance_to(_player.global_position)])
	_check(_hud._frost.visible, "%s: ice on the edges of the screen" % label)
	var before: float = _enemy.hp
	_enemy.hp += 100.0
	before = _enemy.hp
	var counters: int = _player.counters
	_attack()
	_check(_player.counters == counters + 1, "%s: ATK in slow motion counters" % label)
	var pace: Array[float] = []
	for i in 110:
		await _step()
		pace.append(Engine.time_scale)
		if i in [10, 43]:
			await _shot("%s_%s_6_counter_%02d" % [who, kind, i])
	_check(before - _enemy.hp > HIT, "%s: that counter deals %.0f" % [label, before - _enemy.hp])
	var ended := pace.find(1.0)
	var jump := 0.0
	for i in range(1, pace.size()):
		jump = maxf(jump, pace[i] - pace[i - 1])
	_check(ended > 40 and ended < 80 and pace[-1] == 1.0 and jump < 0.1, "%s: back to normal %.2f s after the dodge, largest jump %.2f" % [label, (ended + 19) / 60.0, jump])
	_check(not _hud._frost.visible and _player.health == _player.max_health, "%s: the ice is gone, no damage" % label)
	_enemy.hp = _enemy.max_hp

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _step(150)
	_player = scene.find_child("Player", true, false)
	_hud = scene.find_child("TouchOverlay", true, false)
	_view = root.get_visible_rect().size
	root.disable_3d = DisplayServer.get_name() != "headless"
	_player._sounds.played.connect(func(sound: String, _clip: String, _at: float) -> void: _sounds.append(sound))
	var world: Node = scene.find_child("Dullahan", true, false).get_parent()
	for other in world.get_children():
		if other.name.begins_with("AreaSkeleton") and other.name != "AreaSkeleton1":
			other.free()
	var machine: Node3D = world.get_node("ComplexCorrupted")
	var skeleton: Node3D = world.get_node("AreaSkeleton1")
	var knight: Node3D = world.get_node("Dullahan")

	# The machine: slam and tail.
	skeleton.set_physics_process(false)
	skeleton.remove_from_group("targetable_enemies")
	_enemy = machine
	await _parry_and_counter("mesin", "slam", 2.0)
	await _parry_and_counter("mesin", "tail", 6.0)

	# Out of time: the blow lands. Armour keeps her own swing from stopping it.
	await _reset(2.0)
	_enemy._armour = 100.0
	_strike("slam", 2.0)
	await _wait_blow(0.5)
	var parries: int = _player.parries
	_attack()
	await _step(12)
	_attack() # A second try for the same blow is too hasty.
	await _step(40)
	_check(_player.parries == parries and _player.health < _player.max_health, "ATK half a second early: hit for %.0f" % (_player.max_health - _player.health))
	await _reset(2.0)
	_enemy._armour = 100.0
	_strike("slam", 2.0)
	await _wait_blow(0.2)
	_player._visual.rotation.y += PI
	_attack()
	await _step(30)
	_check(_player.parries == parries and _player.health < _player.max_health, "with her back to it: hit")
	for beat in [8, 14, 30]:
		var hurt := 0
		await _reset(2.0)
		for i in 720:
			_enemy._armour = 100.0
			_enemy.hp = _enemy.max_hp
			_enemy.cooldown = minf(_enemy.cooldown, 0.5)
			if _enemy.state == "idle":
				_enemy._enter("chase")
			if i % beat == 0:
				_attack()
			if _player.health < _player.max_health:
				hurt += 1
				_player.health = _player.max_health
			await _step()
		_check(_player.parries == parries and hurt >= 2, "ATK every %.2f s for 12 s: no parry, %d blows landed" % [beat / 60.0, hurt])

	# Nothing to parry or to dodge: plain attack, plain dodge.
	await _reset(2.0)
	_attack()
	_check(_player._sword_clip == "Attack_Normal_01" and _player._sword_time > 0.0, "ATK with nobody striking is the combo")
	await _reset(2.0)
	_evade()
	await _step(10)
	_check(_player.slowmos == 0 and Engine.time_scale == 1.0, "a dodge with nobody striking slows nothing")
	await _reset(6.0)
	_strike("slam", 6.0)
	await _step(36)
	_evade()
	await _step(10)
	_check(_player.slowmos == 0 and _player.health == _player.max_health, "nor does a dodge far from the blow")

	await _dodge("mesin", "slam", 2.0, Vector2.ZERO)
	await _dodge("mesin", "tail", 5.5, Vector2(0.0, -1.0))
	# Again at once: safe, but the world keeps its pace until it has rested.
	await _reset(2.0)
	_player._slow_rest = 2.0
	_strike("slam", 2.0)
	await _wait_blow(0.25)
	var slowmos: int = _player.slowmos
	_evade()
	await _step(30)
	_check(_player.slowmos == slowmos and _player.health == _player.max_health and Engine.time_scale == 1.0, "a second one too soon: safe, without slow motion")
	# Nothing may leave the world slow.
	for way in ["home", "wardrobe", "again"]:
		await _reset(2.0)
		_strike("slam", 2.0)
		await _wait_blow(0.2)
		_evade()
		await _step(5)
		var slow: bool = Engine.time_scale < 0.3
		if way == "home":
			_player.return_home()
		elif way == "wardrobe":
			_player.set_wardrobe_open(true)
			_player.set_wardrobe_open(false)
		else:
			await _step(100)
		_check(slow and Engine.time_scale == 1.0, "slow motion is over after: %s" % way)
	# An answer that never came: the window closes, ATK is the combo again.
	await _reset(2.0)
	_strike("slam", 2.0)
	await _wait_blow(0.2)
	_attack()
	await _step(130)
	_check(_player.counter_share() == 0.0, "the window closes")
	_player._attack_quiet = 10.0
	_attack()
	_check(_player._sword_clip == "Attack_Normal_01", "then ATK opens the combo")

	# The knight in its arena.
	await _reset(2.0)
	_enemy = knight
	await _parry_and_counter("dullahan", "blade", 2.6)
	await _parry_and_counter("dullahan", "leap", 6.0)
	await _dodge("dullahan", "blade", 2.6, Vector2(-1.0, 0.0))

	# A skeleton. It has no clip for being hit, so it leans back.
	_enemy = skeleton
	skeleton.set_physics_process(true)
	skeleton.add_to_group("targetable_enemies")
	machine.set_physics_process(false)
	machine.remove_from_group("targetable_enemies")
	await _parry_and_counter("tengkorak", "scratch", 1.3)
	await _dodge("tengkorak", "scratch", 1.3, Vector2.ZERO)

	print("COUNTER_REVIEW_%s" % ("FAILED" if _failed else "OK"))
	quit(1 if _failed else 0)
