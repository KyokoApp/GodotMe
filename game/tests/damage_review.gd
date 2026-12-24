extends SceneTree
## Floating damage numbers in the real scene, through the real buttons:
## size of normal and heavy hits, rise, fade, misses, water monsters and draw cost.
## godot --path game --fixed-fps 60 --resolution 1280x720 --script res://tests/damage_review.gd -- OUTDIR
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

func _hold(at: Vector2) -> void:
	_touch(at, true)
	await _step(25)
	_touch(at, false)

func _calm() -> void:
	await _wait_free()
	await _step(80)
	_enemy.cooldown = 1000.0
	_enemy.lash_cooldown = 1000.0
	_enemy._armour = 1000.0
	_enemy.hp = _enemy.max_hp
	_player.health = _player.max_health

# Newest number of this kind, or an empty dictionary.
func _newest(heavy: bool) -> Dictionary:
	for i in range(_hud._damage.size() - 1, -1, -1):
		if _hud._damage[i].heavy == heavy:
			return _hud._damage[i]
	return {}

func _frame_cost(numbers: int) -> Array:
	_hud._damage.clear()
	var before := Time.get_ticks_usec()
	var calls := 0.0
	for i in 60:
		_hud._damage.clear()
		for n in numbers:
			_player.heavy_hit = n % 4 == 0
			_hud.show_damage(_enemy, 8.0)
			_hud._damage[n].age = 0.03 * n
		_player.heavy_hit = false
		await _step()
		calls = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	_hud._damage.clear()
	return [(Time.get_ticks_usec() - before) / 60000.0, calls]

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	preload("res://tests/stage.gd").open_ground(scene)
	await _step(90)
	_player = scene.find_child("Player", true, false)
	_hud = scene.find_child("TouchOverlay", true, false)
	_enemy = scene.find_child("ComplexCorrupted", true, false)
	_view = root.get_visible_rect().size
	_enemy.max_hp = 500.0
	await _calm()

	# A normal hit: one small number per hit, then follow it to the end.
	_stand(1.75)
	var hp: float = _enemy.hp
	_tap(_player.sword_button_center(_view))
	for i in 60:
		await _step()
		if _enemy.hp < hp:
			break
	_check(_hud._damage.size() == 1 and not _hud._damage[0].heavy and _hud._damage[0].text == "4310", "a normal hit shows one small number")
	for frame in [[4, "1_normal_a"], [16, "1_normal_b"], [20, "1_normal_c"]]:
		await _step(frame[0])
		await _shot(frame[1])
	await _step(25)
	_check(_hud._damage.is_empty(), "it is gone after fading")

	# The whole chain. Only the very last strike is heavy.
	await _calm()
	_stand(1.75)
	for i in 5:
		_tap(_player.sword_button_center(_view))
	var hits := 0
	var heavies := 0
	var seen := hp
	var shot := false
	hp = _enemy.hp
	seen = hp
	var combo_step := 1
	var strikes := 0
	for i in 900:
		await _step()
		if _player._combo_index != combo_step and _player._sword_time > 0.0:
			combo_step = _player._combo_index
			if combo_step < 4:
				_tap(_player.sword_button_center(_view)) # Only two presses wait at a time.
			_stand(1.75) # Her lunges travel; a player steers back with the stick.
		if _player._struck or _player._sword_strikes != strikes:
			strikes = _player._sword_strikes
			var gap: Vector3 = _enemy.global_position - _player.global_position
			print("  STRIKE step %d strike %d gap %.2f front %.2f hp %.1f clip %s t %.2f" % [_player._combo_index, strikes, Vector2(gap.x, gap.z).length(), _player._visual.global_basis.z.dot(gap.normalized()), _enemy.hp, _player._sword_clip, _player._sword_elapsed])
		if _enemy.hp < seen:
			seen = _enemy.hp
			hits += 1
			var last: Dictionary = _hud._damage[-1]
			if last.heavy:
				heavies += 1
				_check(_player._combo_index == 5, "a heavy number comes from the closing attack")
				if heavies == 1:
					await _step(5)
					await _shot("2_finisher_a")
			elif _player._combo_index == 5:
				_check(false, "every hit of the closing attack is heavy")
			elif _player._combo_index == 3 and not shot and _player._sword_strikes == 3:
				shot = true
				await _step(5)
				await _shot("2_combo_mid")
		if heavies == 2:
			for frame in [[5, "2_finisher_b"], [14, "2_finisher_c"], [18, "2_finisher_d"], [18, "2_finisher_e"]]:
				await _step(frame[0])
				await _shot(frame[1])
			break
	_check(heavies == 2 and hits >= 8, "combo: %d hits, %d heavy" % [hits, heavies])

	# SKILL and ULT.
	for button in [["skill", _player.skill_button_center(_view)], ["ult", _player.ult_button_center(_view)]]:
		await _calm()
		_enemy._enter("idle")
		_stand(4.5)
		_player.energy = 1.0
		await _hold(button[1])
		var number := {}
		for i in 150:
			await _step()
			number = _newest(true)
			if not number.is_empty():
				break
		_check(not number.is_empty(), "%s shows a heavy number" % button[0])
		await _step(12)
		await _shot("3_" + button[0])

	# Nothing on a miss.
	await _calm()
	_stand(7.0)
	_freeze(true)
	await _step(5)
	_tap(_player.sword_button_center(_view))
	var most := 0
	for i in 90:
		await _step()
		most = maxi(most, _hud._damage.size())
	_check(most == 0, "a miss shows no number")

	# Never more than the cap, and what a full screen of numbers costs.
	await _wait_free()
	_stand(4.0)
	for i in 40:
		_hud.show_damage(_enemy, 8.0)
	_check(_hud._damage.size() == _hud.DAMAGE_MAX, "at most %d numbers at once" % _hud.DAMAGE_MAX)
	var none: Array = await _frame_cost(0)
	var full: Array = await _frame_cost(_hud.DAMAGE_MAX)
	print("COST none %.2f ms %d draw calls, %d numbers %.2f ms %d draw calls" % [none[0], none[1], _hud.DAMAGE_MAX, full[0], full[1]])
	_check(full[1] - none[1] <= 30, "numbers add few draw calls (%d)" % (full[1] - none[1]))

	# The water monsters use the same numbers.
	var artifact = scene.find_child("HologramArtifact", true, false)
	_enemy.global_position += Vector3(0, 0, -30)
	_player.global_position = artifact.global_position + Vector3(0, 0.05, 2.5)
	await _step(5)
	artifact.start_fight()
	for i in 600:
		await _step()
		if artifact.enemies.size() > 0 and is_instance_valid(artifact.enemies[0]) and artifact.enemies[0].is_in_group("targetable_enemies") and i > 60:
			break
	_enemy = artifact.enemies[0]
	_freeze(true)
	_player.health = _player.max_health
	_stand(1.4)
	hp = _enemy.hp
	_tap(_player.sword_button_center(_view))
	for i in 60:
		await _step()
		if _enemy.hp < hp:
			break
	_check(_enemy.hp < hp and not _newest(false).is_empty(), "a water monster shows its number")
	await _step(8)
	await _shot("4_monster_air")
	print("DAMAGE_REVIEW_FAILED" if _failed else "DAMAGE_REVIEW_OK")
	quit(1 if _failed else 0)
