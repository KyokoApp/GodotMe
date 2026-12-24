extends SceneTree
## Dullahan on its post in the real arena: guarding, chase, every attack with its
## damage and sounds, counter, revenge, Zhao's combo/SKILL/ULT through the real
## buttons, death, return and giving up. Ends with the effects of the other
## monster. Only the frames that are saved are drawn in 3D.
## godot --path game --fixed-fps 60 --resolution 1280x720 --script res://tests/dullahan_review.gd -- OUTDIR
var _out := "/tmp/out"
var _player
var _enemy
var _view: Vector2
var _failed := false
var _heard := {}
var _most := 0

func _initialize() -> void:
	call_deferred("_run")

func _step(count: int = 1) -> void:
	for i in count:
		await physics_frame
		await process_frame
		if _enemy != null:
			_most = maxi(_most, _enemy.sounds.active_players())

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

func _touch(at: Vector2, down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = 7
	touch.position = at
	touch.pressed = down
	root.push_input(touch, true)

# She stands in front of it, the camera looks at both from the side.
func _stand(distance: float, turn := 0.9) -> void:
	var away: Vector3 = _enemy.global_basis.z
	_player.global_position = _enemy.global_position + away * distance + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player._visual.rotation.y = atan2(-away.x, -away.z)
	_player._yaw = atan2(away.x, away.z) + turn
	_player._pitch = -0.24
	_player._update_camera()

func _wait_free() -> void:
	for i in 400:
		if _player._sword_time <= 0.0 and _player._shot_timer <= 0.0 and not _player._zhao._native_action:
			return
		await _step()

func _calm() -> void:
	_enemy.cooldown = 1000.0
	_enemy._armour = 0.0
	_enemy._staggers = 0
	_enemy._queue.clear()
	_enemy._enter("idle")

func _listen(monster: Node) -> void:
	monster.sounds.played.connect(func(sound: String, _clip: String, at: float) -> void:
		var key: String = "%s / %s" % [monster.name, monster.clip]
		if not _heard.has(key):
			_heard[key] = {}
		_heard[key][sound] = at)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _step(90)
	_player = scene.find_child("Player", true, false)
	_enemy = scene.find_child("Dullahan", true, false)
	_view = root.get_visible_rect().size
	root.disable_3d = DisplayServer.get_name() != "headless"
	var world: Node = _enemy.get_parent()
	var arena: Vector3 = world.place("arena")
	_check(_enemy.animator != null and _enemy.global_position.distance_to(arena + world.ARENA_GUARD) < 0.1, "stands on its post in the arena")
	_check(world.get_node("AreaSkeleton1") != null and world.get_node("ComplexCorrupted") != null, "the enemies of the other area are still there")
	_listen(_enemy)
	for bone in ["Weapon_03"]:
		_check(_enemy.skeleton.find_bone(bone) >= 0, "bone " + bone)
	for clip in _enemy.BLOWS:
		_check(_enemy.animator.has_animation(clip) and _enemy.animator.get_animation(clip).length >= _enemy.BLOWS[clip][0] - 0.05, "clip %s is long enough" % clip)
	_player._damage_invulnerability = 0.0
	_player.global_position = arena + Vector3(1.0, 0.05, 4.6)
	_player._yaw = 0.1
	_player._pitch = -0.16
	_player._visual.rotation.y = PI
	await _step(150)
	_check(_enemy.state == "idle", "guards while she stands at the edge")
	await _shot("01_berjaga")
	var portrait := Camera3D.new()
	portrait.fov = 42.0
	scene.add_child(portrait)
	portrait.global_position = _enemy.global_position + _enemy.global_basis * Vector3(1.6, 1.7, 4.6)
	portrait.look_at(_enemy.global_position + Vector3.UP * 1.35, Vector3.UP)
	portrait.current = true
	await _step(3)
	await _shot("02_model")
	_player._spring.get_child(0).current = true

	# It notices her, comes and strikes by itself.
	_stand(9.0)
	_player.health = _player.max_health
	var from: Vector3 = _enemy.global_position
	var states := {}
	for i in 420:
		await _step()
		states[_enemy.state] = true
		if i == 24:
			await _shot("03_kejar")
	_check(states.has("chase") and states.has("attack") and from.distance_to(_enemy.global_position) > 3.0, "chases and attacks (%s)" % [states.keys()])
	_check(_player.health < _player.max_health, "its attacks hurt her (%.0f of %.0f)" % [_player.health, _player.max_health])

	# Each attack from its own distance, against her standing still.
	for move in _enemy.MOVES.size():
		var plan: Array = _enemy.MOVES[move]
		_calm()
		_enemy.global_position = arena + Vector3(0, 0, -7)
		_enemy.rotation.y = 0.0
		_player.health = _player.max_health
		_player._damage_invulnerability = 0.0
		var far: float = clampf(lerpf(plan[0], plan[1], 0.6), 2.4, 7.5)
		_stand(far, 1.15)
		await _step(2)
		_enemy._queue = plan[2].duplicate()
		_enemy._strike_next(far, 0.1)
		var clips := {}
		var longest := 0.0
		var close := 99.0
		var blows: int = _enemy.vfx.blows
		var seen: int = blows
		var since := -1
		var drawn := false
		for i in 500:
			var before: Vector3 = _enemy.global_position
			await _step()
			longest = maxf(longest, before.distance_to(_enemy.global_position))
			var gap: Vector3 = _player.global_position - _enemy.global_position
			close = minf(close, Vector2(gap.x, gap.z).length())
			if _enemy.state != "attack":
				break
			clips[_enemy.clip] = true
			drawn = drawn or _enemy.vfx.trails[0].is_drawing()
			if _enemy.vfx.blows != seen:
				seen = _enemy.vfx.blows
				since = 0
			elif since >= 0:
				since += 1
			if since == 3:
				await _shot("1%d_%s_%d" % [move, _enemy.clip.to_lower(), seen - blows])
		_check(clips.size() == plan[2].size(), "%s plays through" % [plan[2]])
		_check(_player.health < _player.max_health, "%s from %.1f m hurts her (%.0f)" % [plan[2][0], far, _player.max_health - _player.health])
		_check(seen > blows and drawn, "%s has %d hit effects and a ribbon" % [plan[2][0], seen - blows])
		_check(close > 1.1 and longest < 1.2, "%s keeps its distance (%.2f m, %.2f m a tick)" % [plan[2][0], close, longest])

	# Her combo through the real button.
	await _wait_free()
	_enemy.max_hp = 2000.0
	_enemy.hp = 2000.0
	for hit in 5:
		_calm()
		_player.health = _player.max_health
		_stand(1.7, 1.0)
		var before: float = _enemy.hp
		_touch(_player.sword_button_center(_view), true)
		_touch(_player.sword_button_center(_view), false)
		var reacted := false
		var shot := false
		for i in 150:
			await _step()
			reacted = reacted or _enemy.clip.begins_with("Hit")
			if _enemy.hp < before and not shot:
				shot = true
				await _step(4)
				await _shot("2%d_kena_combo" % (hit + 1))
			if _player._sword_time <= 0.0 and i > 4:
				break
		_check(_enemy.hp < before and reacted, "combo %d lowers its HP (%.1f) and staggers it" % [hit + 1, before - _enemy.hp])
	for button in [["SKILL", _player.skill_button_center(_view)], ["ULT", _player.ult_button_center(_view)]]:
		await _wait_free()
		await _step(40)
		_calm()
		_stand(3.6, 1.0)
		_player.energy = 1.0
		var before: float = _enemy.hp
		_touch(button[1], true)
		await _step(25)
		_touch(button[1], false)
		var shot := false
		for i in 170:
			await _step()
			_player.health = _player.max_health
			if _enemy.hp < before and not shot:
				shot = true
				await _step(4)
				await _shot("26_kena_%s" % button[0].to_lower())
		_check(_enemy.hp <= before - 10.0, "%s hits (%.1f)" % [button[0], before - _enemy.hp])

	# Hitting the raised shield is answered; half HP makes it furious, once.
	await _wait_free()
	_calm()
	_stand(2.6, 1.15)
	_player._damage_invulnerability = 0.0
	_enemy._queue = ["Skill_Charge", "Skill_Attack"]
	_enemy._strike_next(2.6, 0.1)
	await _step(55)
	await _shot("30_perisai")
	_enemy.receive_fireball_hit(4.0, _player, _enemy.global_position + Vector3.UP, -_enemy.global_basis.z)
	_check(_enemy.clip == "Skill_Counter", "a blow on the raised shield is countered")
	await _step(31)
	await _shot("31_counter")
	_check(_player.health < _player.max_health, "the counter hurts her")
	await _step(120)
	_calm()
	_stand(3.2, 1.15)
	_enemy.max_hp = 200.0
	_enemy.hp = 104.0
	_enemy.receive_fireball_hit(8.0, _player, _enemy.global_position + Vector3.UP, -_enemy.global_basis.z)
	_check(_enemy.clip == "Skill_Revenge" and _enemy.angry, "half HP starts its revenge")
	await _step(20)
	await _shot("32_revenge_a")
	await _step(40)
	await _shot("33_revenge_b")
	await _step(110)

	# Death and return, both ways of falling.
	for way in 2:
		_calm()
		_enemy.hp = 8.0
		_stand(3.4, 1.0)
		await _step(4)
		var push: Vector3 = _enemy.global_basis.z * (-1.0 if way == 0 else 1.0)
		_enemy.receive_fireball_hit(8.0, _player, _enemy.global_position + Vector3.UP, push)
		_check(_enemy.dead and _enemy.clip == ["Death_Front", "Death_Back"][way] and not _enemy.is_in_group("targetable_enemies"), "falls (%s)" % _enemy.clip)
		await _step(45)
		if way == 0:
			await _shot("40_mati_a")
		await _step(75)
		await _shot("41_mati_%d" % way)
		await _step(105)
		if way == 0:
			await _shot("42_lenyap")
		_player.health = _player.max_health
		for i in 500:
			await _step()
			if _enemy.state == "born":
				break
		_check(_enemy.state == "born" and _enemy.global_position.distance_to(_enemy.home) < 0.1 and _enemy.hp == _enemy.max_hp, "returns at its post with full HP")
		_stand(5.5, 0.4)
		await _step(26)
		await _shot("43_muncul_%d_a" % way)
		await _step(50)
		await _shot("44_muncul_%d_b" % way)
		await _step(100)
		_check(_enemy.is_in_group("targetable_enemies") and not _enemy.angry, "and can be fought again")
	# She leaves.
	_player.global_position = arena + Vector3(-32, 0.05, 0)
	await _step(700)
	_check(_enemy.state == "idle" and _enemy.global_position.distance_to(_enemy.home) < 0.4, "goes back to its post when she leaves")
	_check(_enemy.vfx.is_idle() and not _enemy.vfx.trails[0].is_drawing(), "no effect is left running")
	_check(_most <= 5, "at most %d of its sounds at once" % _most)

	# The other monster: its new effects and sounds.
	var machine: Node = world.get_node("ComplexCorrupted")
	_listen(machine)
	_enemy = machine
	_player.health = _player.max_health
	_player._damage_invulnerability = 9999.0
	machine.lash_cooldown = 1000.0
	_stand(2.0, 1.15)
	for i in 900:
		await _step()
		if machine.state == "attack" and not states.has(machine.clip) and machine.clock > 0.84:
			states[machine.clip] = true
			await _shot("50_cc_" + machine.clip.to_lower())
		elif machine.state == "attack" and machine.clock > 0.70 and machine.clock < 0.72:
			await _shot("50_cc_ayun_" + machine.clip.to_lower())
		if states.has("Attack_L") and states.has("Attack_R") and machine.state == "chase":
			break
	machine.lash_cooldown = 0.0
	_stand(6.0, 0.9)
	for i in 400:
		await _step()
		if machine.clip == "Range_Attack" and machine.clock > 1.64 and machine.clock < 1.66:
			await _shot("51_cc_ekor")
		if machine._bolt_age > 0.58:
			await _shot("52_cc_bolt")
			break
	await _step(60)
	machine.receive_fireball_hit(8.0, _player, machine.global_position + Vector3.UP, -machine.global_basis.z)
	await _step(60)
	machine.receive_fireball_hit(999.0, _player, machine.global_position + Vector3.UP, -machine.global_basis.z)
	await _step(300)
	await _shot("53_cc_lenyap")
	for i in 400:
		await _step()
		if machine.state == "born":
			break
	await _step(35)
	await _shot("54_cc_muncul")
	await _step(150)
	for key in _heard:
		for sound in _heard[key]:
			print("SOUND %s -> %s (%.2f s)" % [key, sound, _heard[key][sound]])
	for needed in ["Dullahan / Attack_01_01", "Dullahan / Attack_03", "Dullahan / Skill_Counter", "Dullahan / Skill_Revenge", "Dullahan / Death_Front", "Dullahan / Born", "ComplexCorrupted / Attack_L", "ComplexCorrupted / Attack_R", "ComplexCorrupted / Range_Attack", "ComplexCorrupted / Hit", "ComplexCorrupted / Death", "ComplexCorrupted / Born"]:
		_check(_heard.has(needed), "%s is heard" % needed)
	print("DULLAHAN_REVIEW_FAILED" if _failed else "DULLAHAN_REVIEW_OK")
	quit(1 if _failed else 0)
