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
	if _out.is_empty():
		return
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

# Resting HUD parts are shown as a picture: it must hold something, from edge to
# edge, or buttons and goals silently vanish.
func _check_resting_hud() -> void:
	var headless := DisplayServer.get_name() == "headless"
	var resting := 0
	for part in root.find_children("*", "Control", true, false):
		if part.get_script() != load("res://game/characters/HudLayer.gd") or not part._picture.visible:
			continue
		resting += 1
		if headless:
			continue
		var image: Image = part._view.get_texture().get_image()
		var used := image.get_used_rect()
		_check(used.size.x > image.get_width() * 0.5 and used.size.y > image.get_height() * 0.5, "%s/%s is painted (%s of %s)" % [part.get_parent().name, part.name, used, image.get_size()])
	_check(resting >= 7, "%d HUD parts rest as pictures" % resting)

func _place_enemies(enemies: Array) -> void:
	for i in enemies.size():
		var enemy = enemies[i]
		enemy.max_hp = 500.0
		enemy.hp = 500.0
		enemy.cooldown = 1000.0

# Clear gaps between all buttons and to the screen edges, in 1080p pixels.
func _check_buttons(area: Vector2) -> void:
	var unit: float = _player.hud_scale(area) / 1.5
	var small: float = _player.SMALL_RADIUS
	var buttons := [
		["atk", _player.sword_button_center(area), _player.ATK_RADIUS], ["skill", _player.skill_button_center(area), small],
		["ult", _player.ult_button_center(area), small], ["evade", _player.evade_button_center(area), small]]
	for i in 4:
		var at: Vector2 = buttons[i][1]
		var edge: float = minf(area.x - at.x, area.y - at.y) / unit - buttons[i][2]
		_check(edge > 45.0, "%s is %.0f px from the edge at %s" % [buttons[i][0], edge, area])
		_check(_player.hud_button_at(at, area) == buttons[i][0], "%s answers its own touch" % buttons[i][0])
		for k in range(i + 1, 4):
			var other: Vector2 = buttons[k][1]
			var gap: float = at.distance_to(other) / unit - buttons[i][2] - buttons[k][2]
			_check(gap > 45.0, "gap %s-%s %.0f px" % [buttons[i][0], buttons[k][0], gap])
			var middle := at + (other - at).normalized() * (float(buttons[i][2]) + gap * 0.5) * unit
			_check(_player.hud_button_at(middle, area) == "", "gap %s-%s presses nothing" % [buttons[i][0], buttons[k][0]])

# The same marks without enemies in the way, seen from above and close.
func _ground_review(enemies: Array) -> void:
	for enemy in enemies:
		enemy.set_physics_process(false)
		enemy.global_position = _player.global_position + Vector3(25, 0, 25)
	_hud.visible = false
	var pitch: float = _player._pitch
	_player._pitch = -0.85
	for hit in 5:
		_player.request_sword_attack()
		for i in 125:
			await _step()
			if _player._sword_time <= 0.0 and i > 4:
				break
			if i % 12 == 5 and i < 100:
				await _shot("4%d_ground_f%03d" % [hit + 1, i])
			if hit < 4 and _player._sword_elapsed > 0.8:
				break
	await _step(150)
	_player._pitch = pitch
	_hud.visible = true
	# Flooding both pools must reuse the oldest marks, not grow.
	var marks = _player._ground_marks
	for i in 30:
		marks._since_impact = 10.0
		marks.impact(_player.global_position + Vector3(i * 0.1, 0, 0), Vector3.RIGHT, Vector3.UP, 0.5, false)
		marks._anchor = _player.global_position + Vector3(i * 0.4, 0, 1)
		marks._drag_to(marks._anchor + Vector3(0.4, 0, 0), _player.global_position, Vector3.UP)
		marks._drag_to(marks._anchor + Vector3(0.4, 0, 0), _player.global_position, Vector3.UP)
	marks._end_scratch()
	_check(marks.active_impacts() == 12 and marks.active_scratches() <= 40, "full pools (%d, %d)" % [marks.active_impacts(), marks.active_scratches()])
	await _step(130)
	_check(marks.is_idle(), "full pools fade out")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	preload("res://tests/stage.gd").open_ground(scene)
	# These checks are about her alone; enemy_review.gd covers this enemy.
	scene.find_child("ComplexCorrupted", true, false).free()
	await _step(60)
	_player = scene.find_child("Player", true, false)
	_hud = scene.find_child("TouchOverlay", true, false)
	var artifact = scene.find_child("HologramArtifact", true, false)
	var view := root.get_visible_rect().size
	print("VIEW ", view, " window ", root.size)
	_player._pitch = -0.30
	await _step(60)
	await _shot("01_idle")
	_check_resting_hud()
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
	_check_buttons(view)
	# Combo through the real ATK button.
	var nodes_before := get_node_count()
	var most_impacts := 0
	var most_scratches := 0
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
		var marks = _player._ground_marks
		var impacts: int = marks.impacts_made
		var scratches: int = marks.scratches_made
		var seen_impacts: int = impacts
		var mark_age := -1
		var tips_off := 0.0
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
			most_impacts = maxi(most_impacts, marks.active_impacts())
			most_scratches = maxi(most_scratches, marks.active_scratches())
			if marks.impacts_made != seen_impacts:
				seen_impacts = marks.impacts_made
				mark_age = 0
				var tip: Vector3 = _player._zhao.sword_tip_position()
				tips_off = Vector2(tip.x - marks.last_impact.x, tip.z - marks.last_impact.z).length()
				print("IMPACT step %d t=%.3f tip=%.3f away=%.2f" % [hit + 1, _player._sword_elapsed, tip.y, tips_off])
			elif mark_age >= 0:
				mark_age += 1
			if mark_age in [0, 6]:
				await _shot("1%d_mark_%d_f%02d" % [hit + 1, seen_impacts - impacts, mark_age])
			if strikes > 0 and since in [2, 5, 10]:
				await _shot("1%d_attack_s%d_f%02d" % [hit + 1, strikes, since])
		_check(enemies[0].hp < hp_before, "step %d hits (%.2f)" % [hit + 1, hp_before - enemies[0].hp])
		_check(marks.impacts_made > impacts, "step %d cracks the ground (%d)" % [hit + 1, marks.impacts_made - impacts])
		_check(marks.scratches_made > scratches, "step %d scratches the ground (%d)" % [hit + 1, marks.scratches_made - scratches])
		_check(_player._combo_index == hit + 1 or hit == 4, "ATK step %d" % (hit + 1))
	_check(enemies[0].hp < 340.0, "ATK damages (hp %.1f)" % enemies[0].hp)
	await _step(240)
	_check(_player._ground_marks.is_idle(), "all ground marks faded")
	_check(most_impacts <= 12 and most_scratches <= 40, "mark pools (%d impacts, %d scratches)" % [most_impacts, most_scratches])
	_check(_player._sword_vfx.is_idle(), "all impact layers finished")
	_check(get_node_count() <= nodes_before + 1, "no leftover nodes (%d -> %d)" % [nodes_before, get_node_count()])
	await _ground_review(enemies)
	# Buttons.
	for item in [["evade", _player.evade_button_center(view)], ["skill", _player.skill_button_center(view)], ["ult", _player.ult_button_center(view)]]:
		await _step(150)
		enemies[0].global_position = _player.global_position + _player._visual.global_basis.z * 4.0
		_player.energy = 1.0
		_touch(item[1], true)
		await _step(4)
		if item[0] == "evade":
			_check(_player._evade_timer > 0.0, "EVADE starts the dash")
			_touch(item[1], false)
			await _shot("20_evade")
		else:
			_check(_player._shot_timer > 0.0 and _player.selected_skill == (0 if item[0] == "skill" else 1), item[0] + " casts on the press")
			_touch(item[1], false)
			for i in 14 if item[0] == "skill" else 34:
				await _step(8)
				await _shot("2x_%s_%02d" % [item[0], i])
	# Joystick by touch, with nobody in her way.
	await _step(150)
	for enemy in enemies:
		enemy.set_physics_process(false)
		enemy.global_position = _player.global_position + Vector3(25, 0, 25)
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
	# Phones are wider than the mockup: the cluster must stay in its corner.
	for wide in [Vector2i(1920, 864), Vector2i(1440, 1080)]:
		root.size = wide
		await _step(5)
		await _shot("50_ui_%dx%d" % [wide.x, wide.y])
		var area := root.get_visible_rect().size
		_check_buttons(area)
	print("VISUAL_REVIEW_FAILED" if _failed else "VISUAL_REVIEW_OK")
	quit(1 if _failed else 0)
