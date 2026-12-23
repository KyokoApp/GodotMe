extends SceneTree
class Target extends StaticBody3D:
	var hits := 0
	func receive_fireball_hit(_damage: float, _source: Object, _point: Vector3, _direction: Vector3) -> void:
		hits += 1

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_fail("Missing package directory")
		return
	# Mount exactly what the manifest lists, in the order the launcher uses.
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(String(args[0]).get_base_dir().path_join("v100.json")))
	if typeof(manifest) != TYPE_DICTIONARY:
		_fail("Missing manifest next to the packages")
		return
	var packages: Array = manifest["packages"]
	packages.sort_custom(func(a, b): return int(a["load_order"]) < int(b["load_order"]))
	for pkg in packages:
		if not ProjectSettings.load_resource_pack(String(args[0]).path_join(String(pkg["url"]).get_file()), true):
			_fail("Cannot mount " + String(pkg["name"]))
			return
	var scene := load("res://game/Main.tscn") as PackedScene
	if scene == null:
		_fail("Missing main scene")
		return
	# Reproduce an existing device that had selected an outfit before this update.
	var appearance_path := "user://retraveller/appearance.cfg"
	var previous_appearance := FileAccess.get_file_as_string(appearance_path) if FileAccess.file_exists(appearance_path) else ""
	var had_appearance := FileAccess.file_exists(appearance_path)
	DirAccess.make_dir_recursive_absolute("user://retraveller")
	var old_config := ConfigFile.new()
	old_config.set_value("appearance", "skin", "female")
	old_config.set_value("appearance", "outfit", {"body": "ranger"})
	old_config.save(appearance_path)
	var game := scene.instantiate()
	root.add_child(game)
	if had_appearance:
		var previous_file := FileAccess.open(appearance_path, FileAccess.WRITE)
		previous_file.store_string(previous_appearance)
		previous_file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(appearance_path))
	for i in range(90):
		await physics_frame
	var player = root.find_child("Player", true, false)
	if player == null or player.find_child("TravellerModel", true, false) == null or player.get_node_or_null("CubePet") != null:
		_fail("3D character missing or cube remains")
		return
	# The resident enemy comes out of the packages with its model and clips.
	var guard = player.get_parent().get_node_or_null("ComplexCorrupted")
	if guard == null or guard.animator == null or not guard.is_in_group("targetable_enemies"):
		_fail("Complex Corrupted is missing from the arena")
		return
	for clip_name in ["Idle", "Walk", "Attack_L", "Attack_R", "Range_Attack", "Hit", "Death", "Born"]:
		if not guard.animator.has_animation(clip_name):
			_fail("Complex Corrupted clip missing: " + clip_name)
			return
	guard.receive_fireball_hit(10.0, player, guard.global_position, Vector3.FORWARD)
	if guard.hp != guard.max_hp - 10.0 or guard.clip != "Hit":
		_fail("Complex Corrupted did not react to a hit")
		return
	# So does the arena's guard, and both with their sounds.
	var knight = player.get_parent().get_node_or_null("Dullahan")
	if knight == null or knight.animator == null or not knight.is_in_group("targetable_enemies"):
		_fail("Dullahan is missing from the arena")
		return
	for clip_name in knight.MOTION.keys() + ["Idle", "Walk", "Run", "Hit_Front", "Hit_Back", "Death_Front", "Death_Back", "Born"]:
		if not knight.animator.has_animation(clip_name):
			_fail("Dullahan clip missing: " + clip_name)
			return
	knight.receive_fireball_hit(10.0, player, knight.global_position, Vector3.FORWARD)
	if knight.hp != knight.max_hp - 10.0 or not knight.clip.begins_with("Hit"):
		_fail("Dullahan did not react to a hit")
		return
	for monster in [guard, knight]:
		for sound: String in monster.sounds.PEAKS:
			if sound.begins_with(monster.sounds._folder) and monster.sounds._stream(sound.get_file()) == null:
				_fail("Monster sound missing: " + sound)
				return
	# Everything below counts and times the skeletons only.
	guard.free()
	knight.free()
	var world = player.get_parent()
	var residents: Array = world.get_children().filter(func(child): return child.name.begins_with("AreaSkeleton"))
	if residents.size() != 2 or world.enemy_points().size() != 3:
		_fail("The enemy area does not hold its three residents")
		return
	for resident in residents:
		resident.free()
	for zone in ["House", "HomePoint", "Nature", "Solids", "HologramArtifact"]:
		if world.get_node_or_null(zone) == null:
			_fail("Missing from the island: " + zone)
			return
	if world.get_node("Nature").get_child_count() < 40:
		_fail("The plants did not load")
		return
	# Real collision follows the visible shore and the lake.
	if world.get_node_or_null("IslandGround") == null or world.get_node_or_null("Ocean") == null:
		_fail("Island or open sea is missing")
		return
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for spot in [[Vector2(-30, 22), true], [Vector2(20, -2), true], [Vector2(0, 38), false], [Vector2(3.4, -21.6), false]]:
		var p: Vector2 = spot[0]
		var query := PhysicsRayQueryParameters3D.create(Vector3(p.x, 8, p.y), Vector3(p.x, -4, p.y), 1)
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty() or absf(hit.position.y - world.ground_at(p)) > 0.08 or (absf(hit.position.y) < 0.01) != spot[1]:
			_fail("Ground is wrong at %s" % p)
			return
	var original_position: Vector3 = player.global_position
	for out in [Vector2(95, 10), Vector2(-90, -50), Vector2(10, 60), Vector2(4, -21)]:
		player.global_position = Vector3(out.x, 1.0, out.y)
		await physics_frame
		await physics_frame
		var now := Vector2(player.position.x, player.position.z)
		if now.distance_to(world.keep_inside(now)) > 0.1 or world.shore_distance(now) > 0.8 or world.lake_distance(now) < -0.8:
			_fail("Player escaped the shoreline at %s" % now)
			return
	player.global_position = original_position
	player.velocity = Vector3.ZERO
	for i in range(12):
		await physics_frame
	if player._held_spear.find_child("TealJewel", true, false) != null or player._held_spear.find_child("CrimsonRibbon", true, false) != null or player._held_spear.find_child("QuaterniusSpear", true, false) == null:
		_fail("Unwanted colored box decorations remain on held spear")
		return
	if player._animation == null or not player._animation.has_animation("OverhandThrow") or player._source_skeleton.find_bone("hand_r") < 0:
		_fail("Throw clip or right hand rig missing")
		return
	if root.find_child("Wardrobe", true, false) == null or root.find_child("TouchOverlay", true, false) == null or root.find_child("MiniMap", true, false) == null:
		_fail("Original HUD, character screen or minimap missing")
		return
	# A legacy appearance save must not restore the removed bases or outfits.
	if player._source_model.visible or not is_instance_valid(player._zhao) or player._zhao.skeleton == null or player.find_child("ZhaoModel", true, false) == null:
		_fail("Zhao missing, or mannequin remains visible")
		return
	if player.find_child("SelectedSkin", true, false) != null or not player.find_children("Outfit_*", "Node3D", true, false).is_empty():
		_fail("Removed appearance unexpectedly loaded")
		return
	var sword_mesh := player._zhao.weapon as MeshInstance3D
	var sword_material := sword_mesh.get_surface_override_material(0) as ShaderMaterial
	if sword_material == null or sword_material.shader != player._zhao.TOON or sword_material.get_shader_parameter("albedo_tex") == null or sword_material.next_pass == null:
		_fail("Zhao sword is missing its texture, toon shading or outline")
		return
	for part in player._zhao.find_children("*", "MeshInstance3D", true, false):
		if part.name == "XiaoZhao_HairShadow":
			continue
		for surface in part.mesh.get_surface_count():
			var visual_material := part.get_surface_override_material(surface) as ShaderMaterial
			if visual_material == null or visual_material.shader != player._zhao.TOON or visual_material.get_shader_parameter("albedo_tex") == null:
				_fail("Zhao surface is missing its texture or toon shading: " + part.name)
				return
	var zrig: Skeleton3D = player._zhao.skeleton
	var right_hand := zrig.find_bone("Bip001 R Hand")
	var prop := zrig.find_bone("Bip001 Prop1")
	if right_hand < 0 or prop < 0 or zrig.get_bone_global_pose(right_hand).origin.x >= -0.05:
		_fail("Zhao idle right hand is missing or crosses the torso")
		return
	for clip in ["Idle_Loop", "Walk_Loop", "Jog_Fwd_Loop", "Sword_Heavy_Combo", "Sword_Regular_A", "Sword_Regular_B", "Sword_Regular_C", "Sword_Block", "Sword_Dash"]:
		if not player._animation.has_animation(clip):
			_fail("Missing requested UAL clip " + clip)
			return
	var wardrobe := root.find_child("Wardrobe", true, false)
	if wardrobe.find_child("MannequinOnly", true, false) == null or wardrobe.find_child("Skin_male", true, false) != null or wardrobe.find_child("Skin_female", true, false) != null or wardrobe.find_child("Outfit_body", true, false) != null:
		_fail("Removed character or outfit controls are still present")
		return
	if player.skill_count() != 2 or player.skill_name(0) != "Api Klasik" or player.skill_name(1) != "MagicThunder":
		_fail("Unexpected skill list")
		return
	# Check that the hidden animation driver actually moves Zhao while walking
	# and running, rather than merely reporting the requested clip names.
	var idle_wrist := zrig.get_bone_global_pose(right_hand).origin
	player.set_move_input(Vector2(0, -0.4))
	for i in range(25):
		await physics_frame
	await process_frame
	if player._active_animation != "Walk_Loop" or zrig.get_bone_global_pose(right_hand).origin.distance_to(idle_wrist) < 0.005:
		_fail("Walk did not animate Zhao")
		return
	player.set_move_input(Vector2(0, -1.0))
	for i in range(25):
		await physics_frame
	await process_frame
	if player._active_animation != "Jog_Fwd_Loop":
		_fail("Run did not animate Zhao")
		return
	# Armed near enemies, empty hands on a walk: the clips differ, and so does the sword.
	if player._zhao.weapon.visible == player._zhao.exploring:
		_fail("Sword does not fit the way she runs")
		return
	player.set_move_input(Vector2.ZERO)
	for i in range(40):
		await physics_frame

	# Heavy melee is a separate action; its skinned Prop1 follows the wrist.
	var sword_target := Target.new()
	world.add_child(sword_target)
	sword_target.global_position = player.global_position + player._visual.global_basis.z * 1.1
	sword_target.add_to_group("targetable_enemies")
	if not player.request_sword_attack():
		_fail("Heavy sword combo could not start")
		return
	var root_track: Dictionary = player._zhao._original_root_tracks["Attack_Normal_01"]
	var authored: Animation = root_track.animation
	var track_id: int = root_track.track
	var a: Vector3 = authored.position_track_interpolate(track_id, 0.0)
	var b: Vector3 = authored.position_track_interpolate(track_id, authored.length * 0.45)
	var displacement: Vector3 = b - a
	displacement.y = 0.0
	displacement = zrig.global_basis * displacement
	displacement.y = 0.0
	sword_target.global_position = player.global_position + displacement + player._visual.global_basis.z * 0.5
	var first_sword_wrist := Vector3.ZERO
	for frame in range(100):
		await physics_frame
		if frame == 7 or frame == 18 or frame == 29:
			await process_frame
			if not player._zhao.weapon.visible or player._zhao.native_animator.current_animation != "Attack_Normal_01":
				_fail("Sword or heavy combo is not visible")
				return
			var wrist := zrig.get_bone_global_pose(right_hand).origin
			if frame == 7:
				first_sword_wrist = wrist
			elif frame == 18 and wrist.distance_to(first_sword_wrist) < 0.03:
				_fail("Heavy combo did not move Zhao's sword hand")
				return
	if sword_target.hits < 1:
		_fail("Sword combo did not damage a nearby enemy")
		return
	sword_target.queue_free()
	for i in range(10):
		await physics_frame
	if not player._zhao.weapon.visible:
		_fail("Sword must remain visible after the combo")
		return

	# Each subsequent press must play the next original combo clip.
	for combo in range(2, 6):
		var previous_wait := 0
		while (player._zhao._native_action or player._sword_time > 0.0) and previous_wait < 900:
			await physics_frame
			previous_wait += 1
		if player._zhao._native_action or player._sword_time > 0.0:
			_fail("Combo clip did not complete before next attack")
			return
		if not player.request_sword_attack():
			_fail("Original combo %d could not start" % combo)
			return
		var expected_combo := "Attack_Normal_%02d" % combo
		var start_wait := 0
		while player._zhao.native_animator.current_animation != expected_combo and start_wait < 30:
			await physics_frame
			start_wait += 1
		if player._zhao.native_animator.current_animation != expected_combo:
			_fail("Wrong original combo clip %d (got %s; index=%d; expiry=%.2f; queued=%d)" % [combo, str(player._zhao.native_animator.current_animation), player._combo_index, player._combo_expiry, player._combo_queue.size()])
			return
		var frames := int(ceil((player._sword_duration + 0.13) * 60.0))
		for i in range(frames):
			await physics_frame
	# Evasion is a separate action with a brief movement and damage guard.
	var evade_start: Vector3 = player.global_position
	player.request_evade()
	if player._zhao.native_animator.current_animation != "Evade_Back":
		_fail("Evade clip did not start")
		return
	for i in range(20):
		await physics_frame
	if player.global_position.distance_to(evade_start) < 0.1:
		_fail("Evade did not move the player")
		return
	for i in range(25):
		await physics_frame
	var combat_error: String = await _combat_checks(player)
	if not combat_error.is_empty():
		_fail(combat_error)
		return
	# Both remaining skills launch once, using the real hand and throw animation.
	for skill in range(player.skill_count()):
		var previous_wait := 0
		while (player._zhao._native_action or player._sword_time > 0.0) and previous_wait < 900:
			await physics_frame
			previous_wait += 1
		if player._zhao._native_action or player._sword_time > 0.0:
			_fail("Previous action did not complete before skill cast")
			return
		player.select_skill(skill)
		player.request_shot()
		var expected_clip := "Attack_Special_01" if skill == 0 else "Attack_ExSpecial_01"
		if player._zhao.native_animator.current_animation != expected_clip:
			_fail("Wrong original skill animation: " + expected_clip)
			return
		for frame in range(3):
			await physics_frame
		if player._shot_timer <= 0.0 or player._active_animation != "OverhandThrow":
			_fail("Overhand throw did not start for skill %d (timer=%s anim=%s ground=%s moving=%s)" % [skill, player._shot_timer, player._active_animation, player.is_on_floor(), player._moving_throw])
			return
		await process_frame
		var spear_hand_error: float = player._held_spear.global_position.distance_to(player._fireball_hand_position())
		if not player._held_spear.visible or spear_hand_error > 0.15:
			_fail("Spear is not held at the animated hand (error=%.3f, visible=%s)" % [spear_hand_error, str(player._held_spear.visible)])
			return
		for i in range(26):
			await physics_frame
		var shots := root.find_children("MagicProjectile", "Node3D", true, false)
		if shots.size() != 1 or not player._spell_fired:
			_fail("Skill %d did not launch exactly one projectile" % skill)
			return
		if player._held_spear.visible or not shots[0].get("spear_mode") or shots[0].find_child("FlightSpear", true, false) == null:
			_fail("Spear did not transfer from hand to projectile")
			return
		var flying_spear := shots[0].find_child("FlightSpear", true, false)
		if flying_spear.find_child("TealJewel", true, false) != null or flying_spear.find_child("CrimsonRibbon", true, false) != null:
			_fail("Unwanted colored boxes remain on flying spear")
			return
		if shots[0].get_node_or_null("FirePlume") == null or not shots[0].fire_impact:
			_fail("Flight plume or frost burst missing for skill %d" % skill)
			return
		var unheard := 0
		for sound in player._sounds.TRIM:
			unheard += 1 if player._sounds._stream(sound) == null else 0
		if unheard > 0:
			_fail("%d Zhao sounds are missing from the packs" % unheard)
			return
		for shot in shots:
			shot.queue_free()
		for i in range(900):
			if not player._zhao._native_action and player._shot_timer <= 0.0:
				break
			await physics_frame
		if player._zhao._native_action:
			_fail("Skill animation did not finish")
			return
	player.select_skill(0)
	# Moving throw retains locomotion and activates the upper-body overlay.
	player.set_move_input(Vector2(0, -1))
	for i in range(15):
		await physics_frame
	var before: Vector3 = player.global_position
	player.request_shot()
	for i in range(25):
		await physics_frame
	if not player._moving_throw or player._zhao.native_animator.current_animation != "Attack_Special_01":
		_fail("Moving input interrupted the authored skill animation")
		return
	player.set_move_input(Vector2.ZERO)
	for shot in root.find_children("MagicProjectile", "Node3D", true, false):
		shot.queue_free()
	for i in range(900):
		if not player._zhao._native_action and player._shot_timer <= 0.0:
			break
		await physics_frame
	player.select_skill(0)
	# A normal touch starts charge but does not launch until that finger releases,
	# including release away from the button. Emulated mouse must not double-fire.
	player._visual.rotation.y = PI
	player._yaw = 0.0
	var viewport_size := root.get_visible_rect().size
	var touch := InputEventScreenTouch.new()
	touch.index = 31
	touch.position = player.skill_button_center(viewport_size)
	touch.pressed = true
	root.push_input(touch, true)
	for i in range(6):
		await physics_frame
	if not player._charging or player._attack_touch != 31 or not root.find_children("MagicProjectile", "Node3D", true, false).is_empty():
		_fail("Touch press did not hold the spear without firing")
		return
	var short_start: Vector3 = player._fireball_hand_position()
	touch.pressed = false
	touch.position = Vector2(5, 5)
	root.push_input(touch, true)
	if player._charging or player._throw_power > 0.15:
		_fail("Short touch did not release a short throw")
		return
	var short_wait := 0
	while root.find_child("MagicProjectile", true, false) == null and short_wait < 60:
		await physics_frame
		short_wait += 1
	var short_projectile = root.find_child("MagicProjectile", true, false)
	var short_wind = short_projectile.get_node_or_null("SpearWind") if short_projectile != null else null
	if short_wind == null or short_wind.power > 0.15 or short_wind.streaks.size() != 3 or player._whoosh_audio.stream == null or player._whoosh_audio.volume_db > -16.0:
		_fail("Short throw missing soft wind and whoosh")
		return
	var short_lifetime: float = short_wind.lifetime
	var short_volume: float = player._whoosh_audio.volume_db
	for i in range(95 - short_wait):
		await physics_frame
	if is_instance_valid(short_wind):
		_fail("Short throw wind did not fade and clean up")
		return
	var short_shots := root.find_children("MagicProjectile", "Node3D", true, false)
	if short_shots.size() != 1:
		_fail("Short tap did not produce exactly one spear")
		return
	var short_distance: float = Vector2(short_shots[0].global_position.x - short_start.x, short_shots[0].global_position.z - short_start.z).length()
	if short_distance > 20.0 or short_distance < 3.0:
		_fail("Short tap range is not short: %s" % short_distance)
		return
	for shot in short_shots:
		shot.queue_free()
	for i in range(900):
		if not player._zhao._native_action and player._shot_timer <= 0.0:
			break
		await physics_frame
	# Long charge freezes in the wind-up, then travels substantially farther.
	player._visual.rotation.y = PI
	touch.pressed = true
	touch.position = player.skill_button_center(viewport_size)
	root.push_input(touch, true)
	for i in range(110):
		await physics_frame
	if not player._charging or player._charge_time < player.CHARGE_MAX_TIME - 0.1 or not player._held_spear.visible or not root.find_children("MagicProjectile", "Node3D", true, false).is_empty():
		_fail("Long touch did not remain held at maximum charge")
		return
	if absf(player._animation.speed_scale) > 0.01:
		_fail("Stationary wind-up pose did not pause during hold")
		return
	var long_start: Vector3 = player._fireball_hand_position()
	touch.pressed = false
	root.push_input(touch, true)
	var long_wait := 0
	while root.find_child("MagicProjectile", true, false) == null and long_wait < 60:
		await physics_frame
		long_wait += 1
	var long_projectile = root.find_child("MagicProjectile", true, false)
	var long_wind = long_projectile.get_node_or_null("SpearWind") if long_projectile != null else null
	if long_wind == null or long_wind.power < 0.99 or long_wind.streaks.size() != 7 or long_wind.lifetime <= short_lifetime or player._whoosh_audio.volume_db <= short_volume:
		_fail("Full charge did not create stronger wind and whoosh")
		return
	if (-long_wind.global_basis.z).dot(long_projectile.velocity.normalized()) < 0.99:
		_fail("Wind does not point along spear flight")
		return
	for i in range(95 - long_wait):
		await physics_frame
	if is_instance_valid(long_wind):
		_fail("Charged wind did not fade and clean up")
		return
	var long_shots := root.find_children("MagicProjectile", "Node3D", true, false)
	if long_shots.size() != 1:
		_fail("Charged release did not produce exactly one spear")
		return
	var long_distance: float = Vector2(long_shots[0].global_position.x - long_start.x, long_shots[0].global_position.z - long_start.z).length()
	if long_distance < 30.0 or long_distance < short_distance * 2.0:
		_fail("Charged spear was not substantially farther: %s vs %s" % [long_distance, short_distance])
		return
	for shot in long_shots:
		shot.queue_free()
	for i in range(30):
		await physics_frame
	# Camera stays fixed while the avatar faces each direction; throw follows body.
	for yaw in [0.0, PI * 0.5, PI, -PI * 0.5]:
		player._visual.rotation.y = yaw
		var expected := Vector3(sin(yaw), 0.0, cos(yaw))
		var action_wait := 0
		while player._zhao._native_action and action_wait < 900:
			await physics_frame
			action_wait += 1
		if player._zhao._native_action:
			_fail("Previous skill animation did not complete before the next cast")
			return
		player.request_shot()
		for i in range(27):
			await physics_frame
		var shots := root.find_children("MagicProjectile", "Node3D", true, false)
		if shots.size() != 1:
			_fail("Facing test did not spawn projectile")
			return
		var actual: Vector3 = shots[0].velocity
		actual.y = 0.0
		if actual.normalized().dot(expected) < 0.99 or Vector3(player._visual.global_basis.z.x, 0, player._visual.global_basis.z.z).normalized().dot(expected) < 0.98:
			_fail("Projectile direction did not match character facing at yaw %s" % yaw)
			return
		shots[0].queue_free()
		for i in range(65):
			await physics_frame
	# Fully charged shot is still swept against a real distant collider.
	var prior_cast_wait := 0
	while (player._zhao._native_action or player._shot_timer > 0.0) and prior_cast_wait < 1200:
		await physics_frame
		prior_cast_wait += 1
	if player._zhao._native_action or player._shot_timer > 0.0:
		_fail("Facing casts did not finish before charged collision test")
		return
	player._visual.rotation.y = PI
	var target := Target.new()
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3, 4, 0.2)
	shape_node.shape = shape
	target.add_child(shape_node)
	player.get_parent().add_child(target)
	target.global_position = player.global_position + Vector3(0, 1.3, -30)
	if not player.begin_spear_charge():
		_fail("Charged shot did not start after the previous authored cast")
		return
	for i in range(100):
		await physics_frame
	player.release_spear_charge()
	for i in range(110):
		await physics_frame
	if target.hits != 1:
		_fail("Spear sweep did not hit distant target exactly once")
		return
	target.queue_free()
	for shot in root.find_children("MagicProjectile", "Node3D", true, false):
		shot.queue_free()
	for i in range(60):
		await physics_frame
	var focus_test_wait := 0
	while player._zhao._native_action and focus_test_wait < 900:
		await physics_frame
		focus_test_wait += 1
	if player._zhao._native_action:
		_fail("Charged skill animation did not complete before input tests")
		return
	# F key and mouse both use press/hold/release, including mouse-up outside.
	var key := InputEventKey.new()
	key.keycode = KEY_F
	key.pressed = true
	root.push_input(key, true)
	for i in range(15):
		await physics_frame
	if not player._charging:
		_fail("F key did not begin charge")
		return
	key.pressed = false
	root.push_input(key, true)
	if player._charging or player._throw_power <= 0.0:
		_fail("F key release did not launch")
		return
	for i in range(95):
		await physics_frame
	for shot in root.find_children("MagicProjectile", "Node3D", true, false):
		shot.queue_free()
	var key_action_wait := 0
	while player._zhao._native_action and key_action_wait < 900:
		await physics_frame
		key_action_wait += 1
	if player._zhao._native_action:
		_fail("F-key skill did not finish before mouse regression")
		return
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = player.skill_button_center(viewport_size)
	click.pressed = true
	root.push_input(click, true)
	for i in range(8):
		await physics_frame
	if not player._mouse_charging or not player._charging:
		_fail("Mouse press did not begin charge")
		return
	click.position = Vector2(5, 5)
	click.pressed = false
	root.push_input(click, true)
	if player._mouse_charging or player._charging:
		_fail("Mouse release outside left charge stuck")
		return
	for i in range(95):
		await physics_frame
	for shot in root.find_children("MagicProjectile", "Node3D", true, false):
		shot.queue_free()
	player.begin_spear_charge()
	player.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	if player._charging or player._shot_timer != 0.0:
		_fail("Focus loss did not cancel the held throw")
		return
	# Artifact is centered, prompt gated by distance, actual button starts the
	# animated scan; two UAL-zombie skeletons appear and can be targeted/hit.
	var artifact = player.get_parent().get_node_or_null("HologramArtifact")
	var overlay = root.find_child("TouchOverlay", true, false)
	var fight := overlay.get_node_or_null("FightButton") as Button
	var auto := overlay.get_node_or_null("AutoAimButton") as Button
	if artifact == null or artifact.global_position.distance_to(world.place("arena")) > 0.01 or fight == null or auto == null:
		_fail("Artifact or encounter controls missing")
		return
	player.global_position = artifact.global_position + Vector3(0, 0.05, 10)
	await process_frame
	await process_frame
	if fight.visible or artifact.call("start_fight"):
		_fail("Artifact fight can start from too far away")
		return
	player.global_position = artifact.global_position + Vector3(0, 0.05, 3)
	await process_frame
	await process_frame
	if not fight.visible:
		_fail("Fight prompt not shown near artifact")
		return
	click.position = fight.global_position + fight.size * 0.5
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)
	await process_frame
	if artifact.state != "descending" or artifact.call("start_fight"):
		_fail("Fight button did not start exactly one descent")
		return
	for i in range(95):
		await physics_frame
	if artifact.state != "scanning" or not artifact.scanner.visible:
		_fail("Smooth ground scanner did not appear")
		return
	for i in range(110):
		await physics_frame
	var skeletons := get_nodes_in_group("targetable_enemies")
	if skeletons.size() != 2:
		_fail("Scanner did not spawn exactly two skeletons")
		return
	for enemy in skeletons:
		if enemy.animator == null or not enemy.animator.has_animation("Zombie_Walk_Loop") or not enemy.animator.is_playing():
			_fail("UAL zombie walking animation missing on skeleton")
			return
	click.position = auto.global_position + auto.size * 0.5
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)
	await process_frame
	if not player.auto_aim_enabled:
		_fail("Auto aim button did not turn on")
		return
	var nearest: Node3D
	var distance := INF
	for enemy in skeletons:
		var d: float = player.global_position.distance_to(enemy.global_position)
		if d < distance:
			distance = d
			nearest = enemy
	var aim: Vector3 = nearest.global_position - player.global_position
	aim.y = 0.0
	var aim_action_wait := 0
	while (player._zhao._native_action or player._shot_timer > 0.0) and aim_action_wait < 1200:
		await physics_frame
		aim_action_wait += 1
	player.request_shot()
	if player._shot_direction.dot(aim.normalized()) < 0.99 or player._visual.global_basis.z.normalized().dot(aim.normalized()) < 0.98:
		_fail("Auto aim did not turn character toward nearest skeleton")
		return
	for i in range(28):
		await physics_frame
	var actual_projectile := root.find_child("MagicProjectile", true, false)
	if actual_projectile == null:
		_fail("Auto-aim shot did not launch")
		return
	for i in range(60):
		await physics_frame
	if not is_instance_valid(nearest) or nearest.hp >= 20.0:
		_fail("Auto-aim projectile did not hit the skeleton")
		return
	# Verify damage/defeat and encounter resets without unbounded spawns.
	for enemy in skeletons:
		if is_instance_valid(enemy):
			enemy.receive_fireball_hit(1000.0, player, enemy.global_position, Vector3.FORWARD)
	for i in range(100):
		await physics_frame
	if artifact.state != "idle" or get_nodes_in_group("targetable_enemies").size() != 0:
		_fail("Encounter did not cleanly reset")
		return
	click.position = auto.global_position + auto.size * 0.5
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)
	if player.auto_aim_enabled:
		_fail("Auto aim button did not turn off")
		return
	player._damage_invulnerability = 0.0
	player.receive_enemy_damage(1.0)
	if player._zhao.native_animator.current_animation != "Hit_Shake":
		_fail("Hit animation did not start")
		return
	player._damage_invulnerability = 0.0
	player.receive_enemy_damage(player.max_health * 2.0)
	if player._zhao.native_animator.current_animation != "Death" or player.health > 0.0:
		_fail("Death animation did not start")
		return
	for i in range(220):
		await physics_frame
	if player.health != player.max_health:
		_fail("Player did not respawn after death animation")
		return
	print("CONTENT_SMOKE_OK character=true spear=true skills=true charge=true artifact=true skeletons=true autoaim=true")
	game.queue_free()
	await process_frame
	quit(0)

# Playtest regressions: buffered combo, per-press steering, instant recovery,
# and no frozen pose while the body moves after a dash.
func _combat_checks(player) -> String:
	var animator: AnimationPlayer = player._zhao.native_animator
	await _settle(player)
	# Five fast presses are five steps, in order.
	for i in 5:
		if not player.request_sword_attack():
			return "Press %d of a fast combo was dropped" % (i + 1)
		await physics_frame
		await physics_frame
	var seen: Array[String] = []
	for i in 420:
		var clip: String = player._zhao.action_clip()
		if not clip.is_empty() and (seen.is_empty() or seen[-1] != clip):
			seen.append(clip)
		await physics_frame
	if seen != (["Attack_Normal_01", "Attack_Normal_02", "Attack_Normal_03", "Attack_Normal_04", "Attack_Normal_05"] as Array[String]):
		return "Fast combo played the wrong clips: " + str(seen)
	if player._sword_trail == null or not player._sword_trail.mesh is ImmediateMesh or player._sword_trail.is_drawing():
		return "Ice trail is missing or did not fade after the combo"
	# The stick at the moment of the press steers that step, even when buffered.
	await _settle(player)
	player._yaw = 0.0
	player.set_move_input(Vector2.RIGHT)
	player.request_sword_attack()
	player.set_move_input(Vector2.LEFT)
	player.request_sword_attack()
	player.set_move_input(Vector2.ZERO)
	var start: Vector3 = player.global_position
	while player._combo_index == 1:
		await physics_frame
	if player.global_position.x - start.x < 0.4:
		return "First step ignored the stick direction"
	start = player.global_position
	for i in 30:
		await physics_frame
	if player._combo_index != 2 or player.global_position.x - start.x > -0.4:
		return "Buffered step ignored the stick direction of its own press"
	# The stick works on the first ticks after a strike clip ends.
	await _settle(player)
	player.request_sword_attack()
	while player._zhao._native_action:
		await physics_frame
	player.set_move_input(Vector2.UP)
	await physics_frame
	await physics_frame
	await physics_frame
	if animator.current_animation != "Run_Loop" or Vector2(player.velocity.x, player.velocity.z).length() < 0.5:
		return "Movement was delayed after the attack clip (%s)" % animator.current_animation
	# Dash out of a run, with the stick held and then with it released.
	for hold in [true, false]:
		player.set_move_input(Vector2.UP)
		for i in 60:
			await physics_frame
		player.request_evade()
		if animator.current_animation != "Evade_Front":
			return "Dash did not start from a run"
		if not hold:
			player.set_move_input(Vector2.ZERO)
		while player._evade_timer > 0.0:
			await physics_frame
		for i in 45:
			var speed := Vector2(player.velocity.x, player.velocity.z).length()
			if hold and animator.current_animation != "Run_Loop":
				return "Dash into run left %s at speed %.2f" % [animator.current_animation, speed]
			if not hold and (animator.current_animation != "Idle_Loop" or speed > 0.6):
				return "Released dash slid at speed %.2f in %s" % [speed, animator.current_animation]
			await physics_frame
	return ""

func _settle(player) -> void:
	player.set_move_input(Vector2.ZERO)
	while player._zhao._native_action or player._sword_time > 0.0 or player._evade_cooldown > 0.0:
		await physics_frame
	player._combo_expiry = 0.0
	for i in 20:
		await physics_frame

func _fail(message: String) -> void:
	printerr("CONTENT_SMOKE_FAILED: " + message)
	quit(1)
