extends SceneTree
## Verify the mounted release packs and the cube player's real inputs.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_fail("Missing package directory")
		return
	for name in ["core", "characters", "enemies", "world", "ui", "audio"]:
		if not ProjectSettings.load_resource_pack(String(args[0]).path_join("%s_100.pck" % name)):
			_fail("Could not mount " + name)
			return
	var scene := load("res://game/Main.tscn") as PackedScene
	if scene == null:
		_fail("Main scene missing")
		return
	var game := scene.instantiate()
	root.add_child(game)
	for i in range(80):
		await physics_frame
	var players := root.find_children("Player", "CharacterBody3D", true, false)
	if players.size() != 1:
		_fail("Expected one player")
		return
	var player = players[0]
	var cube = player.get_node_or_null("CubePet")
	if cube == null or not cube.ready_model or cube.get_node_or_null("CubeModel") == null:
		_fail("Cube character missing")
		return
	if cube.get_node_or_null("LeftShoe") == null or cube.get_node_or_null("RightShoe") == null:
		_fail("Both shoe models must load from mounted pack")
		return
	if cube.get_node("LeftShoe").find_children("*", "MeshInstance3D", true, false).is_empty():
		_fail("Shoe mesh missing")
		return
	if not player.find_children("TravellerModel", "Node3D", true, false).is_empty() or not player.find_children("SelectedSkin", "Node3D", true, false).is_empty():
		_fail("Humanoid is still present")
		return
	var environments := root.find_children("NightEnvironment", "WorldEnvironment", true, false)
	if environments.size() != 1 or not environments[0].environment.glow_enabled or environments[0].environment.glow_bloom <= 0.0:
		_fail("Bloom is not enabled")
		return
	var overlays := root.find_children("TouchOverlay", "Control", true, false)
	if overlays.size() != 1 or overlays[0].size.x < 400:
		_fail("HUD missing")
		return
	var maps := root.find_children("MiniMap", "Control", true, false)
	if maps.size() != 1 or maps[0].player != player:
		_fail("Minimap not tracking cube player")
		return
	var view_size := root.get_visible_rect().size
	var tap := InputEventScreenTouch.new()
	tap.index = 44
	tap.position = player.attack_button_center(view_size)
	tap.pressed = true
	root.push_input(tap, true)
	if player.get("_shot_timer") <= 0.0:
		_fail("Attack button did not start shooting")
		return
	var duplicate := InputEventMouseButton.new()
	duplicate.device = InputEvent.DEVICE_ID_EMULATION
	duplicate.position = tap.position
	duplicate.button_index = MOUSE_BUTTON_LEFT
	duplicate.pressed = true
	root.push_input(duplicate, true)
	for i in range(26):
		await physics_frame
	var projectiles := root.find_children("MagicProjectile", "Node3D", true, false)
	if projectiles.size() != 1 or projectiles[0].global_position.distance_to(cube.muzzle_position()) > 3.0:
		_fail("Attack must shoot once from the cube")
		return
	tap.pressed = false
	root.push_input(tap, true)
	for i in range(75):
		await physics_frame
	# The old separate fire-button location should no longer start a cast.
	tap.position = player.magic_button_center(view_size)
	tap.pressed = true
	root.push_input(tap, true)
	if player.get("_shot_timer") > 0.0:
		_fail("Removed fire button still shoots")
		return
	tap.pressed = false
	root.push_input(tap, true)
	for i in range(5):
		await physics_frame
	# Each existing selectable preset still launches from the cube.
	for skill in range(player.skill_count()):
		player.select_skill(skill)
		player.request_shot()
		if player.get("_shot_timer") <= 0.0:
			_fail("Cannot start skill %d" % skill)
			return
		for i in range(26):
			await physics_frame
		if root.find_children("MagicProjectile", "Node3D", true, false).is_empty():
			_fail("Skill did not spawn projectile: %d" % skill)
			return
		if skill >= 2 and root.find_children("EffekseerSkill", "Node3D", true, false).is_empty():
			_fail("Effekseer skill missing: %d" % skill)
			return
		for i in range(80):
			await physics_frame
	player.select_skill(0)
	var start: Vector3 = player.global_position
	var shoe: Node3D = cube.get_node("LeftShoe")
	player.set_move_input(Vector2(0, -1))
	for i in range(15):
		await physics_frame
	var shoe_before := shoe.position
	for i in range(15):
		await physics_frame
	if player.global_position.distance_to(start) < 0.2 or shoe.position.distance_to(shoe_before) < 0.01:
		_fail("Cube or shoes did not move")
		return
	player.set_move_input(Vector2.ZERO)
	for i in range(40):
		await physics_frame
	var before_y: float = player.global_position.y
	player.request_jump()
	for i in range(12):
		await physics_frame
	if player.global_position.y < before_y + 0.05:
		_fail("Cube player did not jump")
		return
	print("CONTENT_SMOKE_OK cube=true shoes=true attack=true skills=true bloom=true")
	game.queue_free()
	await process_frame
	quit(0)

func _fail(message: String) -> void:
	printerr("CONTENT_SMOKE_FAILED: " + message)
	quit(1)
