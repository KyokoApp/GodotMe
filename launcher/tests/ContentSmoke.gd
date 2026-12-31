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
	# Everything below counts and times the arena's enemies only.
	guard.free()
	knight.free()
	var world = player.get_parent()
	var residents: Array = world.get_children().filter(func(child): return child.name.begins_with("WaterMonster"))
	if residents.size() != 2 or world.enemy_points().size() != 3:
		_fail("The enemy area does not hold its three residents")
		return
	for resident in residents:
		if resident.skeleton == null or resident._material.get_shader_parameter("albedo_tex") == null or resident._material.get_shader_parameter("water_map") == null:
			_fail("The water monster is incomplete")
			return
		for bone in ["Body", "Head", "ArmL", "HandR", "Gun", "Halo", "Drop"]:
			if resident.skeleton.find_bone(bone) < 0:
				_fail("The water monster lacks the bone " + bone)
				return
		for sound: String in resident.sounds.PEAKS:
			if sound.begins_with("necalevia/") and resident.sounds._stream(sound.get_file()) == null:
				_fail("Monster sound missing: " + sound)
				return
		resident.free()
	for zone in ["House", "HomePoint", "Nature", "Solids", "HologramArtifact"]:
		if world.get_node_or_null(zone) == null:
			_fail("Missing from the island: " + zone)
			return
	if world.get_node("Nature").get_child_count() < 40:
		_fail("The plants did not load")
		return
	# Real collision follows the visible shore and the lake. The shore spots come
	# from the plan the island was built on rather than remembered coordinates, so
	# a grown island is tested along its own waterline: dry a dozen metres inside
	# the outline, where the meadow lies flat, and wet well out beyond the slope,
	# on the seabed's own floor - not eight metres out, where the slope meets that
	# floor and a mesh of any resolution has to cut the corner. The coast the
	# island used to end at is checked to be land now, that beach having become
	# meadow. tests/test_island_shore.py keeps these distances honest.
	if world.get_node_or_null("IslandGround") == null or world.get_node_or_null("Ocean") == null:
		_fail("Island or open sea is missing")
		return
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var beach: Vector2 = world.get("_beach_half")
	var middle: Vector2 = world.get("_island_at")
	# (-40, 22) sits in the join field west of the second cut: the old (-30, 22)
	# fell inside the parit once it was dug at x -28, and a wet spot cannot
	# stand in for dry meadow.
	for spot in [[Vector2(-40, 22), true], [Vector2(20, -2), true], [Vector2(0, 38), true],
			[middle + Vector2(beach.x - 12.0, 0.0), true],
			[middle + Vector2(-(beach.x - 12.0), 0.0), true],
			[middle + Vector2(0.0, beach.y - 10.0), true],
			[middle + Vector2(beach.x + 16.0, 0.0), false],
			[middle + Vector2(0.0, -(beach.y + 16.0)), false],
			[Vector2(3.4, -21.6), true]]: # The filled lake is dry ground now.
		var p: Vector2 = spot[0]
		var query := PhysicsRayQueryParameters3D.create(Vector3(p.x, 8, p.y), Vector3(p.x, -4, p.y), 1)
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty() or absf(hit.position.y - world.ground_at(p)) > 0.08 or (absf(hit.position.y) < 0.01) != spot[1]:
			_fail("Ground is wrong at %s" % p)
			return
	var original_position: Vector3 = player.global_position
	for out in [Vector2(95, 10), Vector2(-90, -50), Vector2(4, -21),
			middle + Vector2(beach.x + 14.0, 0.0), middle + Vector2(0.0, beach.y + 12.0),
			middle + Vector2(-(beach.x + 14.0), 0.0),
			middle + Vector2(beach.x + 10.0, beach.y + 10.0)]:
		player.global_position = Vector3(out.x, 1.0, out.y)
		await physics_frame
		await physics_frame
		var now := Vector2(player.position.x, player.position.z)
		if now.distance_to(world.keep_inside(now)) > 0.1 or world.shore_distance(now) > 0.8 or world.lake_distance(now) < -0.8:
			_fail("Player escaped the shoreline at %s" % now)
			return
	# The island is split in two for real: every cut in the plan is dug into the
	# ground (open water the ray can fall into), its banks stand dry again a metre
	# or two out, the water is held back where she steps off the bridge, and the
	# owner's two bridge meshes - used as they came, unscaled - are in the scene.
	var bridge_root = world.get_node_or_null("Bridges")
	if bridge_root == null or bridge_root.get_child_count() < 2 \
			or world.find_child("BridgeSolid", true, false) == null:
		_fail("The bridge package is not placed over the cuts")
		return
	var layout: Dictionary = world.get("_plan")
	for cut in layout.cuts:
		# the crossing is where the plan puts the bridge over this cut, not a
		# remembered z: the parit bridge sits at z 10, the belahan at z 7
		var cross := 7.0
		for bridge in layout.bridges:
			if String(bridge.cut) == String(cut.name):
				cross = float(bridge.at[1])
		var mid := Vector2(float(cut.x), cross)
		if world.channel_distance(mid) < 1.0 or world.ground_at(mid) > -0.9:
			_fail("The cut at %s was never dug into the ground" % mid)
			return
		var bed := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(mid.x, 8, mid.y), Vector3(mid.x, -5, mid.y), 1))
		if bed.is_empty() or bed.position.y > -0.4:
			_fail("No water hole to fall into at %s" % mid)
			return
		var bank := Vector2(mid.x + float(cut.half_w) + 2.4, cross)
		if world.ground_at(bank) < -0.6 or world.channel_distance(bank) > 0.0:
			_fail("The bank of the cut at %s is still open water" % bank)
			return
		# nine metres along the water from the deck she must be shoved back onto
		# the bank; only the deck itself lets her stand over the cut
		var off_bridge := Vector2(mid.x, cross + 9.0)
		if world.keep_inside(off_bridge).distance_to(off_bridge) < 0.1:
			_fail("She can walk into the canal beside the bridge at %s" % off_bridge)
			return
		var on_bridge := Vector2(mid.x, cross)
		if world.keep_inside(on_bridge).distance_to(on_bridge) > 0.1:
			_fail("The bridge deck over %s is sealed off" % String(cut.name))
			return
		var deck := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(mid.x, 6.0, cross), Vector3(mid.x, -3.0, cross), 8))
		# the deck must be above the water she would otherwise be swimming in
		if deck.is_empty() or deck.position.y < -0.2:
			_fail("no deck to walk over %s: hit %s" % [String(cut.name), deck])
			return
	player.global_position = original_position
	player.velocity = Vector3.ZERO
	for i in range(12):
		await physics_frame
	var hud := root.find_child("TouchOverlay", true, false)
	if not hud._icons.has("portrait") or hud._label is SystemFont or hud._label == ThemeDB.fallback_font or hud._strokes.size() != 4:
		_fail("HUD portrait, typeface or icons missing")
		return
	if root.find_child("MiniMap", true, false)._picture == null or root.find_child("MiniMap", true, false)._map_badge == null or root.find_child("AutoAimButton", true, false) != null:
		_fail("Round map missing, badge missing, or the auto aim switch is back")
		return
	if root.find_child("LoadingScreen", true, false) != null:
		_fail("a loading screen stands at boot again")
		return
	# Verify Full Map and the house (door swings open, walk in, bed heal, walk out) from the packs.
	player.open_full_map()
	await process_frame
	if not player.full_map_open or player.get_full_map().get_destinations().size() != 6:
		_fail("FullMap did not open with 6 destinations (far island closed, lake filled in)")
		return
	player.close_full_map()
	if player.full_map_open:
		_fail("FullMap did not close")
		return
	# The GLB front door swings open as she nears it; she walks through it.
	var interior_node: Node3D = world.get("house_interior")
	var door_out: Vector3 = world.call("house_door_pos")
	player.global_position = door_out + Vector3(0.0, 0.1, 0.4)
	player.velocity = Vector3.ZERO
	for i in range(45):
		await physics_frame
	if float(world.get("_door_angle")) < 1.2:
		_fail("Front door did not swing open at the doorstep")
		return
	player.global_position = interior_node.global_position + Vector3(1.45, 0.1, 2.2)
	player.velocity = Vector3.ZERO
	for i in range(10):
		await physics_frame
	if not player.inside_house or not bool(world.get("inside_house")):
		_fail("Walking through the front door did not put her indoors")
		return
	player.health = 10.0
	# Sleep only works in the dark: jump the clock to midnight and let the
	# weather update its daylight before lying down.
	var weather := world.get_node_or_null("Weather")
	if weather != null and weather.has_method("set_hour"):
		weather.call("set_hour", 0.0)
	for i in range(5):
		await physics_frame
	player.lie_down_on_bed()
	for i in range(25):
		await physics_frame
	if not player.resting_on_bed or player._zhao.pose_mode != "lie" or player.health < player.max_health:
		_fail("Zhao failed to lie on bed inside house and restore health")
		return
	player.wake_up_from_bed()
	await physics_frame
	if player.resting_on_bed or player._zhao.pose_mode != "none":
		_fail("Zhao failed to wake up from bed")
		return
	player.global_position = door_out + Vector3(0.0, 0.1, 0.4)
	player.velocity = Vector3.ZERO
	for i in range(10):
		await physics_frame
	if player.inside_house or bool(world.get("inside_house")):
		_fail("Stepping back out the front door did not take her outdoors")
		return
	player.global_position = original_position
	player.velocity = Vector3.ZERO
	player._yaw = 0.0
	player._visual.rotation = Vector3(0.0, PI, 0.0)
	player._turn_target = PI
	# The station announcement: six voice versions loaded, a random pick that never
	# repeats back to back, the music ducking while it speaks and coming back after,
	# and silence when nobody is aboard.
	var train = root.find_child("Train", true, false)
	var music = root.find_child("Music", true, false)
	var announce_player = train.get("_announce_player") if train != null else null
	var announce_streams: Array = (train.get("_announce_streams") if train != null else [])
	if train == null or music == null or announce_player == null or announce_streams.size() != 6:
		_fail("Station announcement versions missing")
		return
	for stream in announce_streams:
		var length := float(stream.get_length())
		if length < 9.0 or length > 12.0:
			_fail("Station announcement length off: %.2f" % length)
			return
	var last_pick := -1
	for i in range(60):
		var pick := int(train.call("_pick_announcement"))
		if pick == last_pick or pick < 0 or pick > 5:
			_fail("Announcement version repeated or out of range")
			return
		last_pick = pick
	var before_pick := int(train.get("_announce_last"))
	# Walking in: she crosses the platform, down the sill ramp and through
	# the open door on her own legs — there is no boarding button any more.
	# The offers appear once she is walking inside the coach, and walking
	# back out the same door must work too.
	var coach_node: Node3D = (train.get("_cars") as Dictionary)["Coach"]
	var eye_cam: Camera3D = train.get("eye")
	var platform_at: Vector3 = train.call("platform_spot")
	var out_dir := Vector2(platform_at.x - coach_node.global_position.x, platform_at.z - coach_node.global_position.z).normalized()
	player.global_position = platform_at + Vector3(out_dir.x, 0.3, out_dir.y) * 1.6
	player.velocity = Vector3.ZERO
	player._yaw = atan2(-(coach_node.global_position.x - player.global_position.x), -(coach_node.global_position.z - player.global_position.z))
	for i in range(10):
		await physics_frame
	if not (train.call("offers") as Array).is_empty():
		_fail("Buttons are offered outside the train (walking in is her job now)")
		return
	var door_target: Vector3 = coach_node.global_transform * Vector3(0.0, 0.6, 0.9)
	var walked_in := false
	for i in range(600):
		var to_door: Vector3 = door_target - player.global_position
		to_door.y = 0.0
		var local_dir: Vector3 = Basis(Vector3.UP, -float(player._yaw)) * to_door.normalized()
		player.set_move_input(Vector2(local_dir.x, local_dir.z) * 0.7)
		await physics_frame
		if train.get("walker") != null:
			walked_in = true
			break
	player.set_move_input(Vector2.ZERO)
	if not walked_in:
		_fail("Walking through the coach door failed (pos=%s coach=%s platform=%s door=%s)" % [
			player.global_position, coach_node.global_position, platform_at, door_target])
		return
	var walk_labels: Array = []
	for offer in train.call("offers"):
		walk_labels.append(String(offer[0]))
	if walk_labels != ["Jalan", "Duduk", "Keluar"]:
		_fail("Inside offers wrong while walking aboard: %s" % walk_labels)
		return
	if eye_cam != null and eye_cam.current:
		_fail("The interior camera took over while she is still walking inside")
		return
	# Back out through the same door on her own legs.
	var out_target: Vector3 = platform_at + Vector3(out_dir.x, 0.0, out_dir.y) * 2.2
	var walked_out := false
	for i in range(600):
		var to_out: Vector3 = out_target - player.global_position
		to_out.y = 0.0
		var local_out: Vector3 = Basis(Vector3.UP, -float(player._yaw)) * to_out.normalized()
		player.set_move_input(Vector2(local_out.x, local_out.z) * 0.7)
		await physics_frame
		if train.get("walker") == null and player.global_position.distance_to(out_target) < 1.2:
			walked_out = true
			break
	player.set_move_input(Vector2.ZERO)
	if not walked_out or player.global_position.y < 0.3:
		_fail("Walking back out of the coach door failed (pos=%s)" % player.global_position)
		return
	# In again, then the inside buttons by real touch: Duduk mounts her on
	# the bench, Berdiri puts her back on her own feet inside the coach.
	walked_in = false
	for i in range(600):
		var to_door2: Vector3 = door_target - player.global_position
		to_door2.y = 0.0
		var local_dir2: Vector3 = Basis(Vector3.UP, -float(player._yaw)) * to_door2.normalized()
		player.set_move_input(Vector2(local_dir2.x, local_dir2.z) * 0.7)
		await physics_frame
		if train.get("walker") != null:
			walked_in = true
			break
	player.set_move_input(Vector2.ZERO)
	if not walked_in:
		_fail("Walking back into the coach failed")
		return
	var overlay_node = root.find_child("TouchOverlay", true, false)
	var sit_button: Button = overlay_node.find_child("TrainButton1", true, false) as Button
	for i in range(60):
		await physics_frame
		if sit_button != null and sit_button.visible and sit_button.text == "Duduk":
			break
	if sit_button == null or not sit_button.visible or sit_button.text != "Duduk":
		_fail("Duduk button not shown inside the train")
		return
	var offer_tap := InputEventScreenTouch.new()
	offer_tap.index = 7
	var offer_release := InputEventScreenTouch.new()
	offer_release.index = 7
	offer_tap.position = sit_button.get_global_rect().get_center()
	offer_tap.pressed = true
	root.push_input(offer_tap, true)
	offer_release.position = offer_tap.position
	offer_release.pressed = false
	root.push_input(offer_release, true)
	for i in range(30):
		await physics_frame
		if bool(train.get("seated")):
			break
	if not bool(train.get("seated")):
		_fail("Touching Duduk did not sit her down")
		return
	for i in range(60):
		await physics_frame
		if sit_button.visible and sit_button.text == "Berdiri":
			break
	if not sit_button.visible or sit_button.text != "Berdiri":
		_fail("Berdiri button not shown after sitting")
		return
	offer_tap.position = sit_button.get_global_rect().get_center()
	offer_tap.pressed = true
	root.push_input(offer_tap, true)
	offer_release.position = offer_tap.position
	offer_release.pressed = false
	root.push_input(offer_release, true)
	for i in range(30):
		await physics_frame
		if not bool(train.get("seated")):
			break
	if bool(train.get("seated")) or train.get("walker") == null or train.get("rider") != null:
		_fail("Touching Berdiri did not put her back on her own feet inside")
		return
	# Jalan by touch, from walking aboard: she sits, doors shut, train runs.
	var drive_button: Button = overlay_node.find_child("TrainButton0", true, false) as Button
	for i in range(60):
		await physics_frame
		if drive_button != null and drive_button.visible and drive_button.text == "Jalan":
			break
	if drive_button == null or not drive_button.visible or drive_button.text != "Jalan":
		_fail("Jalan button not shown while walking aboard")
		return
	offer_tap.position = drive_button.get_global_rect().get_center()
	offer_tap.pressed = true
	root.push_input(offer_tap, true)
	offer_release.position = offer_tap.position
	offer_release.pressed = false
	root.push_input(offer_release, true)
	for i in range(40):
		train.set("_clock", 99.0)
		await physics_frame
		if int(train.get("state")) == 3: # RUNNING
			break
	train.set("_clock", float(train.get("ride_time")) - 5.0)
	for i in range(10):
		await physics_frame
		if announce_player.playing:
			break
	if not announce_player.playing:
		_fail("Announcement did not trigger as the train neared the station")
		return
	if int(train.get("_announce_last")) == before_pick:
		_fail("Announcement repeated the previous version")
		return
	if float(music.get("_duck_target")) > 0.99:
		_fail("Music did not duck under the announcement")
		return
	announce_player.stop()
	announce_player.finished.emit()
	await physics_frame
	if float(music.get("_duck_target")) < 0.99:
		_fail("Music did not come back after the announcement")
		return
	for i in range(420):
		await physics_frame
		if int(train.get("state")) == 4: # ARRIVED on the far platform
			break
	var loop_len: float = float(train.get("_line").get("length"))
	if int(train.get("state")) != 4 or fposmod(float(train.get("s")), loop_len) > 0.6:
		_fail("Train did not come back to the first platform (state=%d s=%.1f)" % [int(train.get("state")), float(train.get("s"))])
		return
	train.call("let_go", player.global_position)
	var run: Dictionary = train.get("_run")
	run.erase("announced")
	train.set("_run", run)
	train.set("_clock", float(train.get("ride_time")) - 5.0)
	for i in range(6):
		await physics_frame
	if announce_player.playing:
		_fail("Announcement sounded with nobody aboard")
		return
	train.set("state", 0) # OPEN again, parked where the check left it.
	train.set("_clock", 0.0)
	player.global_position = original_position
	player.velocity = Vector3.ZERO
	player._yaw = 0.0
	player._visual.rotation = Vector3(0.0, PI, 0.0)
	player._turn_target = PI
	# House fixes: the floor wears the MegaKit wooddark plank tiles, the door
	# leaf is the GLB's own geometry, and she walks in AND back out by movement
	# through the same doorway (never stuck inside).
	var floor_tile = root.find_child("HouseWoodTile", true, false)
	if floor_tile == null:
		_fail("House floor is not the MegaKit tile asset")
		return
	var door_leaf = root.find_child("FrontDoorLeaf", true, false)
	# the leaf is the GLB scene itself (a Node3D root now, not a lone
	# MeshInstance3D as the old house built it), so look for the mesh inside it
	var leaf_mesh_ok := false
	if door_leaf != null:
		for mi in door_leaf.find_children("*", "MeshInstance3D", true, false):
			if mi.get("mesh") is ArrayMesh:
				leaf_mesh_ok = true
				break
	if not leaf_mesh_ok:
		_fail("Front door leaf is not the GLB's own geometry")
		return
	var door_out3: Vector3 = world.call("house_door_pos")
	var inside_pt: Vector3 = world.call("place", "house") + Vector3(0.0, 0.1, 0.3)
	player.global_position = door_out3 + Vector3(-1.6, 0.2, 0.0)
	player.velocity = Vector3.ZERO
	player._yaw = atan2(-(inside_pt.x - player.global_position.x), -(inside_pt.z - player.global_position.z))
	for i in range(10):
		await physics_frame
	for leg in range(2):
		# leg 1 walks back out to the spot directly in front of the door, so the
		# straight line goes through the doorway itself; the old target sat
		# 2,2 m west of the door and the line clipped the wall beside it
		var target: Vector3 = inside_pt if leg == 0 else door_out3
		var reached := false
		for i in range(420):
			var to_target: Vector3 = target - player.global_position
			to_target.y = 0.0
			var local: Vector3 = Basis(Vector3.UP, -float(player._yaw)) * to_target.normalized()
			player.set_move_input(Vector2(local.x, local.z) * 0.55)
			await physics_frame
			if leg == 0 and player.inside_house:
				reached = true
				break
			if leg == 1 and not player.inside_house:
				reached = true
				break
		player.set_move_input(Vector2.ZERO)
		if not reached:
			_fail("Walking through the front door failed (leg %d, pos=%s inside=%s door=%.2f)" % [leg, player.global_position, player.inside_house, float(world.get("_door_angle"))])
			return
	# Weather spells: sunny and rain alternate on the in-game clock on every
	# device date, starting dry at 09:00, never one endless rain.
	var weather_script = load("res://game/world/Weather.gd")
	var wet_count := 0
	var longest_run := 0
	var run_now := 0
	var saw_dry := false
	var saw_wet := false
	for m in range(0, 2880, 5):
		var falls: bool = bool(weather_script.spell_falling(float(m)))
		if falls:
			saw_wet = true
			wet_count += 1
			run_now += 5
			longest_run = maxi(longest_run, run_now)
		else:
			saw_dry = true
			run_now = 0
	var wet_share := float(wet_count) / 576.0
	if bool(weather_script.spell_falling(540.0)) or not saw_dry or not saw_wet or wet_share < 0.08 or wet_share > 0.45 or longest_run > 240:
		_fail("Sunny/rain spells do not alternate sanely (wet=%.2f longest=%d)" % [wet_share, longest_run])
		return
	# Settings gear: in place of the old launcher button, opens the panel,
	# and a change applies now and survives a reopen (read back from
	# user://settings.cfg exactly as at boot).
	var gear_button = root.find_child("SettingsButton", true, false)
	if gear_button == null:
		_fail("Settings gear button missing")
		return
	var peluncur_left := false
	for b in root.find_children("*", "Button", true, false):
		if (b as Button).text == "Peluncur":
			peluncur_left = true
	if peluncur_left:
		_fail("The Peluncur button is still on the HUD")
		return
	gear_button.pressed.emit()
	for i in range(30):
		await physics_frame
		if bool(player.get("settings_open")):
			break
	var panel = root.find_child("SettingsPanel", true, false)
	if panel == null or not panel.visible or not bool(player.get("settings_open")):
		_fail("Gear did not open the settings panel")
		return
	var sun_node = root.find_child("Sunlight", true, false) as DirectionalLight3D
	var shadow_off = panel.find_child("ShadowOff", true, false) as Button
	if sun_node == null or shadow_off == null:
		_fail("Sun or shadow control missing")
		return
	shadow_off.pressed.emit()
	for i in range(10):
		await physics_frame
	if sun_node.shadow_enabled:
		_fail("Shadow off did not take effect")
		return
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") != OK or int(cfg.get_value("game", "shadow", 2)) != 0:
		_fail("Shadow choice was not saved")
		return
	var gs_script = load("res://game/GameSettings.gd")
	var reopened: Dictionary = gs_script.load_values()
	var fresh_sun := DirectionalLight3D.new()
	gs_script.apply_shadows(reopened, fresh_sun)
	if fresh_sun.shadow_enabled or int(reopened.get("shadow", 2)) != 0:
		_fail("Shadow choice did not survive reopening")
		return
	fresh_sun.free()
	var shadow_high = panel.find_child("ShadowHigh", true, false) as Button
	shadow_high.pressed.emit()
	for i in range(10):
		await physics_frame
	if not sun_node.shadow_enabled or sun_node.directional_shadow_max_distance < 34.0:
		_fail("Shadow high did not come back")
		return
	var close_button = panel.find_child("CloseSettings", true, false) as Button
	close_button.pressed.emit()
	var close_guard := 0
	while panel.visible and close_guard < 60:
		await physics_frame
		close_guard += 1
	if panel.visible or bool(player.get("settings_open")):
		_fail("Settings panel did not close")
		return
	# Backpack UI: the hotbar along the bottom, its backpack slot opens the
	# paged box panel, and the side arrows turn pages (UI only, no items yet).
	var hotbar = root.find_child("Hotbar", true, false)
	var backpack_button = root.find_child("BackpackButton", true, false) as Button
	if hotbar == null or backpack_button == null:
		_fail("Backpack hotbar missing")
		return
	backpack_button.pressed.emit()
	for i in range(20):
		await physics_frame
		if bool(player.get("backpack_open")):
			break
	var backpack_panel = root.find_child("BackpackPanel", true, false)
	if backpack_panel == null or not backpack_panel.visible or not bool(player.get("backpack_open")):
		_fail("Backpack icon did not open the panel")
		return
	var backpack_ui = backpack_panel.get_parent()
	var page_right = backpack_panel.find_child("PageRight", true, false) as Button
	var page_left = backpack_panel.find_child("PageLeft", true, false) as Button
	if page_right == null or page_left == null or int(backpack_ui.get("_page")) != 0 or page_right.disabled or not page_left.disabled:
		_fail("Backpack paging starts wrong")
		return
	var presses := 0
	while not page_right.disabled and presses < 16:
		page_right.pressed.emit()
		await physics_frame
		presses += 1
	var last_page: int = int(backpack_ui.get("_page"))
	if last_page != presses or not page_right.disabled:
		_fail("Right arrow did not reach the last page")
		return
	page_left.pressed.emit()
	await physics_frame
	if int(backpack_ui.get("_page")) != last_page - 1 or page_left.disabled:
		_fail("Left arrow did not go back a page")
		return
	backpack_button.pressed.emit()
	for i in range(10):
		await physics_frame
	if backpack_panel.visible or bool(player.get("backpack_open")):
		_fail("Backpack panel did not close")
		return
	# Farming UI: the axe button in the top-right row slides the wood/stone
	# counters out and back (the chopping itself is covered by hud_review).
	var axe_button = root.find_child("AxeButton", true, false) as Button
	var farm_ui = root.find_child("FarmingUI", true, false)
	if axe_button == null or farm_ui == null:
		_fail("Farming axe button missing")
		return
	axe_button.pressed.emit()
	for i in range(30):
		await physics_frame
		if bool(farm_ui.get("_flyout_open")):
			break
	if not bool(farm_ui.get("_flyout_open")) or root.find_child("WoodCount", true, false) == null or root.find_child("StoneCount", true, false) == null:
		_fail("Axe button did not open the resource counters")
		return
	axe_button.pressed.emit()
	for i in range(30):
		await physics_frame
		if not bool(farm_ui.get("_flyout_open")):
			break
	if bool(farm_ui.get("_flyout_open")):
		_fail("Axe button did not close the resource counters")
		return
	var farm_node = root.find_child("Farming", true, false)
	if farm_node == null:
		_fail("Farming logic missing")
		return
	for i in range(30):
		await physics_frame
	var farm_trees: Array = farm_node.get("_trees")
	var farm_rocks: Array = farm_node.get("_rocks")
	if farm_trees.size() < 40 or farm_rocks.size() < 27:
		_fail("Farming targets from all islands not registered (%d trees, %d rocks)" % [farm_trees.size(), farm_rocks.size()])
		return
	# Save & load: her progress round-trips through user://savegame.cfg.
	var save_path := "user://savegame.cfg"
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	var saved_pos := original_position + Vector3(3.0, 0.0, 2.0)
	player.global_position = saved_pos
	player.health = 37.5
	player._yaw = 0.7
	for i in range(4):
		await physics_frame
	game.call("save_progress")
	if not FileAccess.file_exists(save_path):
		_fail("Progress was not saved")
		return
	player.global_position = original_position
	player.health = player.max_health
	player._yaw = 0.0
	game.call("_apply_save")
	for i in range(6):
		await physics_frame
	var back_at := Vector2(player.global_position.x, player.global_position.z)
	if back_at.distance_to(Vector2(saved_pos.x, saved_pos.z)) > 0.75 or absf(player.health - 37.5) > 0.01 or absf(player._yaw - 0.7) > 0.01:
		_fail("Saved progress did not come back (pos=%s hp=%s yaw=%s)" % [player.global_position, player.health, player._yaw])
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	player.global_position = original_position
	player.velocity = Vector3.ZERO
	player.health = player.max_health
	player._yaw = 0.0
	player._visual.rotation = Vector3(0.0, PI, 0.0)
	player._turn_target = PI
	# Far-island access is temporarily closed: the rail is a shorter loop on the
	# first island, but the island, its station and its map rect stay in place.
	var railway = root.find_child("Railway", true, false)
	var line = railway.get("line") if railway != null else null
	if line == null or float(line.get("far_stop")) >= 0.0 or line.get("stops").size() != 1 or float(line.get("length")) < 400.0 or float(line.get("length")) > 1400.0:
		_fail("Railway was not shortened to the first island")
		return
	var far_station_node = root.find_child("FarStation", true, false)
	if far_station_node == null or root.find_child("FarIsland", true, false) == null:
		_fail("Far island or its station was deleted instead of closed")
		return
	for dest in player.get_full_map().get_destinations():
		if String(dest.get("island")) == "Pulau Jauh":
			_fail("Full map still offers access to the closed far island")
			return
	var minimap = root.find_child("MiniMap", true, false)
	var far_rect: Rect2 = minimap.get("_far_world")
	if not far_rect.has_point(Vector2(far_station_node.global_position.x, far_station_node.global_position.z)):
		_fail("Mini map far island rect missed the far station")
		return
	# Grass: the shader clearing covers exactly the house walls (blades
	# rooted under the floor/walls stay out), patches just outside the house
	# are still planted, and walking the perimeter never toggles suppression.
	var grass_node = root.find_child("Grass", true, false)
	var patches: Array = grass_node.get("_patches")
	if patches.is_empty():
		_fail("Grass patches missing")
		return
	var house_c: Vector2 = world.get("_house_pos")
	var grass_meshes: Array = grass_node.get("_meshes")
	var grass_mat: ShaderMaterial = null
	if not grass_meshes.is_empty():
		grass_mat = (grass_meshes[0] as ArrayMesh).surface_get_material(0) as ShaderMaterial
	var clearing: Vector4 = Vector4.ZERO
	if grass_mat != null:
		clearing = grass_mat.get_shader_parameter("house_clear")
	if grass_mat == null or absf(clearing.x - house_c.x) > 0.01 or absf(clearing.y - house_c.y) > 0.01 or clearing.z < 4.0 or clearing.z > 4.4 or clearing.w < 4.0 or clearing.w > 4.4:
		_fail("House grass clearing is not just the house walls: %s" % clearing)
		return
	var near_outside := false
	for patch in patches:
		var gp: Vector3 = patch.global_position
		var at := Vector2(gp.x, gp.z)
		if at.distance_to(house_c) < 10.0 and not bool(world.call("_in_house_footprint", at)):
			near_outside = true
			break
	if not near_outside:
		_fail("Grass patches just outside the house were cleared away")
		return
	for k in range(8):
		var ang := TAU * float(k) / 8.0
		var ring: Vector2 = house_c + Vector2(cos(ang), sin(ang)) * 9.0
		player.global_position = Vector3(ring.x, 1.5, ring.y)
		player.velocity = Vector3.ZERO
		for i in range(15):
			await physics_frame
		if bool(grass_node.get("suppressed")):
			_fail("Grass suppression toggled around the house")
			return
	player.global_position = original_position
	player.velocity = Vector3.ZERO
	player.set_move_input(Vector2.ZERO)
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
	# Zhao wears the supplied Dust Bunny art as it is: every surface must carry
	# its own diffuse from that package (the textures take over a dustbunny path
	# when they load) plus the outline pass. A self-made substitute must fail here.
	var sword_mesh := player._zhao.weapon as MeshInstance3D
	var sword_material := sword_mesh.get_surface_override_material(0) as StandardMaterial3D
	if sword_material == null or sword_material.albedo_texture == null or sword_material.next_pass == null:
		_fail("Zhao sword is missing the original Dust Bunny texture or its outline")
		return
	for part in player._zhao.find_children("*", "MeshInstance3D", true, false):
		if part.name == "XiaoZhao_HairShadow":
			continue
		for surface in part.mesh.get_surface_count():
			var visual_material := part.get_surface_override_material(surface) as StandardMaterial3D
			if visual_material == null or visual_material.albedo_texture == null:
				_fail("Zhao surface is missing the original Dust Bunny diffuse: " + part.name)
				return
			if not String(visual_material.albedo_texture.resource_path).contains("dustbunny"):
				_fail("Zhao surface is not the supplied Dust Bunny art: " + part.name)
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
	var walk_delta: float = zrig.get_bone_global_pose(right_hand).origin.distance_to(idle_wrist)
	if player._active_animation != "Walk_Loop" or walk_delta < 0.005:
		_fail("Walk did not animate Zhao (anim=%s delta=%.5f clip=%s pose=%s floor=%s vel=%s pos=%s orig=%s house=%s bed=%s map=%s clip_on=%s)" % [player._active_animation, walk_delta, player._zhao.playing_clip(), player._zhao.pose_mode, player.is_on_floor(), player.velocity, player.global_position, original_position, player.inside_house, player.resting_on_bed, player.full_map_open, player._zhao.native_animator.is_playing()])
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
		_face_open(player)
		player.select_skill(skill)
		if skill == 1:
			player.energy = 0.5
			if player.request_shot():
				_fail("ULT started without full energy")
				return
			player.energy = 1.0
		player.request_shot()
		var expected_clip := "Attack_Special_01" if skill == 0 else "SwitchIn_Attack_Ex_Start"
		if player._zhao.native_animator.current_animation != expected_clip:
			_fail("Wrong original skill animation: " + expected_clip)
			return
		for frame in range(3):
			await physics_frame
		if player._shot_timer <= 0.0 or player._active_animation != "OverhandThrow":
			_fail("Overhand throw did not start for skill %d (timer=%s anim=%s ground=%s moving=%s)" % [skill, player._shot_timer, player._active_animation, player.is_on_floor(), player._moving_throw])
			return
		await process_frame
		for i in range(26):
			await physics_frame
		var shots := root.find_children("MagicProjectile", "Node3D", true, false)
		if shots.size() != 1 - skill or not player._spell_fired: # ULT is all sword.
			_fail("Skill %d did not launch exactly one projectile (%d, fired %s, at %s)" % [skill, shots.size(), player._spell_fired, player.global_position])
			return
		if skill == 0 and shots[0].find_child("FlightSpear", true, false) != null or player.find_child("HeldSpear", true, false) != null:
			_fail("The spear is back")
			return
		if skill == 0 and (shots[0].get_node_or_null("FirePlume") == null or not shots[0].fire_impact):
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
	# One touch is one cast, at once and without waiting for the release.
	_face_open(player)
	var viewport_size := root.get_visible_rect().size
	var touch := InputEventScreenTouch.new()
	touch.index = 31
	touch.position = player.skill_button_center(viewport_size)
	touch.pressed = true
	root.push_input(touch, true)
	if player._shot_timer <= 0.0 or player._zhao.action_clip() != "Attack_Special_01":
		_fail("Touch did not cast SKILL at once")
		return
	var start: Vector3 = player._fireball_hand_position()
	for i in range(80):
		await physics_frame
	var bolts := root.find_children("MagicProjectile", "Node3D", true, false)
	if bolts.size() != 1 or player._whoosh_audio.stream == null:
		_fail("A held touch did not throw exactly one ice bolt")
		return
	touch.pressed = false
	root.push_input(touch, true)
	var flown: float = Vector2(bolts[0].global_position.x - start.x, bolts[0].global_position.z - start.z).length()
	if flown > 20.0 or flown < 3.0:
		_fail("Ice bolt range is wrong: %s" % flown)
		return
	for shot in bolts:
		shot.queue_free()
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
		# Looked at as it leaves the hand: a tree may stand in its way.
		for i in range(40):
			await physics_frame
			if player._spell_fired:
				break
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
	# The bolt is swept against a real collider.
	var prior_cast_wait := 0
	while (player._zhao._native_action or player._shot_timer > 0.0) and prior_cast_wait < 1200:
		await physics_frame
		prior_cast_wait += 1
	var ahead := _face_open(player)
	var target := Target.new()
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3, 4, 0.2)
	shape_node.shape = shape
	target.add_child(shape_node)
	player.get_parent().add_child(target)
	target.global_position = player.global_position + ahead * 9.0 + Vector3.UP * 1.3
	target.global_rotation.y = atan2(ahead.x, ahead.z)
	if not player.request_shot():
		_fail("Shot did not start after the previous authored cast")
		return
	for i in range(120):
		await physics_frame
	if target.hits != 1:
		_fail("Bolt sweep did not hit its target exactly once")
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
		_fail("Skill animation did not complete before input tests")
		return
	# F key and mouse cast on the press as well.
	var key := InputEventKey.new()
	key.keycode = KEY_F
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = player.skill_button_center(viewport_size)
	for event in [key, click]:
		event.pressed = true
		root.push_input(event, true)
		if player._shot_timer <= 0.0:
			_fail("Key or mouse did not cast")
			return
		event.pressed = false
		root.push_input(event, true)
		var cast_wait := 0
		while (player._zhao._native_action or player._shot_timer > 0.0 or cast_wait < 95) and cast_wait < 900:
			await physics_frame
			cast_wait += 1
		for shot in root.find_children("MagicProjectile", "Node3D", true, false):
			shot.queue_free()
	# Artifact is centered, prompt gated by distance, actual button starts the
	# animated scan; two water monsters appear and can be targeted/hit.
	var artifact = player.get_parent().get_node_or_null("HologramArtifact")
	var overlay = root.find_child("TouchOverlay", true, false)
	var fight := overlay.get_node_or_null("FightButton") as Button
	if artifact == null or artifact.global_position.distance_to(world.place("arena")) > 0.01 or fight == null:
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
	var foes := get_nodes_in_group("targetable_enemies")
	if foes.size() != 2:
		_fail("Scanner did not spawn exactly two enemies")
		return
	for enemy in foes:
		if not enemy.name.contains("WaterMonster") and enemy.get("fury") == null or enemy.skeleton == null:
			_fail("The arena's enemies are not water monsters")
			return
	# Without any switch she still turns to the enemy near her and hits it.
	var nearest: Node3D
	var aim_wait := 0
	while nearest == null and aim_wait < 900:
		player.health = player.max_health
		for enemy in foes:
			if player._flat_offset(enemy).length() < 4.5 and not player._zhao._native_action:
				nearest = enemy
		await physics_frame
		aim_wait += 1
	if nearest != null:
		var side: Vector3 = player._flat_offset(nearest)
		player._visual.rotation.y = atan2(side.x, side.z) + 1.0 # Looks past it.
	if nearest == null or not player.request_shot():
		_fail("No enemy came near, or the skill did not start")
		return
	if not player._sword_target in foes or player._visual.global_basis.z.normalized().dot(player._flat_offset(player._sword_target).normalized()) < 0.98:
		_fail("The skill did not turn her toward an enemy (target %s, %s, looks %s)" % [player._sword_target, player._flat_offset(nearest), player._visual.global_basis.z])
		return
	nearest = player._sword_target
	for i in range(88):
		await physics_frame
	if is_instance_valid(nearest) and nearest.hp >= nearest.max_hp:
		_fail("The skill did not hit the enemy")
		return
	# Verify damage/defeat and encounter resets without unbounded spawns.
	for enemy in foes:
		if is_instance_valid(enemy):
			enemy.receive_fireball_hit(1000.0, player, enemy.global_position, Vector3.FORWARD)
	for i in range(100):
		await physics_frame
	if artifact.state != "idle" or get_nodes_in_group("targetable_enemies").size() != 0:
		_fail("Encounter did not cleanly reset")
		return
	while player._zhao._native_action or player._shot_timer > 0.0:
		await physics_frame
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
	print("CONTENT_SMOKE_OK character=true hud=true skills=true artifact=true water=true assist=true")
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

# Turns her toward the longest free line, so a bolt meets no tree on its way.
func _face_open(player) -> Vector3:
	var best := Vector3.BACK
	var longest := 0.0
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for i in 32:
		var ahead := Vector3(sin(TAU * i / 32.0), 0.0, cos(TAU * i / 32.0))
		var free := 20.0
		for shift in [-0.6, 0.0, 0.6]:
			var from: Vector3 = player.global_position + Vector3.UP * 1.1 + ahead.cross(Vector3.UP) * shift
			var query := PhysicsRayQueryParameters3D.create(from, from + ahead * 20.0)
			query.exclude = [player.get_rid()]
			var met := space.intersect_ray(query)
			if not met.is_empty():
				free = minf(free, from.distance_to(met.position))
		if free > longest:
			longest = free
			best = ahead
	player._visual.rotation.y = atan2(best.x, best.z)
	return best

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
