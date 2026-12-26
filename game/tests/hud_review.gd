extends SceneTree
## The HUD: one slanted black panel at the top left with a round map that follows
## her, portrait and bars; four buttons with line icons; no spear, no auto aim switch.
var _player: CharacterBody3D
var _world: Node3D
var _map: Control
var _overlay: Control
var _out := ""
var _failed := false
# Viewport.UpdateMode values (the named constants do not resolve in
# this Godot build, so the stable integers are used directly).
const _VP_DISABLED := 0 # UPDATE_DISABLED
const _VP_ALWAYS := 4 # UPDATE_ALWAYS

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print(("CHECK ok " if ok else "CHECK FAILED ") + label)
	_failed = _failed or not ok

func _step(count := 1) -> void:
	# CI renders on software GL (no GPU), so drawing every waiting frame was
	# most of the review's wall time. The checks only read physics state, so
	# the viewport stops drawing while waiting (physics is unaffected) and
	# _shot turns it back on for the capture.
	root.render_target_update_mode = _VP_DISABLED
	for i in count:
		await physics_frame
	root.render_target_update_mode = _VP_ALWAYS

func _teleport(at: Vector2) -> void:
	_player.global_position = Vector3(at.x, _world.ground_at(at) + 0.05, at.y)
	_player.velocity = Vector3.ZERO
	_player._pivot.global_position = _player._camera_anchor()

func _shot(label: String) -> void:
	if _out.is_empty():
		return
	root.render_target_update_mode = _VP_ALWAYS
	for i in 2:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(_out.path_join(label + ".jpg"), 0.92)

func _touch(at: Vector2, down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = 3
	touch.position = at
	touch.pressed = down
	root.push_input(touch, true)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _step(90)
	_player = scene.find_child("Player", true, false)
	_world = _player.get_parent()
	_map = scene.find_child("MiniMap", true, false)
	_overlay = scene.find_child("TouchOverlay", true, false)
	_check(scene.find_child("AutoAimButton", true, false) == null, "no auto aim switch")
	_check(scene.find_children("*", "Label", true, false).filter(func(l): return "lempar" in l.text or "tahan" in l.text.to_lower()).is_empty(), "no throwing hint")
	_check(scene.find_child("HeldSpear", true, false) == null, "no spear in her hand")
	_check(_overlay._icons.has("portrait") and _map._picture != null and _overlay._strokes.size() == 4 and _overlay._label.has_char(65), "portrait, map, typeface and line icons loaded")
	var panel: Rect2 = _overlay._parts.status._area
	_check(panel.encloses(_map.get_global_rect()), "the map lies inside the panel")
	_check(panel.size.x * panel.size.y < 0.6 * 1097.0 * 306.0 * pow(_overlay._u, 2.0), "the panel takes %.0f %% of the old one" % (100.0 * panel.size.x * panel.size.y / (1097.0 * 306.0 * pow(_overlay._u, 2.0))))
	await _shot("01_rumah")
	# The map follows her and she stays in its middle.
	var middle: Vector2 = _map.size * 0.5
	for spot in [["02_hutan", Vector2(-40, -4)], ["03_danau", Vector2(4, -8)], ["04_area_musuh", Vector2(-20, 14)], ["05_pantai", Vector2(56, -19)], ["06_arena", Vector2(52.8, 30)]]:
		_teleport(spot[1])
		await _step(30)
		var here: Vector2 = _map.world_to_map(Vector2(_player.global_position.x, _player.global_position.z))
		_check(here.distance_to(middle) < 0.5, "%s: she is in the middle of the map" % spot[0])
		await _shot(spot[0])
	var arena: Vector3 = _world.place("arena")
	_check(_map.world_to_map(Vector2(arena.x, arena.z)).distance_to(middle) < _map.size.x * 0.5, "beside the arena the map shows it")
	_check(_map.world_to_map(Vector2(_player.home.x, _player.home.z)).distance_to(middle) > _map.size.x, "and no longer the whole island")
	# A tap on the small map opens the Full Map; a tap outside the ring does nothing.
	var rect := _map.get_global_rect()
	_touch(rect.position + rect.size * 1.02, true)
	_touch(rect.position + rect.size * 1.02, false)
	await _step(3)
	_check(_player.global_position.distance_to(_player.home) > 20.0 and not _player.full_map_open, "a tap in the corner outside the ring does nothing")
	_touch(rect.get_center(), true)
	_touch(rect.get_center(), false)
	await _step(15)
	_check(_player.full_map_open and _player.get_full_map().visible, "a tap on the small map opens the full map")
	_check(_player.get_full_map().get_destinations().size() == 8, "full map lists 8 destinations across both islands")
	await _shot("06b_peta_penuh")
	# Teleport home via the full map (shows calm RPG loading screen).
	_player.get_full_map().teleport_to_id("home")
	for i in 14:
		await process_frame
	await _shot("06c_layar_muat")
	var wait_tp := 0
	while (bool(scene.get("_transitioning")) or _player.full_map_open or (scene.get("loading_screen") != null and bool(scene.get("loading_screen").get("active")))) and wait_tp < 180:
		await _step(2)
		wait_tp += 2
	await _step(15)
	_check(_player.global_position.distance_to(_player.home) < 0.6, "teleporting home from the full map lands at home")
	await _shot("07_pulang")
	# House interior & bed rest.
	_player.apply_enter_house()
	await _step(25)
	_check(_player.inside_house and bool(_world.get("inside_house")), "entering the house interior switches cleanly indoors")
	await _shot("06d_dalam_rumah")
	_player.lie_down_on_bed()
	await _step(45)
	_check(_player.resting_on_bed and _player.health == _player.max_health, "Zhao lies down on the bed and restores health")
	await _shot("06e_berbaring")
	_player.wake_up_from_bed()
	await _step(20)
	_check(not _player.resting_on_bed, "Zhao can wake up from the bed")
	_player.apply_exit_house()
	await _step(20)
	_check(not _player.inside_house and not bool(_world.get("inside_house")), "exiting the house restores the island outdoors")
	# Bars.
	_player.receive_enemy_damage(500.0)
	await _step(60)
	_check(absf(_overlay._shown_health - 748.0) < 1.0, "the health bar follows her health")
	await _shot("08_darah_kurang")
	var view := root.get_visible_rect().size
	_player.energy = 0.0
	await _step(30)
	_check(not _player.cast_skill(1) and _overlay._ult_full == 0.0, "ULT waits for its energy")
	_player.energy = 0.6
	await _step(30)
	_check(absf(_overlay._shown_ult - 0.6) < 0.01, "the bar shows the energy")
	await _shot("08b_ult_separuh")
	_player.energy = 1.0
	_player.health = _player.max_health
	await _step(15)
	_touch(_player.ult_button_center(view), true)
	await _step(1)
	await _shot("09_ult_tekan")
	_check(_player._zhao.action_clip() == "SwitchIn_Attack_Ex_Start", "a press casts ULT at once, without holding")
	await _step(40)
	_check(_overlay._shown_ult < 0.1, "it uses up the whole bar (%.2f)" % _overlay._shown_ult)
	await _shot("10_ult_isi")
	_touch(_player.ult_button_center(view), false)
	var waited := 0
	while _player._zhao._native_action and waited < 900:
		_player.health = _player.max_health
		await _step(1)
		waited += 1
	await _step(20)
	_check(waited > 100 and Engine.time_scale == 1.0 and not _player.cast_skill(1), "and cannot be cast again without new energy")
	# Ensure Zhao is healthy, grounded, and free of lingering actions before casting SKILL.
	var prep_skill := 0
	while (bool(_player._zhao._native_action) or float(_player._shot_timer) > 0.0 or float(_player._sword_time) > 0.0 or not _player.is_on_floor()) and prep_skill < 180:
		_player.health = _player.max_health
		await _step(1)
		prep_skill += 1
	_player.health = _player.max_health
	# Face open clearing so the thrown ice bolt has clean flight space and isn't instantly eaten by a close enemy.
	_player._visual.rotation.y = PI
	_touch(_player.skill_button_center(view), true)
	_touch(_player.skill_button_center(view), false)
	var saw_ice := false
	var saw_spear := false
	var watch_frames := 0
	for _f in 55:
		_player.health = _player.max_health
		await _step(1)
		watch_frames += 1
		if _world.find_child("FlightSpear", true, false) != null:
			saw_spear = true
		if _world.find_child("MagicProjectile", true, false) != null:
			saw_ice = true
			break
	print("SKILL diag: frames=%d selected=%s shot_timer=%.2f saw_ice=%s saw_spear=%s clip=%s" % [watch_frames, _player.selected_skill, _player._shot_timer, saw_ice, saw_spear, _player._zhao.action_clip()])
	_check(saw_ice and not saw_spear, "SKILL throws ice, not a spear")
	await _shot("11_skill")
	await _step(60) # Pacing only: let the bolt fly before the ATK shot.
	_touch(_player.sword_button_center(view), true)
	_touch(_player.sword_button_center(view), false)
	await _step(6)
	await _shot("12_atk")
	await _step(40)
	# The finisher blows call down the original Vefects zap: the last strike of
	# the combo (ice blue) and the closing blow of the charge (hold) attack
	# (fire red), each on the enemy it lands on.
	var zap_enemy: Node3D = null
	for candidate in get_nodes_in_group("targetable_enemies"):
		if is_instance_valid(candidate) and not bool(candidate.get("dead")):
			zap_enemy = candidate
			break
	if zap_enemy != null:
		_teleport(Vector2(zap_enemy.global_position.x - 1.7, zap_enemy.global_position.z))
		_player.health = _player.max_health
		var toward := zap_enemy.global_position - _player.global_position
		_player._visual.rotation.y = atan2(toward.x, toward.z)
		_player.selected_skill = 0
		var zaps: int = _player.zap_strikes
		var tries := 0
		while _player.zap_strikes == zaps and tries < 120:
			zap_enemy.hp = zap_enemy.max_hp
			_player.request_sword_attack()
			await _step(3)
			tries += 1
			if tries % 4 == 0:
				_player.health = _player.max_health
		_check(_player.zap_strikes > zaps, "zap strikes on the final combo hit")
		_check(_world.find_child("VFX_Zap_02_Blue", true, false) != null, "the blue zap stands at the combo hit")
		await _shot("14_zap_combo")
		await _shot("14_zap_combo_b")
		# The zone stays lit and damaging: keep the enemy standing in it with
		# no attacks from her and watch its health tick down on zap time alone.
		await _step(30)
		var zap_at := zap_enemy.global_position
		zap_enemy.global_position = zap_at
		var hp_before: float = zap_enemy.hp
		for i in 24:
			await _step(3)
			zap_enemy.global_position = zap_at
			_player.health = _player.max_health
			if i == 12:
				await _shot("14_zap_combo_still")
		_check(_world.find_child("VFX_Zap_02_Blue", true, false) != null, "the blue zap is still lit seconds later")
		_check(zap_enemy.hp < hp_before, "the lit zone ticks damage into the enemy standing in it")
		await _shot("14_zap_combo_still_b")
		await _step(6)
		await _shot("14_zap_combo_still_c")
		_teleport(Vector2(zap_enemy.global_position.x - 1.7, zap_enemy.global_position.z))
		_player.health = _player.max_health
		toward = zap_enemy.global_position - _player.global_position
		_player._visual.rotation.y = atan2(toward.x, toward.z)
		_player.selected_skill = 1
		zaps = _player.zap_strikes
		_player._hold_attack(777)
		tries = 0
		while _player.zap_strikes == zaps and tries < 240:
			await _step(2)
			tries += 1
			if tries % 10 == 0:
				zap_enemy.hp = zap_enemy.max_hp
				_player.health = _player.max_health
		_player._let_go_attack(777)
		_check(_player.zap_strikes > zaps, "zap strikes on the charge attack's closing blow")
		_check(_world.find_child("VFX_Zap_01_Red", true, false) != null, "the red zap stands at the charge's closing blow")
		await _shot("15_zap_charge")
		await _shot("15_zap_charge_b")
		await _step(55)
		await _shot("15_zap_charge_still")
		await _step(6)
		await _shot("15_zap_charge_still_b")
	# The stick only exists while a thumb holds it: press low-left, drag,
	# release. She walks a little while held; the shots show it come and go.
	var press := Vector2(view.x * 0.27, view.y * 0.78)
	_touch(press, true)
	await _step(3)
	_check(_player.stick_touch != -1, "the stick appears under the thumb")
	var drag := InputEventScreenDrag.new()
	drag.index = 3
	drag.position = press + Vector2(34, -26)
	drag.relative = Vector2(34, -26)
	root.push_input(drag, true)
	await _step(3)
	await _shot("16_stick_held")
	_touch(drag.position, false)
	await _step(3)
	_check(_player.stick_touch == -1, "the stick is gone on release")
	await _shot("17_stick_released")
	# Without the switch her attacks still turn to an enemy beside her.
	# (Checked without drawing: the drawn run is slow.)
	for skill in [-1, 0, 1] if _out.is_empty() else []:
		var enemy: Node3D = _world.get_node("WaterMonster1")
		_teleport(Vector2(enemy.global_position.x - 2.4, enemy.global_position.z))
		_player.health = _player.max_health
		_player._visual.rotation.y = PI * 0.25
		await _step(2)
		# Somebody may be hitting her just now.
		var free := 0
		while _player._zhao._native_action and free < 300:
			await _step(1)
			free += 1
		var hp: float = enemy.hp
		_player.energy = 1.0
		var started: bool = _player.request_sword_attack() if skill < 0 else _player.cast_skill(skill)
		print("AIM started %s, target %s, timers %.2f %.2f %.2f, action %s, floor %s, enemy at %.2f m, hp %.0f dead %s in group %s" % [started, _player._sword_target, _player._shot_timer, _player._sword_time, _player._death_timer, _player._zhao.action_clip(), _player.is_on_floor(), _player._flat_offset(enemy).length(), enemy.hp, enemy.dead, enemy.is_in_group("targetable_enemies")])
		_check(started and _player._is_target(_player._sword_target), "%s aims by itself" % ["ATK", "SKILL", "ULT"][skill + 1])
		for i in 90 if skill < 1 else 200:
			_player.health = _player.max_health
			await _step(1)
		_check(not is_instance_valid(enemy) or enemy.hp < hp or enemy.dead, "and hits")
		var wait_act := 0
		while _player._zhao._native_action and wait_act < 600:
			await _step(1)
			wait_act += 1
		var wait_shot := 0
		while _player._shot_timer > 0.0 and wait_shot < 300:
			await _step(1)
			wait_shot += 1
		if skill < 1:
			enemy.hp = enemy.max_hp
			await _step(620 if enemy.dead else 30)
	_player.return_home()
	await _step(60)
	# The character screen shares the look.
	var wardrobe := scene.find_child("Wardrobe", true, false)
	wardrobe.open_wardrobe()
	await _step(60)
	_check(wardrobe._panel.visible and not _overlay.visible, "the character screen opens")
	await _shot("13_karakter")
	wardrobe.close_wardrobe()
	await _step(60)
	_check(_overlay.visible and _map.visible and not _player.wardrobe_open, "and closes again")
	for wide in [Vector2i(1920, 1080), Vector2i(1440, 1080), Vector2i(2400, 1080)]:
		if _out.is_empty():
			break
		root.size = wide
		await _step(12)
		await _shot("20_layar_%dx%d" % [wide.x, wide.y])
	print("UI_REVIEW_FAILED HUD_REVIEW_FAILED" if _failed else "UI_REVIEW_OK HUD_REVIEW_OK")
	quit(1 if _failed else 0)
