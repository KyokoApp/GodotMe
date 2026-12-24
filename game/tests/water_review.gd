extends SceneTree
## The water monster on its post and in the arena: hovering, chasing, bubbles, wave,
## rage with stream and big ball, Zhao's attacks through the real buttons, bursting,
## return, giving up, and that no skeleton is left. Drawn only for saved frames.
## godot --path game --fixed-fps 60 --resolution 1920x864 --script res://tests/water_review.gd -- OUTDIR
var _out := "/tmp/out"
var _player
var _enemy
var _world: Node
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
		if is_instance_valid(_enemy):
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

func _stand(distance: float, turn := 0.9) -> void:
	var away: Vector3 = _enemy.global_basis.z
	_player.global_position = _enemy.global_position + away * distance + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player._push = Vector3.ZERO
	_player._visual.rotation.y = atan2(-away.x, -away.z)
	_player._yaw = atan2(away.x, away.z) + turn
	_player._pitch = -0.2
	_player._update_camera()
	_player._pivot.global_position = _player._camera_anchor()

func _wait_free() -> void:
	for i in 400:
		if _player._sword_time <= 0.0 and _player._shot_timer <= 0.0 and not _player._zhao._native_action:
			return
		await _step()

func _calm() -> void:
	_enemy.cooldown = 1000.0
	_enemy._armour = 0.0
	_enemy._staggers = 0
	_enemy.fury = 0.0
	_enemy._enter("idle")
	for i in 3:
		_enemy._bubbles[i].age = -1.0
		_enemy.vfx.ball_off(i)
	_enemy.global_position = _enemy.home
	_player.health = _player.max_health
	_player._damage_invulnerability = 0.0

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _step(90)
	_player = scene.find_child("Player", true, false)
	_world = scene.find_child("Dullahan", true, false).get_parent()
	_view = root.get_visible_rect().size
	root.disable_3d = DisplayServer.get_name() != "headless"
	var points: Array[Vector3] = _world.enemy_points()
	var residents: Array = [_world.get_node("WaterMonster1"), _world.get_node("WaterMonster2")]
	for i in 2:
		_check(residents[i].skeleton != null and residents[i].global_position.distance_to(points[i + 1]) < 0.1, "water monster %d stands on the skeleton's point %s" % [i + 1, points[i + 1]])
	_check(not FileAccess.file_exists("res://game/enemies/SkeletonZombie.glb") and scene.find_children("*Zombie*", "", true, false).is_empty() and scene.find_children("AreaSkeleton*", "", true, false).is_empty(), "no skeleton is left")
	_enemy = residents[0]
	for other in _world.get_children():
		if other.is_in_group("targetable_enemies") and other != _enemy:
			other.set_physics_process(false)
	_enemy.sounds.played.connect(func(sound: String, clip: String, at: float) -> void:
		if not _heard.has(sound):
			_heard[sound] = "%s, %.2f s" % [clip, at])

	# From afar and from near.
	_player._damage_invulnerability = 9999.0
	_stand(15.0, 0.08)
	await _step(60)
	_check(_enemy.state == "idle", "guards while she is 15 m away")
	await _shot("01_jauh")
	var heights: Array[float] = []
	for i in 240:
		await _step()
		heights.append(_enemy._bone_point("Body").y - _enemy.global_position.y)
	_check(heights.max() - heights.min() > 0.08 and heights.max() - heights.min() < 0.4, "hovers up and down %.2f m" % (heights.max() - heights.min()))
	_check(_enemy.vfx.is_idle(), "at rest no effect runs")
	var portrait := Camera3D.new()
	portrait.fov = 40.0
	scene.add_child(portrait)
	for look in [["02_dekat_depan", Vector3(0.5, 1.5, 4.2)], ["03_dekat_miring", Vector3(3.2, 1.7, 2.9)], ["04_dekat_belakang", Vector3(-2.2, 1.8, -3.6)]]:
		portrait.global_position = _enemy.global_position + _enemy.global_basis * look[1]
		portrait.look_at(_enemy.global_position + Vector3.UP * 1.25, Vector3.UP)
		portrait.current = true
		await _step(20)
		await _shot(look[0])
	_player._spring.get_child(0).current = true

	# It sees her, says so, glides over and shoots by itself.
	_player._damage_invulnerability = 0.0
	_player.health = _player.max_health
	_stand(8.8, 0.7)
	var states := {}
	var tilted := 0.0
	var flashes: int = _player._threat_flash.flashes
	for i in 420:
		await _step()
		states[_enemy.clip if _enemy.state == "attack" else _enemy.state] = true
		tilted = maxf(tilted, _enemy._lean.x)
		if i == 24:
			await _shot("05_mengejar")
	_check(states.has("chase") and states.has("Shot") and _heard.has("necalevia-select"), "notices, chases and shoots (%s)" % [states.keys()])
	_check(tilted > 0.08, "leans into its movement (%.2f rad)" % tilted)
	_check(_player.health < _player.max_health and _player._threat_flash.flashes > flashes, "its bubbles hurt her (%.0f) after a warning flash" % (_player.max_health - _player.health))

	# A volley.
	_calm()
	_stand(6.0, 1.1)
	await _step(4)
	_enemy._volley = 3
	_enemy._start("Shot")
	var most := 0
	var splashes: int = _enemy.vfx.splashes
	var saved := {}
	for i in 170:
		await _step()
		var flying: int = _enemy._bubbles.filter(func(shot) -> bool: return shot.age >= 0.0).size()
		most = maxi(most, flying)
		if i == 30:
			await _shot("10_gelembung_ancang")
		if _enemy._bubbles[0].age > 0.30 and not saved.has("a"):
			saved["a"] = true
			await _shot("11_gelembung_terbang")
		if flying >= 2 and not saved.has("b"):
			saved["b"] = true
			await _step(3)
			await _shot("12_gelembung_beruntun")
		if _enemy.vfx.splashes >= splashes + 3 and not saved.has("c") and _enemy._bubbles[0].age < 0.0:
			saved["c"] = true
			await _step(5)
			await _shot("13_gelembung_pecah")
	_check(most >= 2 and _player.health < _player.max_health, "three bubbles, %d in the air at once, %.0f damage" % [most, _player.max_health - _player.health])

	# The wave throws her back.
	_calm()
	_stand(1.8, 1.1)
	await _step(4)
	_enemy._start("Wave")
	for i in 90:
		await _step()
		if i == 38:
			await _shot("20_gelombang_ancang")
		elif i in [50, 56, 64]:
			await _shot("21_gelombang_%d" % i)
	_check(_player._flat_offset(_enemy).length() > 3.4 and _player.health < _player.max_health, "the wave throws her to %.1f m" % _player._flat_offset(_enemy).length())

	# Rage: standing still she takes the stream and the ball.
	await _wait_free()
	_calm()
	_stand(5.5, 1.1)
	await _step(4)
	_enemy.cooldown = 0.0
	_enemy._enter("chase")
	_enemy.fury = 0.0
	for i in 8:
		_enemy.receive_fireball_hit(8.0, _player, _enemy.global_position + Vector3.UP, Vector3.FORWARD)
	_check(_enemy.fury >= 1.0, "enough blows make it furious")
	_enemy.hp = _enemy.max_hp
	_enemy.cooldown = 0.0
	var clips: Array[String] = []
	var brightest := 0.0
	var spin_before := 0.0
	var spin_rate := 0.0
	flashes = _player._threat_flash.flashes
	for i in 520:
		await _step()
		if _enemy.raging and (clips.is_empty() or clips[-1] != _enemy.clip):
			clips.append(_enemy.clip)
		brightest = maxf(brightest, _enemy._glow)
		if _enemy.raging:
			spin_rate = maxf(spin_rate, (_enemy._spin - spin_before) * 60.0)
		spin_before = _enemy._spin
		if _enemy.clip == "Rage" and is_equal_approx(snappedf(_enemy.clock, 0.01), 0.9):
			await _shot("30_mengamuk")
		elif _enemy.clip == "Stream":
			for at in [0.75, 1.25, 1.9, 2.8]:
				if _enemy.clock >= at and not saved.has(at):
					saved[at] = true
					await _shot("31_semburan_%03d" % int(at * 100))
		elif _enemy.clip == "Big" and _enemy.clock > 0.85 and not saved.has("held"):
			saved["held"] = true
			await _shot("32_bola_besar_ancang")
		if _enemy._big.age > 0.55 and not saved.has("fly"):
			saved["fly"] = true
			await _shot("33_bola_besar_terbang")
		if saved.has("fly") and _enemy._big.age < 0.0 and not saved.has("land"):
			saved["land"] = true
			await _step(7)
			await _shot("34_bola_besar_ledak")
			await _step(12)
			await _shot("35_bola_besar_genangan")
	_check(clips == ["Rage", "Stream", "Big"], "rages, streams, throws the big ball (%s)" % [clips])
	_check(brightest > 0.95 and spin_rate > 8.0 and _enemy._glow < 0.2 and not _enemy.raging, "glows, its vortex turns %.0f rad/s, then calms down" % spin_rate)
	_check(_player.max_health - _player.health > 250.0 and _player._threat_flash.flashes >= flashes + 2, "standing still costs her %.0f, with %d flashes" % [_player.max_health - _player.health, _player._threat_flash.flashes - flashes])

	# Running sideways she escapes both.
	await _wait_free()
	_calm()
	_stand(5.0, 0.0)
	await _step(4)
	_enemy._rage()
	_enemy._start("Stream")
	await _step(45)
	_player.set_move_input(Vector2(1.0, 0.0))
	await _step(130)
	await _shot("36_menghindar_semburan")
	_check(_player.max_health - _player.health <= 80.0, "running sideways escapes the stream (%.0f)" % (_player.max_health - _player.health))
	_player.health = _player.max_health
	await _step(150)
	_player.set_move_input(Vector2.ZERO)
	_check(_player.health == _player.max_health, "and the big ball")

	# Zhao's own attacks through the buttons.
	_enemy.max_hp = 5000.0
	_enemy.hp = 5000.0
	for hit in 5:
		await _wait_free()
		_calm()
		_stand(1.9, 1.0)
		var before: float = _enemy.hp
		var place: Vector3 = _enemy.global_position
		_touch(_player.sword_button_center(_view), true)
		_touch(_player.sword_button_center(_view), false)
		var reacted := false
		var shot := false
		for i in 150:
			await _step()
			reacted = reacted or _enemy.state == "hit" and _enemy._shake > 0.5
			if _enemy.hp < before and not shot:
				shot = true
				await _step(5)
				await _shot("4%d_kena_combo" % (hit + 1))
			if _player._sword_time <= 0.0 and i > 4:
				break
		_check(_enemy.hp < before and reacted and place.distance_to(_enemy.global_position) > 0.03, "combo %d: %.0f damage, it shakes and gives way" % [hit + 1, before - _enemy.hp])
	for button in [["SKILL", _player.skill_button_center(_view), 25], ["ULT", _player.ult_button_center(_view), 25], ["tahan_ATK", _player.sword_button_center(_view), 190]]:
		await _wait_free()
		await _step(40)
		_calm()
		_stand(3.6 if button[0] != "tahan_ATK" else 2.6, 1.0)
		_player.energy = 1.0
		var before: float = _enemy.hp
		var shot := false
		_touch(button[1], true)
		for i in 230:
			await _step()
			if i == button[2]:
				_touch(button[1], false)
			_player.health = _player.max_health
			if _enemy.hp < before and not shot:
				shot = true
				await _step(4)
				await _shot("46_kena_%s" % button[0].to_lower())
		_check(_enemy.hp <= before - 8.0, "%s hits (%.0f)" % [button[0], before - _enemy.hp])

	# It bursts, and comes back whole.
	await _wait_free()
	_calm()
	_enemy.max_hp = 100.0
	_enemy.hp = 8.0
	_stand(3.4, 1.0)
	await _step(4)
	_enemy.receive_fireball_hit(8.0, _player, _enemy.global_position + Vector3.UP, -_enemy.global_basis.z)
	_check(_enemy.dead and not _enemy.is_in_group("targetable_enemies"), "falls")
	await _step(22)
	await _shot("50_mati_membengkak")
	await _step(9)
	await _shot("51_mati_pecah_a")
	await _step(10)
	await _shot("52_mati_pecah_b")
	await _step(24)
	await _shot("53_mati_gelembung")
	_check(not _enemy._body.visible, "is gone")
	for i in 500:
		await _step()
		if _enemy.state == "born":
			break
	_check(_enemy.state == "born" and _enemy.hp == _enemy.max_hp and _enemy.global_position.distance_to(_enemy.home) < 0.1, "returns at its post with full HP")
	_stand(4.5, 0.4)
	for at in [45, 24, 24]:
		await _step(at)
		await _shot("54_muncul_%d" % at if at == 45 else "55_muncul_%d" % at + _enemy.vfx.splashes)
	await _step(60)
	_check(_enemy.is_in_group("targetable_enemies") and _enemy._body.visible, "and can be fought again")
	_player.global_position = _enemy.home + Vector3(-30, 0.05, 0)
	await _step(700)
	_check(_enemy.state == "idle" and _enemy.global_position.distance_to(_enemy.home) < 0.4, "goes back to its post when she leaves")
	_check(_enemy.vfx.is_idle(), "no effect is left running")
	_check(_most <= 5, "at most %d of its sounds at once" % _most)

	# The arena's two.
	var artifact: Node3D = _world.get_node("HologramArtifact")
	for other in _world.get_children():
		if other.is_in_group("targetable_enemies"):
			other.remove_from_group("targetable_enemies")
			other.set_physics_process(false)
	_world.get_node("Dullahan").global_position += Vector3(0, 0, -40)
	_player.global_position = artifact.global_position + Vector3(0, 0.05, 2.8)
	_player._yaw = 0.0
	_player._pitch = -0.2
	_player._update_camera()
	_player.health = _player.max_health
	await _step(4)
	_check(artifact.start_fight(), "the arena fight starts")
	await _step(72 + 64 + 70)
	await _shot("60_arena_muncul")
	await _step(80)
	_check(artifact.remaining == 2 and artifact.enemies.all(func(foe) -> bool: return foe.skeleton != null and foe.fury >= 0.0 and foe.state != "born"), "two water monsters rise in the arena")
	await _shot("61_arena")
	for foe in artifact.enemies:
		foe.receive_fireball_hit(999.0, _player, foe.global_position + Vector3.UP, Vector3.FORWARD)
	await _step(140)
	_check(artifact.enemies.all(func(foe) -> bool: return not is_instance_valid(foe)) and artifact.cleared, "defeated, they are gone and the fight is won")
	for sound in _heard:
		print("SOUND %s (%s)" % [sound, _heard[sound]])
	for needed in ["necalevia-select", "necalevia-die", "air_semburan", "air_bola_besar", "air_ledakan", "air_gelombang", "air_marah", "air_ancang"]:
		_check(_heard.has(needed), needed + " is heard")
	for kind in ["air_tembak", "air_pecah", "air_kena"]:
		_check(_heard.keys().any(func(sound: String) -> bool: return sound.begins_with(kind)), kind + " is heard")
	print("WATER_REVIEW_FAILED" if _failed else "WATER_REVIEW_OK")
	quit(1 if _failed else 0)
