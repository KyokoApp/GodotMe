extends SceneTree
## Drives real combat input, prints a per-tick state timeline and captures PNGs.
## godot --path game --fixed-fps 60 --script res://tests/zhao_combat_review.gd -- OUTDIR
var _out := "/tmp/out"
var _player
var _tick := 0
var _last := ""

func _initialize() -> void:
	call_deferred("_run")

func _step(count: int = 1) -> void:
	for i in count:
		await process_frame
		_tick += 1
		var clip := str(_player._zhao.native_animator.current_animation)
		var line := "%s idx=%d queue=%d" % [clip, _player._combo_index, _player._combo_queue.size()]
		if line != _last:
			_last = line
			print("T%.3f %s speed=%.2f pos=(%.2f, %.2f)" % [_tick / 60.0, line, Vector2(_player.velocity.x, _player.velocity.z).length(), _player.position.x, _player.position.z])

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))

func _press(keycode: Key) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = keycode
		key.physical_keycode = keycode
		key.pressed = down
		Input.parse_input_event(key)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	preload("res://tests/stage.gd").open_ground(scene)
	# These checks are about her alone; enemy_review.gd covers this enemy.
	scene.find_child("ComplexCorrupted", true, false).free()
	for i in 60:
		await process_frame
	_player = scene.find_child("Player", true, false)
	_player._pitch = -0.32
	_player._update_camera()
	print("TIP bone=", _player._zhao.skeleton.get_bone_name(_player._zhao._tip_bone), " offset=", _player._zhao._tip_offset, " grip distance=", _player._zhao.sword_tip_position().distance_to(_player._zhao.sword_grip_position()))
	print("== five Q presses, 0.1 s apart")
	for i in 5:
		_press(KEY_Q)
		await _step(6)
	var shown := {}
	var due := {}
	for i in 460:
		if i % 6 == 0 and _player._combo_index < 5:
			_press(KEY_Q)
		var index: int = _player._combo_index
		if _player._sword_time > 0.0:
			var key := "%d_%d" % [index, _player._sword_strikes]
			if _player._sword_strikes > 0 and not shown.has(key):
				shown[key] = true
				due[_tick + 3] = "combo_%02d_sparks%d" % [index, _player._sword_strikes]
				await _shot("combo_%02d_strike%d" % [index, _player._sword_strikes])
		if due.has(_tick):
			await _shot(due[_tick])
		await _step()
	print("== presses separated by 0.75 s (combo window)")
	_player.position = Vector3(4.0, 0.05, 8.0)
	_player._combo_expiry = 0.0
	for i in 6:
		_press(KEY_Q)
		await _step(45)
	await _step(150)
	print("== attack with the stick held: walk away after the clip")
	_player.position = Vector3(4.0, 0.05, 8.0)
	_player._combo_expiry = 0.0
	_press(KEY_Q)
	await _step(2)
	_player.set_move_input(Vector2(1, 0))
	await _step(100)
	print("== dash while running, stick held")
	_player.set_move_input(Vector2(0, -1))
	await _step(60)
	_press(KEY_SPACE)
	await _step(4)
	for i in 7:
		await _shot("dash_hold_%d" % i)
		print("DASH_HOLD %d t=+%.2fs clip=%s animpos=%.3f evade=%.2f speed=%.2f" % [i, (4 + i * 6) / 60.0, _player._zhao.native_animator.current_animation, _player._zhao.native_animator.current_animation_position, _player._evade_timer, Vector2(_player.velocity.x, _player.velocity.z).length()])
		await _step(6)
	await _step(40)
	print("== dash held: ExSpecial")
	_player.set_move_input(Vector2(1, 0))
	await _step(12)
	var stick_before: Vector3 = _player._stick_direction()
	print("EXSPECIAL_AIM stick_yaw=%.3f (stick %s)" % [atan2(stick_before.x, stick_before.z), stick_before])
	_player.position = Vector3(4.0, 0.05, 8.0)
	_player.velocity = Vector3.ZERO
	var hold_key := InputEventKey.new()
	hold_key.keycode = KEY_SPACE
	hold_key.physical_keycode = KEY_SPACE
	hold_key.pressed = true
	Input.parse_input_event(hold_key)
	await _step(20)
	print("EXSPECIAL_HOLD clip=%s time=%.2f facing=%.3f" % [_player._sword_clip, _player._sword_time, _player._visual.rotation.y])
	await _shot("exspecial_hold")
	var rel_key := InputEventKey.new()
	rel_key.keycode = KEY_SPACE
	rel_key.physical_keycode = KEY_SPACE
	rel_key.pressed = false
	Input.parse_input_event(rel_key)
	await _step(60)
	print("== dash while running, stick released")
	_press(KEY_SPACE)
	await _step(4)
	_player.set_move_input(Vector2.ZERO)
	for i in 7:
		await _shot("dash_release_%d" % i)
		print("DASH_RELEASE %d t=+%.2fs clip=%s evade=%.2f speed=%.2f" % [i, (4 + i * 6) / 60.0, _player._zhao.native_animator.current_animation, _player._evade_timer, Vector2(_player.velocity.x, _player.velocity.z).length()])
		await _step(6)
	print("== skills")
	for skill in 2:
		await _step(120)
		_player.select_skill(skill)
		_player.energy = 1.0
		_player.request_shot()
		for i in 6 if skill == 0 else 26:
			await _step(9)
			await _shot("skill_%d_%d" % [skill, i])
		await _step(180)
	print("COMBAT_REVIEW_OK")
	quit(0)
