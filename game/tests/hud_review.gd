extends SceneTree
## The HUD: one slanted black panel at the top left with a round map that follows
## her, portrait and bars; four buttons with line icons; no spear, no auto aim switch.
var _player: CharacterBody3D
var _world: Node3D
var _map: Control
var _overlay: Control
var _out := ""
var _failed := false

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	print(("CHECK ok " if ok else "CHECK FAILED ") + label)
	_failed = _failed or not ok

# ViewportUpdateMode ints: 0 = DISABLED, 4 = ALWAYS (RenderingServer).
func _set_draw(on: bool) -> void:
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), 4 if on else 0)

func _step(count := 1) -> void:
	# Software GL redraws are the review's wall clock; the checks read
	# physics state only, so drawing pauses while waiting on physics.
	_set_draw(false)
	for i in count:
		await physics_frame
	_set_draw(true)

func _pick_foe() -> Node3D:
	for foe_v in get_nodes_in_group("targetable_enemies"):
		var foe := foe_v as Node3D
		if is_instance_valid(foe) and not foe.get("dead"):
			return foe
	return null


func _teleport(at: Vector2) -> void:
	_player.global_position = Vector3(at.x, _world.ground_at(at) + 0.05, at.y)
	_player.velocity = Vector3.ZERO
	_player._pivot.global_position = _player._camera_anchor()

func _shot(label: String) -> void:
	if _out.is_empty():
		return
	_set_draw(true)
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
	_check(scene.find_child("LoadingScreen", true, false) == null, "no loading screen stands between boot and the world")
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
	_check(_player.get_full_map().get_destinations().size() == 9, "full map lists 9 destinations across both islands")
	await _shot("06b_peta_penuh")
	# Teleport home via the full map.
	_player.get_full_map().teleport_to_id("home")
	for i in 14:
		await process_frame
	var wait_tp := 0
	while (bool(scene.get("_transitioning")) or _player.full_map_open) and wait_tp < 180:
		await _step(2)
		wait_tp += 2
	await _step(15)
	_check(_player.global_position.distance_to(_player.home) < 0.6, "teleporting home from the full map lands at home")
	await _shot("07_pulang")
	# The GLB front door: she walks in through it (no button, no teleport),
	# the tile floor and bed are inside, the windows see through, the rain
	# stays out, and she walks back out the same door.
	var door_out: Vector3 = _world.call("house_door_pos")
	var iw: Vector3 = (_world.get("house_interior") as Node3D).global_position
	_teleport(Vector2(door_out.x, door_out.z + 0.8))
	await _step(45)
	_check(float(_world.get("_door_angle")) > 1.2, "the front door swings open as she approaches")
	await _shot("06d_pintu_terbuka")
	_player.global_position = iw + Vector3(1.45, 0.1, 2.2)
	await _step(15)
	_check(_player.inside_house and bool(_world.get("inside_house")), "walking through the door puts her indoors")
	await _shot("06e_dalam_rumah")
	# Face the front window from inside: the glass is see-through now.
	_player.global_position = iw + Vector3(2.3, 0.1, 2.4)
	_player._yaw = PI
	_player._pitch = -0.18
	_player._update_camera()
	await _step(25)
	await _shot("06f_jendela")
	# Rain stays out while she is indoors, falls again outside.
	var weather: Node = _world.get("weather")
	weather.call("force_shower", 1)
	await _step(20)
	var rain_node: Node = weather.get("_rain")
	_check(not rain_node.is_playing(), "rain stays out of the house")
	_player.global_position = door_out + Vector3(0.0, 0.1, 0.6)
	await _step(60)
	_check(not _player.inside_house and rain_node.is_playing(), "rain falls again once she steps out")
	weather.call("force_shower", -1)
	# North-west of the house: the side porch deck; south-west: the old
	# road linked around the corner to the door path.
	_teleport(Vector2(-69.0, 17.5))
	_player._yaw = atan2(-(-57.6 - _player.global_position.x), -(25.4 - _player.global_position.z))
	_player._pitch = -0.35
	_player._update_camera()
	await _step(20)
	await _shot("06h_porch_utara")
	_teleport(Vector2(-65.5, 32.5))
	_player._yaw = atan2(-(-58.0 - _player.global_position.x), -(28.5 - _player.global_position.z))
	_player._pitch = -0.45
	_player._update_camera()
	await _step(20)
	await _shot("06i_jalan_lama")
	# Bed rest heals, then wake and walk out through the same door.
	_player.global_position = iw + Vector3(-1.05, 0.1, -1.45)
	await _step(12)
	_player.health = 40.0
	_player.lie_down_on_bed()
	await _step(45)
	_check(_player.resting_on_bed and _player.health == _player.max_health, "Zhao lies down on the bed and restores health")
	await _shot("06g_berbaring")
	_player.wake_up_from_bed()
	await _step(20)
	_check(not _player.resting_on_bed, "Zhao can wake up from the bed")
	_player.global_position = door_out + Vector3(0.0, 0.1, 0.6)
	await _step(15)
	_check(not _player.inside_house and not bool(_world.get("inside_house")), "exiting through the front door restores the outdoors")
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
	# The ULT leap may have carried her indoors through the open door; the
	# SKILL button is ignored inside, so stand in the open before casting.
	_teleport(Vector2(-25.0, 15.0))
	await _step(10)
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
	# Character select: Maid and Miyabi swap in live, each on her own rig.
	wardrobe.open_wardrobe()
	await _step(60)
	var maid_button := wardrobe.find_child("CharacterMaid", true, false) as Button
	_check(maid_button != null, "the character screen offers Maid")
	if maid_button != null:
		wardrobe._choose_character("maid")
		await _step(30)
		_check(_player.character_id == "maid", "Maid becomes the playable character")
		_check(_player._zhao.get_script().resource_path.ends_with("MaidVisual.gd"), "Maid visual drives the body")
		await _shot("73_maid_karakter")
		wardrobe.close_wardrobe()
		await _step(45)
		# Stroll check away from every foe, so the city idle set is active.
		var maid_foe_spots := {}
		for foe_v in get_nodes_in_group("targetable_enemies"):
			var foe_n := foe_v as Node3D
			if is_instance_valid(foe_n):
				maid_foe_spots[foe_n] = foe_n.global_position
				foe_n.global_position += Vector3(300.0, 50.0, 300.0)
		_player.return_home()
		_player._combat_hold = 0.0
		await _step(45)
		var maid_skel: Skeleton3D = _player._zhao.get("skeleton")
		if maid_skel != null:
			for bn in ["Root", "J_Bip_C_Hips", "J_Bip_C_Head", "J_Bip_R_Hand", "J_Bip_L_Foot"]:
				var bi := maid_skel.find_bone(bn)
				if bi >= 0:
					print("MAIDBONE ", bn, " global=", (maid_skel.global_transform * maid_skel.get_bone_global_pose(bi)).origin)
		for mi_v in _player._zhao.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_v as MeshInstance3D
			var ga: AABB = mi.global_transform * mi.get_aabb()
			print("MAIDMESH ", mi.name, " vis=", mi.visible, " size=", ga.size, " pos=", ga.position)
		var maid_stroll := false
		for maid_s in 300:
			if _player._zhao.playing_clip() == "MainCity_Idle_Loop":
				maid_stroll = true
				break
			await _step(1)
		_check(maid_stroll, "Maid settles into the strolling idle")
		await _step(60)
		await _shot("74_maid_idle")
		if maid_skel != null:
			for side in ["L", "R"]:
				var ua := maid_skel.find_bone("J_Bip_" + side + "_UpperArm")
				var la := maid_skel.find_bone("J_Bip_" + side + "_LowerArm")
				var ha := maid_skel.find_bone("J_Bip_" + side + "_Hand")
				if ua >= 0 and la >= 0 and ha >= 0:
					var pu: Vector3 = maid_skel.get_bone_global_pose(ua).origin
					var pl: Vector3 = maid_skel.get_bone_global_pose(la).origin
					var ph: Vector3 = maid_skel.get_bone_global_pose(ha).origin
					print("MAIDARM ", side, " upper_dir=", (pl - pu).normalized(), " fore_dir=", (ph - pl).normalized(), " hand_y=", ph.y)
		for foe_n in maid_foe_spots.keys():
			if is_instance_valid(foe_n):
				foe_n.global_position = maid_foe_spots[foe_n]
		var maid_weapons_v = _player._zhao.get("_weapons")
		var maid_weapons: Array = maid_weapons_v if maid_weapons_v is Array else []
		var maid_sword_hidden := true
		for w_v in maid_weapons:
			maid_sword_hidden = maid_sword_hidden and not (w_v as Node3D).visible
		_check(maid_sword_hidden, "Maid sword stays off while she strolls unarmed")
		var maid_foe: Node3D = _pick_foe()
		if maid_foe != null:
			maid_foe.hp = maid_foe.max_hp
			_player.return_home()
			await _step(30)
			_teleport(Vector2(maid_foe.global_position.x - 2.4, maid_foe.global_position.z))
			_player.health = _player.max_health
			_player._visual.rotation.y = PI * 0.25
			await _step(30)
			var maid_hp: float = maid_foe.hp
			var maid_started: bool = _player.request_sword_attack()
			_check(maid_started, "Maid starts her combo")
			var maid_swing := false
			for maid_i in 24:
				await _step(1)
				if _player._zhao.action_clip() == "Attack_Normal_01":
					maid_swing = true
					break
			_check(maid_swing, "Maid swings with Zhao's combo clip")
			var maid_sword_out := false
			for w_v in maid_weapons:
				maid_sword_out = maid_sword_out or (w_v as Node3D).visible
			_check(maid_sword_out, "Maid sword is out while she fights")
			await _step(8)
			await _shot("75_maid_serang")
			var maid_wait := 0
			while _player._zhao._native_action and maid_wait < 600:
				_player.health = _player.max_health
				await _step(1)
				maid_wait += 1
			_check(not is_instance_valid(maid_foe) or maid_foe.hp < maid_hp or maid_foe.dead, "Maid hits land")
			if is_instance_valid(maid_foe) and not maid_foe.dead:
				maid_foe.hp = maid_foe.max_hp
				_teleport(Vector2(maid_foe.global_position.x - 3.0, maid_foe.global_position.z))
				_player._yaw = PI
				_player.set_move_input(Vector2(0.0, -1.0))
				var maid_run := false
				for maid_r in 240:
					await _step(1)
					if _player._zhao.playing_clip() == "Run_Loop":
						maid_run = true
						break
				_check(maid_run, "Maid battle-run uses the weapon-drag run near an enemy")
				_player.set_move_input(Vector2.ZERO)
				await _step(15)
	_player.set_move_input(Vector2.ZERO)
	_player.return_home()
	await _step(60)
	wardrobe.open_wardrobe()
	await _step(60)
	var miyabi_button := wardrobe.find_child("CharacterMiyabi", true, false) as Button
	_check(miyabi_button != null, "the character screen offers Miyabi")
	if miyabi_button != null:
		wardrobe._choose_character("miyabi")
		await _step(30)
		_check(_player.character_id == "miyabi", "Miyabi becomes the playable character")
		_check(_player._zhao.get_script().resource_path.ends_with("MiyabiVisual.gd"), "Miyabi visual drives the body")
		await _shot("76_miyabi_karakter")
		wardrobe.close_wardrobe()
		await _step(45)
		var miyabi_weapons_v = _player._zhao.get("_weapons")
		var miyabi_weapons: Array = miyabi_weapons_v if miyabi_weapons_v is Array else []
		for mi_v in _player._zhao.find_children("*", "MeshInstance3D", true, false):
			var mi := mi_v as MeshInstance3D
			var ga: AABB = mi.global_transform * mi.get_aabb()
			print("MIYABIMESH ", mi.name, " vis=", mi.visible, " size=", ga.size, " pos=", ga.position)
		var miyabi_worn := false
		for w_v in miyabi_weapons:
			if String((w_v as Node3D).name) == "Unagi_Weapon02":
				miyabi_worn = (w_v as Node3D).visible
		_check(miyabi_worn, "Miyabi sheathed katana stays worn at her hip")
		var miyabi_foe: Node3D = _pick_foe()
		if miyabi_foe != null:
			miyabi_foe.hp = miyabi_foe.max_hp
			_player.return_home()
			await _step(30)
			_teleport(Vector2(miyabi_foe.global_position.x - 2.4, miyabi_foe.global_position.z))
			_player.health = _player.max_health
			_player._visual.rotation.y = PI * 0.25
			await _step(30)
			var miyabi_hp: float = miyabi_foe.hp
			var miyabi_started: bool = _player.request_sword_attack()
			_check(miyabi_started, "Miyabi starts her combo")
			var miyabi_swing := false
			for miyabi_i in 24:
				await _step(1)
				if _player._zhao.action_clip() == "Attack_Normal_01":
					miyabi_swing = true
					break
			_check(miyabi_swing, "Miyabi swings with her own combo clip")
			var miyabi_drawn := false
			for w_v in miyabi_weapons:
				if String((w_v as Node3D).name) in ["Unagi_Weapon01", "Unagi_Weapon05"] and (w_v as Node3D).visible:
					miyabi_drawn = true
			_check(miyabi_drawn, "Miyabi drawn blade follows her attack")
			await _shot("77_miyabi_serang")
			var miyabi_wait := 0
			while _player._zhao._native_action and miyabi_wait < 600:
				_player.health = _player.max_health
				await _step(1)
				miyabi_wait += 1
			_check(not is_instance_valid(miyabi_foe) or miyabi_foe.hp < miyabi_hp or miyabi_foe.dead, "Miyabi hits land")
			if is_instance_valid(miyabi_foe) and not miyabi_foe.dead:
				miyabi_foe.hp = miyabi_foe.max_hp
				var miyabi_ready := 0
				while (_player._sword_time > 0.0 or _player._shot_timer > 0.0 or _player._zhao._native_action) and miyabi_ready < 600:
					_player.health = _player.max_health
					await _step(1)
					miyabi_ready += 1
				_player.health = _player.max_health
				_player.energy = 1.0
				var miyabi_skill: bool = _player.cast_skill(0)
				_check(miyabi_skill, "Miyabi casts her skill")
				var miyabi_skill_wait := 0
				while _player._shot_timer > 0.0 and miyabi_skill_wait < 400:
					await _step(1)
					miyabi_skill_wait += 1
	wardrobe.open_wardrobe()
	await _step(60)
	wardrobe._choose_character("zhao")
	await _step(30)
	_check(_player.character_id == "zhao", "Zhao is selectable again")
	wardrobe.close_wardrobe()
	await _step(45)
	_player.return_home()
	await _step(30)
	var zhao_foe: Node3D = _pick_foe()
	if zhao_foe != null:
		_teleport(Vector2(zhao_foe.global_position.x - 3.0, zhao_foe.global_position.z))
		_player._yaw = PI
		_player.set_move_input(Vector2(0.0, -1.0))
		var zhao_run := false
		for zhao_r in 240:
			await _step(1)
			if _player._zhao.playing_clip() == "Run_Loop":
				zhao_run = true
				break
		await _shot("78_zhao_lari_battle")
		_check(zhao_run, "Zhao battle-run drags her sword near an enemy")
		_player.set_move_input(Vector2.ZERO)
		await _step(15)
	_player.return_home()
	await _step(45)
	for wide in [Vector2i(1920, 1080), Vector2i(1440, 1080), Vector2i(2400, 1080)]:
		if _out.is_empty():
			break
		root.size = wide
		await _step(12)
		await _shot("20_layar_%dx%d" % [wide.x, wide.y])
	# The gear where the launcher button used to be opens the settings.
	var gear := scene.find_child("SettingsButton", true, false)
	_check(gear != null, "the settings gear is on the HUD")
	_check(scene.find_children("*", "Button", true, false).filter(func(b): return b.text == "Peluncur").is_empty(), "the Peluncur button is gone")
	if gear != null:
		gear.pressed.emit()
		await _step(2)
		var settings_early := scene.find_child("SettingsPanel", true, false)
		var panel_early: Control = (settings_early.find_child("Panel", true, false) as Control) if settings_early != null else null
		var top_start := panel_early.offset_top if panel_early != null else 0.0
		await _step(30)
		var settings_panel := scene.find_child("SettingsPanel", true, false)
		_check(settings_panel != null and settings_panel.visible and _player.settings_open, "the gear opens the settings panel")
		var panel_box: Control = (settings_panel.find_child("Panel", true, false) as Control) if settings_panel != null else null
		_check(panel_early != null and panel_box != null and absf(panel_box.offset_top - top_start) > 100.0, "the settings panel slides in from above")
		if panel_box != null and settings_panel != null:
			var own_center := (settings_panel as Control).get_global_rect().get_center()
			var box_center := panel_box.get_global_rect().get_center()
			_check(absf(box_center.x - own_center.x) < 3.0 and absf(box_center.y - own_center.y) < 3.0, "the settings panel sits in the middle")
			_check(panel_box.size.x >= 700.0, "the settings panel is bigger")
		await _shot("21_pengaturan")
		if settings_panel != null:
			var close_b := settings_panel.find_child("CloseSettings", true, false)
			if close_b != null:
				close_b.pressed.emit()
				var close_guard := 0
				while settings_panel.visible and close_guard < 40:
					await _step(5)
					close_guard += 1
			_check(not settings_panel.visible and not _player.settings_open, "the settings panel closes")
	# The backpack hotbar along the bottom opens its paged box panel.
	var bp_button := scene.find_child("BackpackButton", true, false)
	_check(bp_button != null and scene.find_child("Hotbar", true, false) != null, "the backpack hotbar is along the bottom")
	var bp_bar := scene.find_child("Hotbar", true, false)
	if bp_bar != null:
		var bp_rect: Rect2 = bp_bar.get_global_rect()
		_check(bp_rect.size.x < root.size.x * 0.42 and bp_rect.size.y < 72.0, "the hotbar is small like the mockup (%.0fx%.0f of %.0f)" % [bp_rect.size.x, bp_rect.size.y, root.size.x])
		var backpacks_at: Array = []
		for c in scene.find_children("BackpackIcon", "TextureRect", true, false):
			backpacks_at.append("%dx%d@%d,%d" % [c.get_rect().size.x, c.get_rect().size.y, c.get_rect().position.x, c.get_rect().position.y])
		_check(not backpacks_at.is_empty(), "backpack icons drawn at (%s)" % ", ".join(backpacks_at))
		var bp_icon := bp_button.find_child("BackpackIcon", true, false) as TextureRect
		_check(bp_icon != null and bp_icon.get_global_rect().size.x <= bp_button.get_global_rect().size.x * 0.85, "the backpack icon fits inside its slot")
	await _shot("21_hotbar")
	if bp_button != null:
		bp_button.pressed.emit()
		await _step(30)
		var bp_panel := scene.find_child("BackpackPanel", true, false)
		_check(bp_panel != null and bp_panel.visible and _player.backpack_open, "the backpack icon opens the box panel")
		await _shot("22_ransel")
		if bp_panel != null:
			var bp_right := bp_panel.find_child("PageRight", true, false)
			if bp_right != null:
				bp_right.pressed.emit()
				await _step(10)
				_check(int(bp_panel.get_parent().get("_page")) == 1, "the right arrow turns the page")
		bp_button.pressed.emit()
		await _step(15)
		_check(bp_panel != null and not bp_panel.visible and not _player.backpack_open, "the backpack panel closes again")
	# Farming: the axe button tight in the top-right row, its counters slide
	# out, six chops fell a tree (+3 wood each), six blows break a rock (+2).
	var axe_button := scene.find_child("AxeButton", true, false)
	var profile_button := scene.find_child("OpenCharacter", true, false)
	var gear_button := scene.find_child("SettingsButton", true, false)
	_check(axe_button != null and profile_button != null and gear_button != null, "the axe button joins the top-right row")
	var farm_ui := scene.find_child("FarmingUI", true, false)
	var farm := scene.find_child("Farming", true, false)
	var wood_label := scene.find_child("WoodCount", true, false) as Label
	var stone_label := scene.find_child("StoneCount", true, false) as Label
	_check(farm_ui != null and farm != null and wood_label != null and stone_label != null, "the farming logic and counters exist")
	if farm != null:
		farm.set("tree_respawn", 6.0)
		farm.set("rock_respawn", 5.0)
	if axe_button != null and profile_button != null and gear_button != null:
		var axe_rect: Rect2 = axe_button.get_global_rect()
		var profile_rect: Rect2 = profile_button.get_global_rect()
		var gear_rect: Rect2 = gear_button.get_global_rect()
		_check(axe_rect.position.y == profile_rect.position.y and profile_rect.position.y == gear_rect.position.y, "the top-right buttons share one line")
		_check(profile_rect.size == Vector2(48, 48) and axe_rect.size == Vector2(48, 48), "profile, axe and gear all wear 48 x 48")
		_check(gear_rect.position.x - profile_rect.end.x > 0.0 and gear_rect.position.x - profile_rect.end.x <= 12.0 and profile_rect.position.x - axe_rect.end.x > 0.0 and profile_rect.position.x - axe_rect.end.x <= 12.0, "profile tight beside the gear, axe tight beside the profile")
	if axe_button != null:
		axe_button.pressed.emit()
		await _step(45)
	if farm_ui != null and farm != null:
		_check(bool(farm_ui.get("_flyout_open")), "the axe button slides the counters out")
		_check(wood_label.text == str(int(farm.get("wood"))) and stone_label.text == str(int(farm.get("stone"))), "the counters show the gathered amounts")
		await _shot("23_kapak")
	# The counters drop below the axe button now, not out to the side.
	var flyout := farm_ui.get("_flyout") as Control
	_check(flyout != null and flyout.offset_top >= 64.0, "the axe counters drop below the button")
	# Coin wallet beside the shop button: wood+stone, compact, uncapped.
	var coin_label := scene.find_child("CoinCount", true, false) as Label
	_check(coin_label != null, "the coin wallet sits by the shop button")
	if farm != null and coin_label != null:
		var keep_wood := int(farm.get("wood"))
		var keep_stone := int(farm.get("stone"))
		farm.set("wood", 999)
		farm.set("stone", 1)
		farm.emit_signal("counts_changed", 999, 1, "")
		await _step(3)
		_check(coin_label.text == "1k", "1000 coin displays as 1k (now %s)" % coin_label.text)
		farm.set("wood", 1500)
		farm.set("stone", 500)
		farm.emit_signal("counts_changed", 1500, 500, "")
		await _step(3)
		_check(coin_label.text == "2k", "2000 coin displays as 2k (now %s)" % coin_label.text)
		farm.set("wood", keep_wood)
		farm.set("stone", keep_stone)
		farm.emit_signal("counts_changed", keep_wood, keep_stone, "")
	var home_v = _world.get("home")
	var home_pos: Vector3 = home_v if home_v is Vector3 else Vector3.ZERO
	var trees: Array = get_nodes_in_group("farm_tree")
	_check(not trees.is_empty(), "trees can be chopped")
	if farm != null and not trees.is_empty():
		# Pick a tree no enemy can steal her slashes from: within assist
		# range her blows dash to the enemy instead of landing here.
		var foes: Array = get_nodes_in_group("targetable_enemies")
		var tree: Node3D = null
		var tree_d := 1e9
		var fallback: Node3D = null
		var fallback_clear := -1.0
		for candidate_v in trees:
			var candidate := candidate_v as Node3D
			var clear := 1e9
			for foe_v in foes:
				clear = minf(clear, candidate.global_position.distance_to((foe_v as Node3D).global_position))
			if clear > fallback_clear:
				fallback_clear = clear
				fallback = candidate
			if clear > 8.0:
				var d := candidate.global_position.distance_to(home_pos)
				if d < tree_d:
					tree_d = d
					tree = candidate
		if tree == null:
			tree = fallback
		var wood_before: int = int(farm.get("wood"))
		for hit in 6:
			# Her combos rush forward, so stand her in front of the tree
			# again before each blow, as a player steering would.
			var fwd := -_player.global_transform.basis.z
			fwd.y = 0.0
			fwd = fwd.normalized()
			if fwd.length() < 0.1:
				fwd = Vector3.FORWARD
			_player.velocity = Vector3.ZERO
			_player.global_position = tree.global_position - fwd * 1.6
			await _step(4)
			_player.request_sword_attack()
			var guard := 0
			while int(farm.get("wood")) < wood_before + 3 * (hit + 1) and guard < 300:
				await _step(1)
				guard += 1
				if guard % 45 == 0:
					_player.request_sword_attack()
			if hit == 2:
				await _shot("24_pohon_geter")
		_check(int(farm.get("wood")) == wood_before + 18, "six chops give 3 wood each")
		_check(not tree.is_in_group("farm_tree"), "the felled tree leaves the choppable trees")
		await _step(35)
		await _shot("25_pohon_tumbang")
		var float_wood := scene.find_child("FloatText", true, false) as Label3D
		_check(float_wood != null and float_wood.text == "+3 Kayu", "a +3 wood number floats up on the chop")
		var guard2 := 0
		while tree.is_visible_in_tree() and guard2 < 300:
			await _step(5)
			guard2 += 5
		_check(not tree.is_visible_in_tree(), "the felled tree sinks away gradually")
		var guard3 := 0
		while not tree.is_visible_in_tree() and guard3 < 400:
			await _step(5)
			guard3 += 5
		_check(tree.is_visible_in_tree(), "the felled tree respawns after a delay, not at once")
	var rock_entries: Array = farm.get("_rocks") if farm != null else []
	var rock_idx := -1
	var rock_pos := Vector3.ZERO
	var rock_d := 1e9
	var rock_fallback := -1
	var rock_fallback_clear := -1.0
	for i in rock_entries.size():
		var entry_v: Dictionary = rock_entries[i]
		if bool(entry_v.get("dead", false)):
			continue
		var b: Transform3D = entry_v["base"]
		var clear_r := 1e9
		for foe_v in get_nodes_in_group("targetable_enemies"):
			clear_r = minf(clear_r, b.origin.distance_to((foe_v as Node3D).global_position))
		if clear_r > rock_fallback_clear:
			rock_fallback_clear = clear_r
			rock_fallback = i
		if clear_r > 8.0:
			var d := b.origin.distance_to(home_pos)
			if d < rock_d:
				rock_d = d
				rock_idx = i
				rock_pos = b.origin
	if rock_idx < 0 and rock_fallback >= 0:
		rock_idx = rock_fallback
		var fb: Transform3D = (rock_entries[rock_idx] as Dictionary)["base"]
		rock_pos = fb.origin
	_check(rock_idx >= 0, "rocks can be broken")
	var yields_seen := {}
	for e_v in (farm.get("_rocks") as Array):
		yields_seen[int((e_v as Dictionary)["yield"])] = true
	_check(yields_seen.size() > 1, "stone yield varies with the rock's size")
	if farm != null and rock_idx >= 0:
		var stone_before: int = int(farm.get("stone"))
		var rock_yield: int = int((farm.get("_rocks") as Array)[rock_idx]["yield"])
		for hit in 6:
			var fwd_r := -_player.global_transform.basis.z
			fwd_r.y = 0.0
			fwd_r = fwd_r.normalized()
			if fwd_r.length() < 0.1:
				fwd_r = Vector3.FORWARD
			_player.velocity = Vector3.ZERO
			_player.global_position = rock_pos - fwd_r * 1.5
			await _step(4)
			_player.request_sword_attack()
			var guard := 0
			while int(farm.get("stone")) < stone_before + rock_yield * (hit + 1) and guard < 300:
				await _step(1)
				guard += 1
				if guard % 45 == 0:
					_player.request_sword_attack()
			if hit == 2:
				await _shot("26_batu_geter")
		_check(int(farm.get("stone")) == stone_before + 6 * rock_yield, "six blows pay the rock's size in stone each")
		var float_stone := scene.find_child("FloatText", true, false) as Label3D
		_check(float_stone != null and float_stone.text == "+%d Batu" % rock_yield, "a stone number floats up on the blow")
		await _step(30)
		await _shot("27_batu_pecah")
		await _step(70)
		var rock_entry: Dictionary = (farm.get("_rocks") as Array)[rock_idx]
		var rock_mm := rock_entry["mm"] as MultiMesh
		var rock_base: Transform3D = rock_entry["base"]
		var rock_now: Transform3D = rock_mm.get_instance_transform(int(rock_entry["index"]))
		_check(rock_now.basis.get_scale().length() < rock_base.basis.get_scale().length() * 0.25, "the broken rock crumbles away gradually")
		var guard4 := 0
		while rock_now.basis.get_scale().length() < rock_base.basis.get_scale().length() * 0.9 and guard4 < 400:
			await _step(5)
			guard4 += 5
			rock_now = rock_mm.get_instance_transform(int(rock_entry["index"]))
		_check(rock_now.basis.get_scale().length() >= rock_base.basis.get_scale().length() * 0.9, "the broken rock respawns after a delay")
	# Far island trees chop and respawn too, not just the main island's.
	var far_entry: Dictionary = {}
	var far_fallback: Dictionary = {}
	var far_best_d := 1e9
	var far_fallback_clear := -1.0
	for e_v in (farm.get("_trees") as Array):
		var e_far: Dictionary = e_v
		if not bool(e_far.get("far", false)) or bool(e_far.get("gone", false)):
			continue
		var n_far := e_far["node"] as Node3D
		if n_far == null or not is_instance_valid(n_far):
			continue
		var clear_f := 1e9
		for foe_v in get_nodes_in_group("targetable_enemies"):
			clear_f = minf(clear_f, n_far.global_position.distance_to((foe_v as Node3D).global_position))
		if clear_f > far_fallback_clear:
			far_fallback_clear = clear_f
			far_fallback = e_far
		if clear_f > 8.0:
			var d_far := n_far.global_position.distance_to(Vector3(250.0, 0.0, -430.0))
			if d_far < far_best_d:
				far_best_d = d_far
				far_entry = e_far
	if far_entry.is_empty():
		far_entry = far_fallback
	_check(not far_entry.is_empty(), "the far island's trees can be chopped")
	if not far_entry.is_empty():
		var far_node := far_entry["node"] as Node3D
		var wood_before_far: int = int(farm.get("wood"))
		for hit in 6:
			var fwd_f := -_player.global_transform.basis.z
			fwd_f.y = 0.0
			fwd_f = fwd_f.normalized()
			if fwd_f.length() < 0.1:
				fwd_f = Vector3.FORWARD
			_player.velocity = Vector3.ZERO
			_player.global_position = far_node.global_position - fwd_f * 1.6
			await _step(4)
			_player.request_sword_attack()
			var guard_f := 0
			while int(farm.get("wood")) < wood_before_far + 3 * (hit + 1) and guard_f < 300:
				await _step(1)
				guard_f += 1
				if guard_f % 45 == 0:
					_player.request_sword_attack()
		_check(int(farm.get("wood")) == wood_before_far + 18, "six chops fell a far island tree")
		for e_v in (farm.get("_trees") as Array):
			var e_gone: Dictionary = e_v
			if bool(e_gone.get("far", false)) and bool(e_gone.get("gone", false)):
				far_entry = e_gone
				break
		_check(bool(far_entry.get("gone", false)), "the far tree leaves its place")
		await _step(35)
		await _shot("31_pohon_jauh")
		var guard5 := 0
		while bool(far_entry.get("gone", false)) and guard5 < 400:
			await _step(5)
			guard5 += 5
		_check(not bool(far_entry.get("gone", false)), "the far tree respawns after a delay")
	if axe_button != null and farm_ui != null:
		axe_button.pressed.emit()
		await _step(45)
		_check(not bool(farm_ui.get("_flyout_open")), "the axe button slides the counters back in")
	# The main map grew half as wide again to the west, planted and
	# choppable like the rest.
	var plan_w := 0.0
	var plan_v = _world.get("_plan")
	if plan_v is Dictionary:
		plan_w = float((plan_v as Dictionary)["world"][0])
	_check(absf(plan_w - 259.2) < 0.1, "the main map spans half as wide again to the west (%.1f m)" % plan_w)
	# Shop: her button beside the axe, same size and line; the profile button
	# wears the same plate now; buying spends wood/stone into the backpack.
	var shop_button := scene.find_child("ShopButton", true, false)
	var shop_ui := scene.find_child("ShopUI", true, false)
	var backpack_ui := scene.find_child("BackpackUI", true, false)
	_check(shop_button != null and shop_ui != null, "the shop button joins the top-right row")
	if shop_button != null and axe_button != null:
		var shop_rect: Rect2 = shop_button.get_global_rect()
		var axe_rect2: Rect2 = axe_button.get_global_rect()
		_check(shop_rect.size == axe_rect2.size and shop_rect.position.y == axe_rect2.position.y, "the shop button matches the axe in size and line")
		_check(axe_rect2.position.x - shop_rect.end.x > 0.0 and axe_rect2.position.x - shop_rect.end.x <= 12.0, "the shop sits tight beside the axe")
	if profile_button != null:
		var pbox := profile_button.get_theme_stylebox("normal") as StyleBoxFlat
		_check(pbox != null and pbox.bg_color.is_equal_approx(Color(0.40, 0.26, 0.18, 0.94)), "the profile button wears the same terracotta plate as its neighbours")
	if farm != null:
		var outside_trees := 0
		var inside_trees := 0
		for e_v in (farm.get("_trees") as Array):
			var e_new: Dictionary = e_v
			if bool(e_new.get("far", false)):
				continue
			var n_new := e_new["node"] as Node3D
			if n_new != null and is_instance_valid(n_new):
				if (n_new.global_position.x > 86.4 or n_new.global_position.x < -166.0) and n_new.global_position.z > -100.0:
					outside_trees += 1
				elif n_new.global_position.x <= 86.4 and n_new.global_position.x >= -166.0:
					inside_trees += 1
		_check(outside_trees == 0 and inside_trees >= 10, "every choppable tree stands on the main island (%d inside)" % inside_trees)
		farm.set("wood", 100)
		farm.set("stone", 100)
	if shop_button != null and backpack_ui != null and farm != null:
		shop_button.pressed.emit()
		await _step(20)
		var shop_panel := scene.find_child("ShopPanel", true, false)
		_check(shop_panel != null and shop_panel.visible and _player.shop_open, "the shop button opens the shop")
		await _shot("34_toko")
		var buy_fence := scene.find_child("Buy0", true, false)
		var wood_before_buy: int = int(farm.get("wood"))
		var fence_before: int = int(backpack_ui.call("item_count", "fence"))
		if buy_fence != null:
			buy_fence.pressed.emit()
			await _step(10)
		_check(int(farm.get("wood")) == wood_before_buy - 6, "buying the fence spends 6 wood")
		_check(int(backpack_ui.call("item_count", "fence")) == fence_before + 1, "the bought fence lands in the backpack")
		var buy_wall := scene.find_child("Buy3", true, false)
		var stone_before_buy: int = int(farm.get("stone"))
		if buy_wall != null:
			buy_wall.pressed.emit()
			await _step(10)
		_check(int(farm.get("stone")) == stone_before_buy - 10, "buying the stone wall spends 10 stone")
		_check(int(backpack_ui.call("item_count", "stone_wall")) == 1, "the stone wall lands in the backpack too")
		var prog := scene.find_child("Progression", true, false)
		_check(prog != null, "the progression tracker exists")
		var level_bar := scene.find_child("LevelBar", true, false)
		var lvl_label := scene.find_child("LevelLabel", true, false) as Label
		_check(level_bar != null and lvl_label != null, "the shop's top bar carries her level")
		var last_buy := scene.find_child("Buy170", true, false) as Button
		_check(last_buy != null and last_buy.disabled, "the finest pieces stay locked until her level rises")
		if prog != null:
			var lv_before: int = int(prog.get("level"))
			prog.call("add_exp", 250)
			await _step(10)
			_check(int(prog.get("level")) > lv_before, "experience from her work raises her level")
			_check(lvl_label != null and lvl_label.text == "Lv %d" % int(prog.get("level")), "the level bar follows the rise")
			var buy_floor := scene.find_child("Buy5", true, false) as Button
			_check(buy_floor != null and not buy_floor.disabled, "a level-2 floor unlocks once she rises")
			var wood_before_floor: int = int(farm.get("wood"))
			if buy_floor != null:
				buy_floor.pressed.emit()
				await _step(10)
			_check(int(farm.get("wood")) < wood_before_floor, "the unlocked floor spends wood")
			await _shot("39_toko_level2")
		await _shot("35_toko_beli")
		shop_button.pressed.emit()
		await _step(15)
		_check(shop_panel != null and not shop_panel.visible and not _player.shop_open, "the shop button closes the shop again")
		var bag_button := scene.find_child("BackpackButton", true, false)
		if bag_button != null:
			bag_button.pressed.emit()
			await _step(20)
			await _shot("36_ransel_beli")
			bag_button.pressed.emit()
			await _step(15)
	# Shoreline shots: the water must meet the sand without a ruled split.
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(-158.0, 2.0, 0.0)
	await _step(45)
	await _shot("28_pantai_barat")
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(-23.0, 2.0, -295.0)
	await _step(45)
	await _shot("29_pantai_jauh")
	var weather_node = _world.get("weather")
	if weather_node != null:
		weather_node.call("set_hour", 22.0)
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(-156.0, 2.0, -6.0)
	await _step(60)
	await _shot("30_malam_barat")
	# High shots: from above, the sea's colour gradient spreads across the
	# frame, so any ruled contour in it shows (the low shots compress it away).
	var hi_cam := Camera3D.new()
	hi_cam.fov = 55.0
	_world.add_child(hi_cam)
	hi_cam.global_position = _player.global_position + Vector3(10.0, 11.0, 6.0)
	hi_cam.look_at(_player.global_position + Vector3(-14.0, -1.0, -2.0), Vector3.UP)
	hi_cam.current = true
	await _step(12)
	await _shot("32_pantai_tinggi_malam")
	if weather_node != null:
		weather_node.call("set_hour", 12.0)
	await _step(45)
	await _shot("33_pantai_tinggi_siang")
	# The added country, high: west forest and east meadow under the same sky.
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(-135.0, 2.0, 0.0)
	await _step(45)
	hi_cam.global_position = _player.global_position + Vector3(10.0, 11.0, 6.0)
	hi_cam.look_at(_player.global_position + Vector3(-14.0, -1.0, -2.0), Vector3.UP)
	await _step(12)
	await _shot("37_barat_baru")
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(60.0, 2.0, 0.0)
	await _step(45)
	hi_cam.global_position = _player.global_position + Vector3(-10.0, 11.0, 6.0)
	hi_cam.look_at(_player.global_position + Vector3(14.0, -1.0, -2.0), Vector3.UP)
	await _step(12)
	await _shot("38_timur_baru")
	hi_cam.queue_free()
	if weather_node != null:
		weather_node.call("set_hour", 12.0)
	# Building placement: backpack piece -> hotbar -> hologram -> real piece.
	var placement := _world.find_child("Placement", true, false)
	_check(placement != null, "the placement mode exists in the world")
	var player_cam := _player.find_child("Camera3D", true, false) as Camera3D
	if player_cam != null:
		player_cam.current = true
	if backpack_ui != null and placement != null:
		backpack_ui.call("add_item", "fence")
		backpack_ui.call("add_item", "fence")
		var fence_slot: int = int(backpack_ui.call("assign_to_hotbar", "fence"))
		_check(fence_slot >= 0 and str(backpack_ui.call("hotbar_item", fence_slot)) == "fence", "a backpack piece moves into the long hotbar")
		var fences_before: int = int(backpack_ui.call("item_count", "fence"))
		var placed_before: int = int(placement.call("placed_count"))
		_check(bool(placement.call("begin", "fence")), "tapping the hotbar piece starts placing it")
		await _step(30)
		_check(placement.find_child("Hologram", true, false) != null, "a hologram follows her while placing")
		_check(bool(_player.get("placing")) and bool(_player.get("placement_cam")), "the camera moves closer while placing")
		await _shot("40_pasangan_hologram")
		_check(bool(placement.call("confirm")), "confirming plants the real piece")
		await _step(10)
		_check(int(backpack_ui.call("item_count", "fence")) == fences_before - 1, "placing spends one piece from the backpack")
		_check(int(placement.call("placed_count")) == placed_before + 1, "the placed piece is remembered")
		await _shot("41_pasangan_jadi")
		placement.call("cancel")
		await _step(10)
		_check(not bool(_player.get("placing")), "cancelling leaves placement mode")
	# Grid snap, blocked spots, and the hammer (demolish mode).
	var hammer := scene.find_child("HammerButton", true, false)
	_check(hammer != null, "the hammer sits in the hotbar's first slot")
	if backpack_ui != null and placement != null:
		backpack_ui.call("add_item", "crate")
		backpack_ui.call("add_item", "crate")
		backpack_ui.call("add_item", "roof_roundtiles_4x4")
		backpack_ui.call("add_item", "roof_roundtiles_4x4")
		_teleport(Vector2(28.0, 6.0))
		await _step(20)
		_check(bool(placement.call("begin", "crate")), "placing a crate starts")
		await _step(20)
		var ghost_now := placement.find_child("Hologram", true, false) as Node3D
		_check(ghost_now != null and absf(ghost_now.global_position.x - roundf(ghost_now.global_position.x)) < 0.01 and absf(ghost_now.global_position.z - roundf(ghost_now.global_position.z)) < 0.01, "the hologram snaps to the 1 m grid")
		_check(bool(placement.call("is_valid")), "open ground is a valid spot")
		_check(bool(placement.call("confirm")), "the crate plants on the grid")
		await _step(10)
		placement.call("cancel")
		await _step(10)
		_teleport(Vector2(32.0, -6.0))
		await _step(20)
		_check(bool(placement.call("begin", "roof_roundtiles_4x4")), "placing a roof starts")
		await _step(20)
		_check(bool(placement.call("is_valid")), "the roof spot is free")
		_check(bool(placement.call("confirm")), "the first roof plants")
		var ghost_roof := placement.find_child("Hologram", true, false) as Node3D
		var roof_spot := ghost_roof.global_position if ghost_roof != null else _player.global_position
		await _step(10)
		_player.velocity = Vector3.ZERO
		_player.global_position += Vector3(4.0, 0.0, 0.0)
		await _step(25)
		_check(not bool(placement.call("is_valid")), "a spot overlapping the first roof is refused")
		_check(not bool(placement.call("confirm")), "confirming a blocked spot plants nothing")
		await _shot("42_pasangan_terhalang")
		placement.call("cancel")
		await _step(10)
		var fwd2: Vector3 = placement.call("_player_forward")
		_player.velocity = Vector3.ZERO
		_player.global_position = Vector3(roof_spot.x, _player.global_position.y, roof_spot.z) - fwd2 * 2.3
		await _step(10)
		var placed_before_smash: int = int(placement.call("placed_count"))
		var roofs_before: int = int(backpack_ui.call("item_count", "roof_roundtiles_4x4"))
		placement.call("begin_demolish")
		await _step(20)
		_check(placement.call("target_piece") != null, "the hammer finds the piece in reach")
		await _shot("43_hancurkan")
		_check(bool(placement.call("confirm")), "confirming smashes the piece")
		await _step(10)
		_check(int(placement.call("placed_count")) == placed_before_smash - 1, "the smashed piece is forgotten")
		_check(int(backpack_ui.call("item_count", "roof_roundtiles_4x4")) == roofs_before, "smashing does not refund the piece")
		placement.call("cancel")
		await _step(10)
		_check(not bool(_player.get("placing")), "leaving demolish mode frees the camera")
	# Backpack <-> hotbar swapping, exhausted clearing, chosen slot dark.
	if backpack_ui != null and placement != null:
		backpack_ui.call("add_item", "gate")
		backpack_ui.call("add_item", "gate")
		backpack_ui.call("add_item", "wood_wall")
		var gate_slot: int = int(backpack_ui.call("assign_to_hotbar", "gate"))
		_check(gate_slot >= 0 and str(backpack_ui.call("hotbar_item", gate_slot)) == "gate", "gate assigned to the hotbar")
		backpack_ui.call("open_panel")
		await _step(12)
		var panel_slots: Array = backpack_ui.get("_panel_slots")
		_check(panel_slots.size() == 21 and (panel_slots[2] as Node).get_child_count() == 0, "an assigned piece leaves the backpack panel")
		_check((panel_slots[1] as Node).get_child_count() > 0, "an unassigned piece still shows in the panel")
		var click := InputEventMouseButton.new()
		click.pressed = true
		click.button_index = MOUSE_BUTTON_LEFT
		backpack_ui.call("_on_panel_slot_input", click, panel_slots[1])
		_check(str(backpack_ui.get("_pending_item")) == "wood_wall", "clicking a backpack piece picks it for the hotbar")
		var slot_btn := scene.find_child("HotbarSlot%d" % gate_slot, true, false) as Button
		_check(slot_btn != null, "the hotbar slot exists to tap while the box is open")
		if slot_btn != null:
			slot_btn.pressed.emit()
		await _step(8)
		_check(str(backpack_ui.call("hotbar_item", gate_slot)) == "wood_wall", "the picked piece swaps into the tapped slot")
		_check((panel_slots[2] as Node).get_child_count() > 0, "the swapped-out piece returns to the panel")
		_check(str(backpack_ui.get("_pending_item")) == "", "picking clears after the swap")
		if slot_btn != null:
			slot_btn.pressed.emit()
		await _step(8)
		_check(str(backpack_ui.call("hotbar_item", gate_slot)) == "", "tapping a filled slot with nothing picked sends it back")
		_check((panel_slots[1] as Node).get_child_count() > 0, "the sent-back piece shows in the panel again")
		backpack_ui.call("close_panel")
		await _step(8)
		backpack_ui.call("add_item", "stone_wall")
		var stone_slot: int = int(backpack_ui.call("assign_to_hotbar", "stone_wall"))
		while int(backpack_ui.call("item_count", "stone_wall")) > 0:
			backpack_ui.call("take_item", "stone_wall")
		_check(stone_slot >= 0 and str(backpack_ui.call("hotbar_item", stone_slot)) == "", "a used-up piece leaves the hotbar")
		var gate_slot2: int = int(backpack_ui.call("assign_to_hotbar", "gate"))
		var gate_btn := scene.find_child("HotbarSlot%d" % gate_slot2, true, false) as Button
		placement.call("begin", "gate")
		await _step(12)
		var chosen_bg := (gate_btn.get_theme_stylebox("normal") as StyleBoxFlat).bg_color if gate_btn != null else Color.WHITE
		_check(chosen_bg.r < 0.5, "the chosen hotbar slot wears a dark background")
		await _shot("44_hotbar_terpilih")
		placement.call("cancel")
		await _step(8)
		var calm_bg := (gate_btn.get_theme_stylebox("normal") as StyleBoxFlat).bg_color if gate_btn != null else Color.BLACK
		_check(calm_bg.r > 0.5, "the slot brightens again when placing ends")
	# Toko Lavender: the west shophouse, its keeper, and her counter.
	var shophouse: Node3D = _world.get("shop_house")
	_check(shophouse != null and is_instance_valid(shophouse), "the Lavender shophouse stands in the west meadow")
	var farm2 := scene.find_child("Farming", true, false)
	if shophouse != null:
		var center: Vector3 = shophouse.global_position
		_check(absf(center.x + 102.0) < 1.0 and absf(center.z - 16.0) < 1.0, "the shophouse sits at its west plot")
		_teleport(Vector2(-102.0, 27.5))
		await _step(45)
		await _shot("47_toko_lavender_luar")
		var lav_model := shophouse.get_node_or_null("Lavender/LavenderModel")
		_check(lav_model != null and (lav_model as Node3D).scale == Vector3.ONE, "Lavender keeps her own chibi size, unscaled")
		var lav_pos0: Vector3 = shophouse.call("lavender_global_position")
		await _step(240)
		var lav_pos1: Vector3 = shophouse.call("lavender_global_position")
		_check(lav_pos0.distance_to(lav_pos1) > 0.1 and bool(shophouse.call("lavender_is_walking")) or lav_pos0.distance_to(lav_pos1) > 0.4, "Lavender roams the shop on her own")
		# She walks every step of her round: the Walk clip while moving,
		# and no per-frame jump anywhere (she is never teleported).
		var lav_anim: AnimationPlayer = shophouse.get("_lav_anim")
		var max_lav_step := 0.0
		var saw_walk_clip := false
		var prev_lav: Vector3 = shophouse.call("lavender_global_position")
		for i in 600:
			await _step(1)
			var now_lav: Vector3 = shophouse.call("lavender_global_position")
			max_lav_step = maxf(max_lav_step, now_lav.distance_to(prev_lav))
			prev_lav = now_lav
			if bool(shophouse.call("lavender_is_walking")) and lav_anim != null and lav_anim.current_animation == "Walk":
				saw_walk_clip = true
		_check(saw_walk_clip, "Lavender plays Walk while she moves")
		_check(max_lav_step < 0.12, "Lavender never teleports (max step %.3f m)" % max_lav_step)
		# Catch her mid-stride from inside the room for the record.
		# The shophouse is rotated (door east), so stand spots are
		# LOCAL points converted with to_global. She stops to greet
		# Zhao inside 2.6 m, so keep the pinned player 2.85 m east
		# of her while she is on the open floor (local z > -2 and
		# west half), tracking her stride until the shot lands.
		# A trajectory line every 300 steps shows her round progress.
		_player.global_position = shophouse.to_global(Vector3(0.55, 0.05, 1.0))
		_player.velocity = Vector3.ZERO
		await _step(45)
		_player.set_physics_process(false)
		var lav_d := 99.0
		var lav_local := Vector3.ZERO
		for i in 3600:
			var lav_now: Vector3 = shophouse.call("lavender_global_position")
			lav_local = shophouse.to_local(lav_now)
			# Lavender stops to serve when Zhao is within 2.6 m, so keep
			# Zhao clear of her or she freezes mid-round and never walks.
			var lav_dist0 := lav_now.distance_to(_player.global_position)
			if lav_local.z > -2.0 and (lav_local.x < -0.5 or lav_dist0 < 2.9):
				_player.global_position = shophouse.to_global(Vector3(lav_local.x + 2.85, 0.05, lav_local.z))
			# Aim beside her, not at her, or Zhao's own model
			# covers her in the third-person frame.
			var to_lav := lav_now - _player.global_position
			to_lav.y = 0.0
			var aim := lav_now + Vector3(-to_lav.z, 0.0, to_lav.x).normalized() * 1.4
			_player._yaw = atan2(-(aim.x - _player.global_position.x), -(aim.z - _player.global_position.z))
			_player._pitch = -0.32
			_player._update_camera()
			lav_d = lav_now.distance_to(_player.global_position)
			if i % 300 == 0:
				print("LAVTRAJ ", i, " idx=", shophouse.get("_lav_i"), " local=", lav_local, " tgt=", shophouse.get("_lav_target"), " walk=", bool(shophouse.call("lavender_is_walking")))
			if bool(shophouse.call("lavender_is_walking")) and lav_d > 2.7 and lav_d < 3.2 and lav_local.z > -2.0:
				break
			await _step(1)
		print("LAVSHOT d=", snappedf(lav_d, 0.01), " local=", lav_local, " player_local=", shophouse.to_local(_player.global_position))
		_player.set_physics_process(true)
		await _step(1)
		_check(bool(shophouse.call("lavender_is_walking")), "Lavender caught mid-walk for the shot")
		await _shot("51_lavender_jalan")
		_player.velocity = Vector3.ZERO
		_player.global_position = Vector3(center.x, center.y + 0.6, center.z + 12.6)
		await _step(30)
		await _shot("48_teras")
		# The shop door swings open as she approaches the terrace doorway.
		var doorway: Vector3 = shophouse.call("doorway_global")
		var outward: Vector3 = shophouse.global_transform.basis * Vector3(0, 0, 1.6)
		_player.global_position = doorway + outward + Vector3(0, 0.3, 0)
		_player.velocity = Vector3.ZERO
		await _step(45)
		var shop_door_pivot: Node3D = shophouse.get("_door_pivot")
		_check(shop_door_pivot != null and shop_door_pivot.rotation.y > 1.2, "the shop door swings open as she approaches")
		_player.global_position = Vector3(center.x, center.y + 0.6, center.z + 4.4)
		await _step(45)
		await _shot("49_dalam_toko")
		var pitch0: float = _player._pitch
		_player.global_position = Vector3(center.x, center.y + 0.6, center.z)
		_player._yaw = -PI * 0.5
		_player.velocity = Vector3.ZERO
		_player._pitch = -0.55
		_player._update_camera()
		await _step(10)
		await _shot("49b_lantai_toko")
		_player._pitch = pitch0
		_player._update_camera()
		weather.call("force_shower", 1)
		await _step(20)
		_check(not rain_node.is_playing(), "rain stays out of the shop")
		weather.call("force_shower", -1)
		_player.health = 100.0
		var lav_now: Vector3 = shophouse.call("lavender_global_position")
		_player.global_position = Vector3(lav_now.x, lav_now.y + 0.4, lav_now.z + 1.2)
		_player.velocity = Vector3.ZERO
		await _step(25)
		var offers: Array = _player.world_offers()
		_check(not offers.is_empty(), "Lavender offers her counter up close")
		if farm2 != null:
			farm2.set("wood", 40)
			farm2.set("stone", 40)
		shophouse.call("open_shop")
		await _step(15)
		_check(_player.shop_open, "her panel opens and holds Zhao still")
		await _shot("50_menu_lavender")
		var buy_soup := scene.find_child("LavBuy9", true, false) as Button
		_check(buy_soup != null and not buy_soup.disabled, "the soup is for sale at her counter")
		var lav_icon := scene.find_child("LavIcon0", true, false)
		_check(lav_icon != null, "the menu carries a cute food icon per dish")
		var lav_tex := scene.find_child("LavIcon3", true, false) as TextureRect
		_check(lav_tex != null and lav_tex.texture != null, "the cafe pack icon rides the bread row")
		var chef_hat := scene.find_child("LavChefHat", true, false) as TextureRect
		_check(chef_hat != null and chef_hat.texture != null, "her chef hat decorates the panel title")
		_check(scene.find_child("LavenderScroll", true, false) != null, "the long menu scrolls inside the panel")
		for new_idx in [0, 2, 4, 7, 8]:
			var new_icon := scene.find_child("LavIcon%d" % new_idx, true, false) as TextureRect
			_check(new_icon != null and new_icon.texture != null, "the new cafe dish at row %d carries its pack icon" % new_idx)
		var voice: Node = shophouse.call("voice") as Node
		_check(voice != null and bool(voice.call("is_speaking")) and int(voice.call("current_line")) == 1, "Lavender greets aloud as her panel opens")
		var sub := voice.call("subtitle_label") as Label3D if voice != null else null
		_check(sub != null and sub.visible and sub.text.begins_with("Selamat datang"), "her Indonesian subtitle floats up")
		if buy_soup != null and not buy_soup.disabled:
			buy_soup.pressed.emit()
		await _step(10)
		_check(_player.health > 100.0, "the soup mends Zhao")
		_check(farm2 != null and int(farm2.get("wood")) == 28 and int(farm2.get("stone")) == 34, "the soup costs 12 wood and 6 stone")
		var buy_candy := scene.find_child("LavBuy0", true, false) as Button
		_check(buy_candy != null and not buy_candy.disabled, "the candy is for sale at her counter too")
		var hp_before_candy: float = float(_player.health)
		if buy_candy != null and not buy_candy.disabled:
			buy_candy.pressed.emit()
		await _step(6)
		_check(_player.health == hp_before_candy + 40.0, "the candy mends a little (40 HP)")
		_check(farm2 != null and int(farm2.get("wood")) == 26, "the candy costs 2 wood")
		var lav_scroll := scene.find_child("LavenderScroll", true, false) as ScrollContainer
		if lav_scroll != null:
			lav_scroll.scroll_vertical = 100000
		await _step(4)
		await _shot("50c_menu_bawah")
		if voice != null:
			_check(int(voice.call("current_line")) == 6, "she thanks Zhao for the buy")
		var lav_panel := shophouse.get_node_or_null("LavenderLayer/LavenderPanel")
		if lav_panel != null:
			lav_panel.call("close_panel")
		await _step(10)
		_check(not _player.shop_open, "her panel closes and lets Zhao move again")
		if voice != null:
			_check(int(voice.call("current_line")) == 7, "she calls goodbye at the close")
			_player._yaw = atan2(lav_now.x - _player.global_position.x, lav_now.z - _player.global_position.z)
			_player._update_camera()
			await _step(2)
			await _shot("50b_suara_lavender")
	# Orange evening, then night: the sun truly sets, the moon rises, and
	# the pet's candle light comes on beside Zhao as the dark gathers.
	weather.call("force_shower", 0)
	weather.call("set_hour", 17.95)
	await _step(45)
	_check(float(weather.get("dusk")) > 0.55, "dusk gathers before sunset")
	var sun_dir: Vector3 = weather.get("to_sun")
	_check(sun_dir.y < 0.18, "the sun sits at the horizon at 17:57")
	_teleport(Vector2(-102.0, 30.0))
	await _step(45)
	_player.velocity = Vector3.ZERO
	var dusk_cam := Camera3D.new()
	dusk_cam.fov = 55.0
	_world.add_child(dusk_cam)
	dusk_cam.current = true
	var spot_pos: Vector3 = _player.global_position
	var sun_h: Vector3 = Vector3(sun_dir.x, 0.0, sun_dir.z).normalized()
	dusk_cam.global_position = spot_pos - sun_h * 6.0 + Vector3(0.0, 1.6, 0.0)
	dusk_cam.look_at(spot_pos + sun_h * 20.0 + Vector3(0.0, 1.2, 0.0), Vector3.UP)
	await _step(3)
	await _shot("52_sore")
	weather.call("set_hour", 20.5)
	await _step(60)
	_check(float(weather.get("daylight")) < 0.05, "full night by 20:30")
	var moon_light := weather.get("_moon") as DirectionalLight3D
	_check(moon_light != null and moon_light.light_energy > 0.15, "the moon is up at night")
	shophouse.call("open_shop")
	await _step(8)
	var night_voice: Node = shophouse.call("voice") as Node
	_check(night_voice != null and int(night_voice.call("current_line")) == 8, "after dark she starts with the night line")
	var night_panel := shophouse.get_node_or_null("LavenderLayer/LavenderPanel")
	if night_panel != null:
		night_panel.call("close_panel")
	await _step(5)
	var pet_glow := _player.get_node_or_null("DragonPet/PetGlow") as OmniLight3D
	_check(pet_glow != null and pet_glow.light_energy > 0.8, "the pet's candle light is on at night")
	var moon_dir: Vector3 = weather.get("to_moon")
	var moon_h: Vector3 = Vector3(moon_dir.x, 0.0, moon_dir.z).normalized()
	dusk_cam.global_position = spot_pos - moon_h * 5.0 + Vector3(0.0, 2.0, 0.0)
	dusk_cam.look_at(spot_pos + moon_h * 12.0 + Vector3(0.0, 3.4, 0.0), Vector3.UP)
	await _step(3)
	await _shot("53_malam")
	dusk_cam.queue_free()
	weather.call("set_hour", 12.0)
	await _step(45)
	_check(pet_glow == null or pet_glow.light_energy < 0.25, "the pet light sleeps by day")
	weather.call("force_shower", -1)
	weather.call("set_hour", 9.0)
	await _step(10)
	# The flat field behind the shop, the pier and her ferry, and a
	# diagnostic sweep of the house and shop shells (the hole hunt).
	weather.call("force_shower", 0)
	weather.call("set_hour", 10.0)
	await _step(20)
	var field_lo := 999.0
	var field_hi := -999.0
	var fx := -119.0
	while fx <= -111.0:
		var fz := 9.0
		while fz <= 23.0:
			var fy: float = float(_world.call("bare_ground_at", Vector2(fx, fz)))
			field_lo = minf(field_lo, fy)
			field_hi = maxf(field_hi, fy)
			fz += 1.0
		fx += 1.0
	_check(field_hi - field_lo < 0.02, "the field behind the shop is dead flat (span %.3f)" % (field_hi - field_lo))
	var field_props := 0
	var nature := _world.get_node_or_null("Nature")
	if nature != null:
		for child in nature.get_children():
			if child is MeshInstance3D:
				var pp: Vector3 = (child as MeshInstance3D).global_position
				if pp.x > -133.0 and pp.x < -109.3 and pp.z > 7.0 and pp.z < 33.0:
					field_props += 1
			elif child is MultiMeshInstance3D:
				var mm := (child as MultiMeshInstance3D).multimesh
				if mm != null:
					for ti in mm.get_instance_count():
						var pp2: Vector3 = mm.get_instance_transform(ti).origin
						if pp2.x > -133.0 and pp2.x < -109.3 and pp2.z > 7.0 and pp2.z < 33.0:
							field_props += 1
	_check(field_props == 0, "no tree or stone roots in the field (saw %d)" % field_props)
	var ship: Node = _world.get("shop_ship") as Node
	_check(ship != null, "the ferry boat and pier stand by the shop beach")
	if ship != null:
		weather.call("set_hour", 8.0)
		await _step(4)
		ship.call("debug_docked")
		await _step(6)
		_check(String(ship.call("boat_state")) == "dwell", "the boat ties up at the pier")
		weather.call("set_hour", 12.0)
		await _step(30)
		_check(String(ship.call("boat_state")) == "sail_out", "past her window she leaves again")
		ship.call("debug_docked")
		await _step(4)
	var diag_voice: Node = shophouse.call("voice") as Node
	if diag_voice != null:
		diag_voice.call("stop_line")
	var diag_cam := Camera3D.new()
	diag_cam.fov = 55.0
	_world.add_child(diag_cam)
	diag_cam.current = true
	var house_at: Vector2 = _world.get("_house_pos")
	diag_cam.global_position = Vector3(house_at.x + 14.0, 3.2, house_at.y)
	diag_cam.look_at(Vector3(house_at.x, 1.6, house_at.y), Vector3.UP)
	await _step(6)
	await _shot("54_rumah_belakang")
	diag_cam.global_position = Vector3(house_at.x + 8.0, 10.0, house_at.y + 10.0)
	diag_cam.look_at(Vector3(house_at.x, 1.8, house_at.y), Vector3.UP)
	await _step(4)
	await _shot("55_rumah_atas")
	diag_cam.global_position = Vector3(-87.0, 4.0, 31.0)
	diag_cam.look_at(Vector3(-102.0, 1.6, 16.0), Vector3.UP)
	await _step(4)
	await _shot("56_toko_sisi")
	diag_cam.global_position = Vector3(-97.5, 2.1, 16.0)
	diag_cam.look_at(Vector3(-107.0, 3.4, 16.0), Vector3.UP)
	await _step(4)
	await _shot("57_toko_dalam_atas")
	diag_cam.global_position = Vector3(-99.0, 5.5, 16.0)
	diag_cam.look_at(Vector3(-118.0, 0.2, 16.0), Vector3.UP)
	await _step(4)
	await _shot("58_belakang_toko")
	diag_cam.global_position = Vector3(-104.0, 3.0, 44.0)
	diag_cam.look_at(Vector3(-119.0, 0.8, 35.0), Vector3.UP)
	await _step(4)
	await _shot("60_dermaga")
	diag_cam.global_position = Vector3(-128.0, 3.0, 55.0)
	diag_cam.look_at(Vector3(-114.5, 0.8, 45.0), Vector3.UP)
	await _step(4)
	await _shot("61_kapal")
	diag_cam.global_position = Vector3(house_at.x - 15.0, 3.0, house_at.y)
	diag_cam.look_at(Vector3(house_at.x - 3.0, 1.8, house_at.y), Vector3.UP)
	await _step(4)
	await _shot("62_rumah_depan")
	diag_cam.global_position = Vector3(-97.5, 1.7, 16.0)
	diag_cam.look_at(Vector3(-107.0, 4.6, 16.0), Vector3.UP)
	await _step(4)
	await _shot("63_toko_bawah_atap")
	diag_cam.global_position = Vector3(house_at.x + 2.2, 2.5, house_at.y + 2.2)
	diag_cam.look_at(Vector3(house_at.x - 1.0, 1.9, house_at.y - 1.0), Vector3.UP)
	await _step(4)
	await _shot("64_rumah_dalam_atap")
	diag_cam.global_position = Vector3(-102.0, 3.4, 26.0)
	diag_cam.look_at(Vector3(-118.0, 0.9, 35.0), Vector3.UP)
	await _step(4)
	await _shot("65_dermaga_dari_toko")
	diag_cam.global_position = Vector3(-118.0, 2.4, 50.5)
	diag_cam.look_at(Vector3(-118.0, 1.4, 36.0), Vector3.UP)
	await _step(4)
	await _shot("66_dermaga_ujung")
	# The harbour yard: she walks in through the gap between fish shop
	# and container, down the pier lane to the pier end, and through
	# the fish shop doorway - no invisible walls anywhere (the shore
	# clamp used to stop her short of the pier end).
	_teleport(Vector2(-118.7, 28.6))
	_player._yaw = PI
	_player.set_move_input(Vector2(0.0, -1.0))
	var pier_walk := 0
	while _player.global_position.z < 44.5 and pier_walk < 420:
		await _step(10)
		pier_walk += 10
	_player.set_move_input(Vector2.ZERO)
	_check(_player.global_position.z > 44.0 and _player.global_position.y > 0.25, "she walks the yard gap and the full pier lane to its end")
	_teleport(Vector2(-114.0, 36.2))
	_player._yaw = PI
	_player.set_move_input(Vector2(0.0, 1.0))
	var door_walk := 0
	while _player.global_position.z > 33.0 and door_walk < 240:
		await _step(10)
		door_walk += 10
	_player.set_move_input(Vector2.ZERO)
	_check(_player.global_position.z < 33.3 and _player.global_position.x > -115.5 and _player.global_position.x < -112.5, "she walks through the fish shop doorway into the shop")
	# The yard fence: the gate gap on the entrance corridor lets her
	# in from the field lane, while the north run stops her elsewhere.
	_teleport(Vector2(-118.7, 26.2))
	_player._yaw = PI
	_player.set_move_input(Vector2(0.0, -1.0))
	var gate_walk := 0
	while _player.global_position.z < 30.0 and gate_walk < 240:
		await _step(10)
		gate_walk += 10
	_player.set_move_input(Vector2.ZERO)
	_check(_player.global_position.z > 29.5, "she walks in through the yard fence gate gap")
	_teleport(Vector2(-122.0, 26.2))
	_player._yaw = PI
	_player.set_move_input(Vector2(0.0, -1.0))
	var fence_walk := 0
	while fence_walk < 200:
		await _step(10)
		fence_walk += 10
	_player.set_move_input(Vector2.ZERO)
	_check(_player.global_position.z < 28.4, "the yard fence stops her at the back rail")
	diag_cam.global_position = Vector3(-118.0, 2.1, 23.5)
	diag_cam.look_at(Vector3(-118.0, 0.7, 36.0), Vector3.UP)
	await _step(3)
	await _shot("72_dermaga_pagar")
	_teleport(Vector2(-118.7, 26.0))
	_player._yaw = PI
	_player._pitch = -0.3
	_player._update_camera()
	await _step(10)
	diag_cam.global_position = Vector3(-110.8, 1.9, 38.6)
	diag_cam.look_at(Vector3(-114.2, 1.2, 33.4), Vector3.UP)
	await _step(4)
	await _shot("67_pintu_dermaga")
	diag_cam.global_position = Vector3(-118.7, 2.0, 28.2)
	diag_cam.look_at(Vector3(-118.0, 0.8, 45.0), Vector3.UP)
	await _step(4)
	await _shot("68_jalur_pier")
	# Dust Bunny skin: ears in a front idle, mid-stride walk and a scythe
	# attack, with the skeleton, clips and sounds unchanged.
	_check(bool(_player._zhao.get("dust_bunny_applied")), "the Dust Bunny skin is applied to Zhao")
	var hair_node := _world.find_child("XiaoZhao_Body_2", true, false) as MeshInstance3D
	_check(hair_node != null and hair_node.get_aabb().position.z + hair_node.get_aabb().size.z > 1.24, "the bunny-ear hair mesh stands taller than the old hair")
	_teleport(Vector2(-115.0, 14.0))
	_player._yaw = PI
	_player._visual.rotation.y = PI
	_player._pitch = -0.12
	_player._update_camera()
	await _step(12)
	diag_cam.global_position = Vector3(-115.0, 1.35, 16.7)
	diag_cam.look_at(Vector3(-115.0, 1.05, 14.0), Vector3.UP)
	await _step(3)
	await _shot("69_zhao_bunny_idle")
	_teleport(Vector2(-117.5, 14.0))
	_player._yaw = -PI * 0.5
	_player.set_move_input(Vector2(0.0, -1.0))
	await _step(35)
	_player.set_move_input(Vector2.ZERO)
	diag_cam.global_position = _player.global_position + Vector3(0.4, 1.35, -2.7)
	diag_cam.look_at(_player.global_position + Vector3(0.0, 0.85, 0.0), Vector3.UP)
	await _step(3)
	await _shot("70_zhao_bunny_jalan")
	_teleport(Vector2(-115.0, 14.0))
	_player._yaw = PI
	_player._visual.rotation.y = PI
	await _step(8)
	_player.request_sword_attack()
	await _step(11)
	diag_cam.global_position = Vector3(-113.3, 1.35, 16.3)
	diag_cam.look_at(_player.global_position + Vector3(0.0, 0.9, 0.0), Vector3.UP)
	await _step(3)
	await _shot("71_zhao_bunny_serang")
	diag_cam.queue_free()
	await _step(4)
	if player_cam != null:
		player_cam.current = true
	# The island is widened to the west: no canal, no boat, no board.
	var plan_now: Dictionary = _world.get("_plan")
	_check(str(plan_now.get("world")) == "[259.2, 105.6]", "the island spans its widened width")
	_check(_world.get_node_or_null("Canal") == null, "no canal waterway stands anywhere")
	_check(float(_world.ground_at(Vector2(-60.0, 5.0))) > -0.6, "the west shore is whole land again")
	var canal_cam := Camera3D.new()
	canal_cam.fov = 55.0
	_world.add_child(canal_cam)
	canal_cam.current = true
	canal_cam.global_position = Vector3(40.0, 85.0, 125.0)
	canal_cam.look_at(Vector3(0.0, 0.0, 0.0), Vector3.UP)
	await _step(30)
	await _shot("45_peta_semula")
	canal_cam.global_position = Vector3(-132.0, 2.5, -4.0)
	canal_cam.look_at(Vector3(-58.0, 0.0, 14.0), Vector3.UP)
	await _step(20)
	await _shot("46_barat_utuh")
	canal_cam.queue_free()
	await _step(4)
	if player_cam != null:
		player_cam.current = true
	print("UI_REVIEW_FAILED HUD_REVIEW_FAILED" if _failed else "UI_REVIEW_OK HUD_REVIEW_OK")
	quit(1 if _failed else 0)
