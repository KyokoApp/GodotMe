extends SceneTree
## Real encounter at the mockup's resolution: idle, run, every combo step on an
## enemy, both skills, the touch buttons, and a check that no effect piles up.
## godot --path game --fixed-fps 60 --resolution 1920x1080 --script res://tests/visual_review.gd -- OUTDIR
var _out := "/tmp/out"
var _player
var _hud
var _failed := false

func _initialize() -> void:
	call_deferred("_run")

func _step(count: int = 1) -> void:
	for i in count:
		await process_frame

func _shot(name: String) -> void:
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

func _place_enemies(enemies: Array) -> void:
	for i in enemies.size():
		var enemy = enemies[i]
		enemy.max_hp = 500.0
		enemy.hp = 500.0
		enemy.cooldown = 1000.0

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _step(60)
	_player = scene.find_child("Player", true, false)
	_hud = scene.find_child("TouchOverlay", true, false)
	var artifact = scene.find_child("HologramArtifact", true, false)
	var view := root.get_visible_rect().size
	print("VIEW ", view, " window ", root.size)
	_player._pitch = -0.30
	await _step(60)
	await _shot("01_idle")
	# Close look at the model, facing the camera and from the side.
	for i in 2:
		_player._visual.rotation.y = _player._yaw + [0.35, 2.3][i]
		await _step(5)
		await _shot("02_model_%d" % i)
	_player.set_move_input(Vector2(0.75, -0.65))
	await _step(75)
	await _shot("03_run")
	_player.set_move_input(Vector2.ZERO)
	await _step(60)

	_player.global_position = artifact.global_position + Vector3(0, 0.05, 1.6)
	_player.velocity = Vector3.ZERO
	await _step(20)
	_check(artifact.start_fight(), "fight starts")
	await _step(250)
	var enemies := get_nodes_in_group("targetable_enemies")
	_check(enemies.size() == 2, "two enemies")
	_place_enemies(enemies)
	enemies[1].global_position = _player.global_position + Vector3(2.6, 0, -3.5)
	enemies[0].global_position = _player.global_position + Vector3(-0.2, 0, -1.5)
	enemies[0].hp = 340.0
	await _step(60)
	await _shot("04_ui_fight")
	# Combo through the real ATK button.
	var nodes_before := get_node_count()
	enemies[1].global_position = _player.global_position + Vector3(4.5, 0, -5.0)
	_player._visual.rotation.y = PI - 0.5
	for hit in 5:
		enemies[1].set_physics_process(false)
		enemies[0].global_position = _player.global_position + _player._visual.global_basis.z * 1.45
		_touch(_player.sword_button_center(view), true)
		_touch(_player.sword_button_center(view), false)
		var hp_before: float = enemies[0].hp
		var strikes := -1
		var since := 0
		var seen := 0
		for i in 160:
			await _step()
			if _player._sword_time <= 0.0 and i > 4:
				break
			if _player._sword_strikes != strikes:
				strikes = _player._sword_strikes
				since = 0
			since += 1
			if strikes == 0 and _player._sword_trail != null and _player._sword_trail.is_drawing() and seen == 0:
				seen = 1
				await _step(2)
				await _shot("1%d_attack_swing" % (hit + 1))
			if strikes > 0 and since in [2, 5, 10]:
				await _shot("1%d_attack_s%d_f%02d" % [hit + 1, strikes, since])
		_check(enemies[0].hp < hp_before, "step %d hits (%.2f)" % [hit + 1, hp_before - enemies[0].hp])
		_check(_player._combo_index == hit + 1 or hit == 4, "ATK step %d" % (hit + 1))
	_check(enemies[0].hp < 340.0, "ATK damages (hp %.1f)" % enemies[0].hp)
	await _step(90)
	_check(_player._sword_vfx.is_idle(), "all impact layers finished")
	_check(get_node_count() <= nodes_before + 1, "no leftover nodes (%d -> %d)" % [nodes_before, get_node_count()])
	# Buttons.
	for item in [["evade", _player.evade_button_center(view)], ["skill", _player.skill_button_center(view)], ["ult", _player.ult_button_center(view)]]:
		await _step(150)
		enemies[0].global_position = _player.global_position + _player._visual.global_basis.z * 4.0
		_touch(item[1], true)
		await _step(4)
		if item[0] == "evade":
			_check(_player._evade_timer > 0.0, "EVADE starts the dash")
			await _shot("20_evade")
		else:
			_check(_player._charging and _player.selected_skill == (0 if item[0] == "skill" else 1), item[0] + " charges its skill")
			await _step(30)
			await _shot("2x_%s_hold" % item[0])
		_touch(item[1], false)
		if item[0] != "evade":
			_check(not _player._charging, item[0] + " fires on release")
			for i in 14:
				await _step(8)
				await _shot("2x_%s_%02d" % [item[0], i])
	# Joystick by touch.
	await _step(150)
	var before: Vector3 = _player.global_position
	var rest: Vector2 = _player.stick_rest(view)
	_touch(rest, true, 3)
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = rest + Vector2(60, -40)
	root.push_input(drag, true)
	await _step(40)
	await _shot("30_joystick")
	_check(_player.global_position.distance_to(before) > 0.8, "joystick moves her")
	_touch(rest, false, 3)
	for enemy in enemies:
		enemy.receive_fireball_hit(9999.0, _player, enemy.global_position, Vector3.FORWARD)
	await _step(20)
	_check(artifact.cleared, "objective completes")
	await _shot("31_objectives_done")
	print("VISUAL_REVIEW_FAILED" if _failed else "VISUAL_REVIEW_OK")
	quit(1 if _failed else 0)
