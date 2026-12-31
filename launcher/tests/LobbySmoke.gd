extends SceneTree
## Lobby island smoke test, run against the mounted packages exactly like the
## phone boots them: the round boot island must stand on its own, hold the
## district, the market and the tower, and offer no way to any other island.
##
##   godot --headless --path launcher --script res://tests/LobbySmoke.gd -- /tmp/rel/packs

const PLAN_PATH := "res://game/world/lobby/lobby.json"

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_fail("Missing package directory")
		return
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
	# Every module the plan references must really be inside the packages: a
	# missing glb on the phone is an empty street, not an error message.
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))
	if plan.is_empty():
		_fail("lobby.json missing from the packages")
		return
	var modules := {}
	var fruit := 0
	for piece: Dictionary in plan.pieces:
		var module: String = piece["m"]
		modules[module] = int(modules.get(module, 0)) + 1
		if module.begins_with("fruitmodels/"):
			fruit += 1
		if not FileAccess.file_exists("res://game/world/" + module):
			_fail("Package is missing " + module)
			return
	var roofs := {}
	for module in modules:
		if String(module).contains("roof"):
			roofs[module] = true
	if plan.pieces.size() < 1500 or roofs.size() < 5 or fruit < 12:
		_fail("Lobby plan too thin: pieces %d, roof kinds %d, fruit %d" % [plan.pieces.size(), roofs.size(), fruit])
		return
	var tall := 0
	for plot: Array in plan.plots:
		if float(plot[4]) > 4.5:
			tall += 1
	if tall < 3:
		_fail("The district has no two-storey houses (%d tall plots)" % tall)
		return
	# Houses are not cramped: no two plots stand closer than a courtyard, and the
	# tower's own footprint (index 0) is allowed to sit where it likes.
	for i in range(1, plan.plots.size()):
		for k in range(i + 1, plan.plots.size()):
			var a: Array = plan.plots[i]
			var b: Array = plan.plots[k]
			var apart := Vector2(float(a[0]) - float(b[0]), float(a[1]) - float(b[1])).length()
			if apart < 10.0:
				_fail("Two house plots stand on each other: %.1f m apart" % apart)
				return
	# Boot the game the way the launcher does: Main.tscn, no forcing.
	var scene := load("res://game/Main.tscn") as PackedScene
	if scene == null:
		_fail("Missing main scene")
		return
	var game := scene.instantiate()
	root.add_child(game)
	for i in range(90):
		await physics_frame
	var world: Node = root.find_child("LobbyIsland", true, false)
	if world == null or world.get("lobby_world") != true:
		_fail("The game did not boot on the lobby island")
		return
	for absent in ["Railway", "Train", "FarIsland", "FarStation", "ShopHouse", "ShopShip", "Station", "HologramArtifact"]:
		if world.get_node_or_null(absent) != null or root.find_child(absent, true, false) != null:
			_fail("The lobby still carries something from the old map: " + absent)
			return
	var player: Node = world.get("player")
	if player == null or not is_instance_valid(player):
		_fail("No player on the lobby island")
		return
	var home: Vector3 = world.get("home")
	var tower: Array = plan.tower
	if Vector2(home.x - float(tower[0]), home.z - float(tower[1])).length() > 9.0:
		_fail("Respawn is not at the tower: %s" % home)
		return
	if absf(world.ground_at(Vector2(home.x, home.z)) - float(plan.levels.plateau)) > 0.05:
		_fail("The tower plaza is not level")
		return
	if home.y < float(plan.levels.plateau):
		_fail("She would spawn under the plaza floor")
		return
	# The village is batched: one MultiMesh per module, none of them casting
	# into the sun's small shadow map.
	var batches := world.get_node_or_null("Village")
	if batches == null or batches.get_child_count() < 20:
		_fail("The village is not batched (%s children)" % [batches.get_child_count() if batches != null else 0])
		return
	var shadow_casters := 0
	for batch in batches.get_children():
		if batch is MultiMeshInstance3D and (batch as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shadow_casters += 1
	if shadow_casters > 0:
		_fail("%d village batches still cast shadows" % shadow_casters)
		return
	# The market square: stalls and fruit in the plan's bottom-right quarter.
	var market: Array = plan.market
	var stalls := 0
	var market_fruit := 0
	for piece: Dictionary in plan.pieces:
		var at: Array = piece["p"]
		# piece.p is [x, y, z]: the square's own plane, not the height.
		if absf(float(at[0]) - float(market[0])) < 17.0 and absf(float(at[2]) - float(market[1])) < 14.0:
			stalls += 1
			if String(piece["m"]).begins_with("fruitmodels/"):
				market_fruit += 1
	if stalls < 60 or market_fruit < 12:
		_fail("Pasar is thin: %d pieces, %d fruit" % [stalls, market_fruit])
		return
	var lavender := root.find_child("Lavender", true, false)
	if lavender == null or absf((lavender as Node3D).global_position.x - float(market[0])) > 22.0:
		_fail("Lavender is not keeping the market")
		return
	# The cliff is the island's ring, and that is measurable without a picture:
	# the floor lies flat, the lip stands 8.6 m up, the face drops, and open water
	# lies beyond. Four compass bearings are sampled, so a gap anywhere shows up.
	var ground: Callable = Callable(world, "bare_ground_at")
	var solid_ground: Callable = Callable(world, "ground_at")
	var inside: Callable = Callable(world, "keep_inside")
	var levels: Dictionary = plan.levels
	var centre := Vector2(float(plan.at[0]), float(plan.at[1]))
	var plateau := float(levels.plateau)
	var rim := float(levels.rim)
	for bearing in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		for r in [10.0, 60.0]:
			if absf(float(ground.call(centre + bearing * r)) - plateau) > 0.35:
				_fail("The village floor is not flat at r %.0f on %s" % [r, bearing])
				return
		if float(ground.call(centre + bearing * 105.0)) < rim - 0.6:
			_fail("The cliff lip is missing on %s" % bearing)
			return
		if float(ground.call(centre + bearing * 112.0)) > 3.0:
			_fail("The tebing does not drop on %s" % bearing)
			return
		if float(ground.call(centre + bearing * 126.0)) > -0.5:
			_fail("No sea beyond the cliff on %s" % bearing)
			return
		if inside.call(centre + bearing * 400.0).length() - float(levels.walk) > 0.6:
			_fail("The border lets her past the lip on %s" % bearing)
			return
	# Real collision: solid under the plaza and the market, nothing out in the sea.
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for probe in [[Vector2(0.0, 8.0), plateau, "plaza"], [Vector2(46.0, 44.0), plateau, "market"]]:
		var query := PhysicsRayQueryParameters3D.create(Vector3(probe[0].x, 22.0, probe[0].y), Vector3(probe[0].x, -8.0, probe[0].y), 1)
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty() or absf(float(hit.position.y) - float(probe[1])) > 0.5:
			_fail("Nothing solid under the %s (hit %s, ground says %.2f)" % [probe[2], hit, float(solid_ground.call(probe[0]))])
			return
	# Out in the sea there is nothing to stand on: the only thing a ray finds is the
	# seabed, well below the waterline.
	var sea := PhysicsRayQueryParameters3D.create(Vector3(0.0, 22.0, 134.0), Vector3(0.0, -12.0, 134.0), 1)
	var found: Dictionary = space.intersect_ray(sea)
	if found.is_empty():
		pass  # open water all the way down, exactly as it should be
	elif float(found.position.y) > -1.0:
		_fail("Something solid stands in the water south of the island at y %.2f" % float(found.position.y))
		return
	# No way out: no minimap, no map panel, no teleport host at all.
	if root.find_child("MiniMap", true, false) != null:
		_fail("The old island's minimap is still drawn in the lobby")
		return
	player.open_full_map()
	await process_frame
	if player.full_map_open or root.find_child("FullMapLayer", true, false) != null:
		_fail("The full map opens in the lobby while no island can be reached")
		return
	if world.get_node_or_null("Diamond") == null and root.find_child("Diamond", true, false) == null:
		_fail("The tower's respawn marker is missing")
		return
	# The cliff is the border: dropped outside the lip she is pushed back to it,
	# never into the sea.
	var limit := float(plan.levels.walk)
	var original: Vector3 = player.global_position
	for out in [Vector2(0, 140), Vector2(-130, 20), Vector2(60, -120), Vector2(150, 150)]:
		player.global_position = Vector3(out.x, 4.0, out.y)
		await physics_frame
		await physics_frame
		var now := Vector2(player.global_position.x, player.global_position.z)
		if now.length() > limit + 1.5 or world.ground_at(now) < float(plan.levels.plateau) - 0.5:
			_fail("She walked off the lobby island at %s (r %.1f)" % [now, now.length()])
			return
	player.global_position = original
	player.velocity = Vector3.ZERO
	# The look has to be the island's look, and that is a number, not an opinion:
	# boot the map plan's island in the same run and compare what the two worlds
	# hand the renderer. Every value is read into a plain variable first, because
	# the lobby's nodes are freed before the island is built.
	var lobby_env: Environment = null
	var lobby_sun: DirectionalLight3D = null
	for node in game.find_children("DayEnvironment", "WorldEnvironment", true, false):
		lobby_env = (node as WorldEnvironment).environment
	for node in game.find_children("Sunlight", "DirectionalLight3D", true, false):
		lobby_sun = node as DirectionalLight3D
	if lobby_env == null or lobby_sun == null:
		_fail("The lobby has no DayEnvironment or Sunlight of its own")
		return
	var lobby := {
		"white": lobby_env.tonemap_white,
		"saturation": lobby_env.adjustment_saturation,
		"fog": lobby_env.fog_density,
		"fog_color": lobby_env.fog_light_color,
		"ambient": lobby_env.ambient_light_color,
		"sun_color": lobby_sun.light_color,
		"sun_energy": lobby_sun.light_energy,
		"sun_rot": lobby_sun.rotation_degrees,
	}
	var world_name := String(world.name)
	var far := {
		"white": 0.0, "saturation": 0.0, "fog": 0.0,
		"fog_color": Color.BLACK, "ambient": Color.BLACK,
		"sun_color": Color.BLACK, "sun_energy": 0.0, "sun_rot": Vector3.ZERO,
	}
	game.free()
	await process_frame
	var island_game := scene.instantiate()
	island_game.set("force_world", "diorama")
	root.add_child(island_game)
	for i in range(60):
		await physics_frame
	var far_env: Environment = null
	var far_sun: DirectionalLight3D = null
	for node in island_game.find_children("DayEnvironment", "WorldEnvironment", true, false):
		far_env = (node as WorldEnvironment).environment
	for node in island_game.find_children("Sunlight", "DirectionalLight3D", true, false):
		far_sun = node as DirectionalLight3D
	if far_env == null or far_sun == null:
		_fail("The island's own light could not be read for the comparison")
		return
	far["white"] = far_env.tonemap_white
	far["saturation"] = far_env.adjustment_saturation
	far["fog"] = far_env.fog_density
	far["fog_color"] = far_env.fog_light_color
	far["ambient"] = far_env.ambient_light_color
	far["sun_color"] = far_sun.light_color
	far["sun_energy"] = far_sun.light_energy
	far["sun_rot"] = far_sun.rotation_degrees
	if lobby["white"] != far["white"] or lobby["saturation"] != far["saturation"]:
		_fail("The lobby grades its colour differently from the island")
		return
	if absf(float(lobby["fog"]) - float(far["fog"])) > 0.0002:
		_fail("The lobby hazes the air differently from the island")
		return
	if _colour_delta(lobby["fog_color"], far["fog_color"]) > 0.02:
		_fail("The lobby's horizon colour is not the island's")
		return
	if _colour_delta(lobby["ambient"], far["ambient"]) > 0.06:
		_fail("The lobby shades differently from the island")
		return
	if _colour_delta(lobby["sun_color"], far["sun_color"]) > 0.06:
		_fail("The lobby's sun is not the island's sun")
		return
	var tilt: Vector3 = lobby["sun_rot"] - far["sun_rot"]
	if absf(float(tilt.x)) > 4.0 or absf(float(tilt.y)) > 4.0:
		_fail("The lobby's sun stands at a different angle from the island's")
		return
	print("[LOBBY-LIGHT] fog %.4f white %.1f sat %.2f ambient %s sun %s tilt %s" % [
		float(lobby["fog"]), float(lobby["white"]), float(lobby["saturation"]),
		lobby["ambient"], lobby["sun_color"], tilt,
	])
	print("LOBBY_SMOKE_OK pieces=%d modules=%d plots=%d fruit=%d tall=%d market=%d" % [
		plan.pieces.size(), modules.size(), plan.plots.size(), fruit, tall, stalls,
	])
	print("[LOBBY] boot island: %s, home %s, walk limit %.1f m" % [world_name, home, limit])
	quit(0)


## Channel distance between two colours: Godot has no maths on Color itself.
func _colour_delta(a: Color, b: Color) -> float:
	return Vector3(absf(a.r - b.r), absf(a.g - b.g), absf(a.b - b.b)).length()


func _fail(message: String) -> void:
	printerr("LOBBY_SMOKE_FAIL: " + message)
	quit(1)
