extends SceneTree
## Complex Corrupted in the real scene: placement, chase, both slams, tail bolt,
## combo/SKILL/ULT damage through the real buttons, misses, death and respawn.
## godot --path game --fixed-fps 60 --resolution 1920x1080 --script res://tests/enemy_review.gd -- OUTDIR
var _out := "/tmp/out"
var _player
var _enemy
var _hud
var _view: Vector2
var _failed := false

func _initialize() -> void:
	call_deferred("_run")

func _step(count: int = 1) -> void:
	for i in count:
		await physics_frame
		await process_frame

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return # The quick logic pass.
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_out.path_join(name + ".jpg"), 0.9)

func _check(ok: bool, what: String) -> void:
	print("CHECK %s %s" % ["ok" if ok else "FAILED", what])
	_failed = _failed or not ok

func _touch(at: Vector2, down: bool, finger := 7) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = finger
	touch.position = at
	touch.pressed = down
	root.push_input(touch, true)

func _tap(at: Vector2) -> void:
	_touch(at, true)
	_touch(at, false)

# Stand her in front of the enemy, looking at it, with the camera behind her.
func _stand(distance: float, turned := 0.0, side := 0.0) -> void:
	var away: Vector3 = _enemy.global_basis.z
	_player.global_position = _enemy.global_position + away * distance + away.cross(Vector3.UP) * side + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player._visual.rotation.y = atan2(-away.x, -away.z) + turned
	_player._yaw = atan2(away.x, away.z) + 0.35
	_player._pitch = -0.22
	_player._update_camera()

func _freeze(on: bool) -> void:
	_enemy.set_physics_process(not on)

func _wait_free() -> void:
	for i in 400:
		if _player._sword_time <= 0.0 and _player._shot_timer <= 0.0 and not _player._zhao._native_action:
			return
		await _step()

func _numbers() -> int:
	return _hud._damage.size()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _step(90)
	_player = scene.find_child("Player", true, false)
	_hud = scene.find_child("TouchOverlay", true, false)
	_enemy = scene.find_child("ComplexCorrupted", true, false)
	_view = root.get_visible_rect().size
	_check(_enemy != null and _enemy.animator != null, "enemy is in the arena")
	var body := _enemy.visual.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	print("SURFACES %d, video memory %.1f MB, draw calls %d, primitives %d" % [body.mesh.get_surface_count(),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	var to_her: Vector3 = (_player.global_position - _enemy.global_position).normalized()
	_check(_enemy.global_basis.z.dot(to_her) > 0.97, "faces her at the start")
	_check(_enemy.state == "idle", "waits while she is far away")
	await _shot("01_from_spawn")

	# Portrait of the model, closer than the game camera.
	var portrait := Camera3D.new()
	portrait.fov = 42.0
	scene.add_child(portrait)
	portrait.global_position = _enemy.global_position + _enemy.global_basis * Vector3(3.2, 2.2, 5.0)
	portrait.look_at(_enemy.global_position + Vector3.UP * 1.3, Vector3.UP)
	portrait.current = true
	await _step(3)
	await _shot("02_model")
	portrait.queue_free()
	_player._spring.get_child(0).current = true

	# Chase from its post.
	_stand(9.0)
	_enemy.lash_cooldown = 1000.0
	var from: Vector3 = _enemy.global_position
	await _step(45)
	_check(_enemy.state == "chase" and _enemy.clip == "Walk", "chases when she comes near")
	await _shot("03_chase")
	var health: float = _player.health
	for i in 500:
		await _step()
		if _enemy.state == "attack":
			break
	_check(_enemy.state == "attack" and from.distance_to(_enemy.global_position) > 5.0, "walks up and attacks")
	var gap: float = Vector2(_player.global_position.x - _enemy.global_position.x, _player.global_position.z - _enemy.global_position.z).length()
	_check(gap > 1.3 and gap < 2.3, "stops at attack range (%.2f m)" % gap)
	var clips := {}
	for i in 420:
		await _step()
		if _enemy.state == "attack" and not clips.has(_enemy.clip) and _enemy.clock > 0.82:
			clips[_enemy.clip] = true
			await _shot("04_" + _enemy.clip.to_lower())
	_check(clips.has("Attack_L") and clips.has("Attack_R"), "uses the left and the right attack")
	_check(_player.health < health, "its slam hurts her (%.0f -> %.0f)" % [health, _player.health])

	# She backs off: the tail bolt.
	_player.health = _player.max_health
	_player._damage_invulnerability = 0.0
	for i in 300:
		await _step()
		if _enemy.state == "chase":
			break
	_stand(6.0)
	_enemy.lash_cooldown = 0.0
	health = _player.health
	var lashed := false
	for i in 330:
		await _step()
		lashed = lashed or _enemy.clip == "Range_Attack"
		if _enemy._bolt_age > 0.2 and _enemy._bolt_age < 0.22:
			await _shot("05_tail_bolt")
		if lashed and _enemy.state == "chase":
			break
	_check(lashed, "lashes its tail at range")
	_check(_player.health < health, "the bolt reaches her when she stands still")
	# Moving out of the way avoids it.
	_player._damage_invulnerability = 0.0
	health = _player.health
	_enemy._launch_bolt()
	_player.global_position += Vector3(2.5, 0, 0)
	await _step(60)
	_check(_player.health == health and not _enemy._halo.visible, "the bolt can be dodged and disappears")

	# Combo through the real ATK button, one press per step.
	await _wait_free()
	_enemy.max_hp = 500.0
	_enemy.hp = 500.0
	_enemy.cooldown = 1000.0
	_enemy.lash_cooldown = 1000.0
	_player.health = _player.max_health
	for hit in 5:
		_enemy.cooldown = 1000.0
		_stand(1.75)
		var before: float = _enemy.hp
		_enemy._armour = 0.0
		_enemy._staggers = 0
		_tap(_player.sword_button_center(_view))
		var reacted := false
		var shown := 0
		var bursts := 0
		var shot := false
		for i in 150:
			await _step()
			reacted = reacted or _enemy.clip == "Hit"
			shown = maxi(shown, _numbers())
			if _player._sword_vfx != null and not _player._sword_vfx.is_idle():
				bursts += 1
			if _enemy.hp < before and not shot:
				shot = true
				await _step(3)
				await _shot("1%d_combo" % (hit + 1))
			if _player._sword_time <= 0.0 and i > 4 or _player._sword_elapsed > 0.95 and hit < 4:
				break
		_check(_enemy.hp < before, "combo %d lowers its HP (%.1f)" % [hit + 1, before - _enemy.hp])
		_check(reacted, "combo %d plays the hit clip" % (hit + 1))
		_check(shown > 0 and bursts > 0, "combo %d shows numbers and hit effects" % (hit + 1))
	await _wait_free()
	await _step(120)

	# Misses: facing away, and out of reach.
	for miss in [["turned away", 1.9, PI], ["out of reach", 7.0, 0.0]]:
		_freeze(true)
		_stand(miss[1], miss[2])
		var before: float = _enemy.hp
		await _step(70)
		_tap(_player.sword_button_center(_view))
		await _step(100)
		_check(_enemy.hp == before and _numbers() == 0, "a swing %s does nothing" % miss[0])
		await _wait_free()
		_freeze(false)
		_enemy.cooldown = 1000.0
		_enemy.lash_cooldown = 1000.0

	# SKILL and ULT through their buttons: a hit, then one aimed past it.
	for button in [["SKILL", _player.skill_button_center(_view)], ["ULT", _player.ult_button_center(_view)]]:
		for aimed in [true, false]:
			await _wait_free()
			await _step(30)
			_enemy.cooldown = 1000.0
			_enemy.lash_cooldown = 1000.0
			_enemy._armour = 0.0
			_enemy._staggers = 0
			_enemy._enter("idle")
			_freeze(true)
			_stand(4.5, 0.0 if aimed else 1.2)
			await _step(5)
			var before: float = _enemy.hp
			_touch(button[1], true)
			await _step(25)
			_touch(button[1], false)
			_freeze(false)
			var reacted := false
			var numbers := 0
			for i in 150:
				await _step()
				reacted = reacted or _enemy.clip == "Hit" and _enemy.clock < 0.1
				numbers = maxi(numbers, _numbers())
				if i % 10 == 0:
					var orb = scene.find_child("MagicProjectile", true, false)
					print("  %s %d her %.2f enemy %s shot %.2f fired %s orb %s" % [button[0], i, _player.global_position.distance_to(_enemy.global_position), _enemy.state, _player._shot_timer, _player._spell_fired, _enemy.to_local(orb.global_position) if orb != null else "-"])
				if aimed and _enemy.hp < before and reacted and numbers > 0 and _enemy.clock > 0.08 and _enemy.clock < 0.1:
					await _shot("2_%s_hit" % button[0].to_lower())
			if aimed:
				_check(_enemy.hp < before and reacted and numbers > 0, "%s hits, staggers and shows its number (%.1f)" % [button[0], before - _enemy.hp])
			else:
				_check(_enemy.hp == before and numbers == 0, "%s aimed elsewhere does nothing" % button[0])

	# She cannot walk through it, and the camera keeps its distance.
	await _wait_free()
	_freeze(true)
	_stand(3.0)
	_player.set_move_input(Vector2(0, -1).rotated(-0.35))
	var closest := 99.0
	for i in 90:
		await _step()
		closest = minf(closest, Vector2(_player.global_position.x - _enemy.global_position.x, _player.global_position.z - _enemy.global_position.z).length())
	_player.set_move_input(Vector2.ZERO)
	_check(closest > 1.0, "its body is solid (closest %.2f m)" % closest)
	_check(_player._spring.spring_length > 4.0, "the camera arm is not cut by it (%.2f)" % _player._spring.spring_length)
	_freeze(false)

	# Bar, death and return.
	_enemy.max_hp = 120.0
	_enemy.hp = 40.0
	_enemy.cooldown = 1000.0
	_enemy._enter("idle")
	_stand(3.4)
	await _step(12)
	_check(_enemy.is_in_group("targetable_enemies"), "HP bar is drawn while alive")
	await _shot("30_hp_bar")
	_enemy.receive_fireball_hit(40.0, _player, _enemy.global_position, Vector3.FORWARD)
	_check(_enemy.hp == 0.0 and _enemy.dead and not _enemy.is_in_group("targetable_enemies"), "dies at zero HP and loses its bar")
	_check(_enemy.clip == "Death", "plays the death clip")
	_stand(4.6)
	await _step(75)
	await _shot("31_death")
	await _step(150)
	await _shot("32_down")
	await _step(110)
	_check(not _enemy.visual.visible, "body is gone")
	await _shot("33_gone")
	for i in 400:
		await _step()
		if _enemy.state == "born":
			break
	_check(_enemy.state == "born" and _enemy.global_position.distance_to(_enemy.home) < 0.1, "comes back at its post")
	_stand(5.0)
	await _step(70)
	await _shot("34_return")
	await _step(110)
	_check(_enemy.hp == _enemy.max_hp and _enemy.is_in_group("targetable_enemies") and _enemy.visual.visible, "full HP and a new bar")
	# Runs away: it gives up and goes home.
	_player.global_position = _enemy.home + Vector3(0, 0.05, 30)
	await _step(60)
	_check(_enemy.state in ["return", "idle"], "gives up when she is far")
	print("ENEMY_REVIEW_FAILED" if _failed else "ENEMY_REVIEW_OK")
	quit(1 if _failed else 0)
