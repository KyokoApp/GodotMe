extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		_fail("Missing package directory")
		return
	for name in ["core", "characters", "enemies", "world", "ui", "audio"]:
		if not ProjectSettings.load_resource_pack(String(args[0]).path_join("%s_100.pck" % name)):
			_fail("Cannot mount " + name)
			return
	var scene := load("res://game/Main.tscn") as PackedScene
	if scene == null:
		_fail("Missing main scene")
		return
	var game := scene.instantiate()
	root.add_child(game)
	for i in range(90):
		await physics_frame
	var player = root.find_child("Player", true, false)
	if player == null or player.find_child("TravellerModel", true, false) == null or player.get_node_or_null("CubePet") != null:
		_fail("3D character missing or cube remains")
		return
	if player._animation == null or not player._animation.has_animation("OverhandThrow") or player._source_skeleton.find_bone("hand_r") < 0:
		_fail("Throw clip or right hand rig missing")
		return
	if root.find_child("Wardrobe", true, false) == null or root.find_child("TouchOverlay", true, false) == null or root.find_child("MiniMap", true, false) == null:
		_fail("Original HUD, character screen or minimap missing")
		return
	for skin in ["male", "female", "mannequin"]:
		if not player.set_skin(skin, false):
			_fail("Cannot select skin " + skin)
			return
		await process_frame
	# Every existing skill launches once, using the real hand and throw animation.
	for skill in range(player.skill_count()):
		player.select_skill(skill)
		player.request_shot()
		for frame in range(3):
			await physics_frame
		if player._shot_timer <= 0.0 or player._active_animation != "OverhandThrow":
			_fail("Overhand throw did not start for skill %d (timer=%s anim=%s ground=%s moving=%s)" % [skill, player._shot_timer, player._active_animation, player.is_on_floor(), player._moving_throw])
			return
		for i in range(26):
			await physics_frame
		var shots := root.find_children("MagicProjectile", "Node3D", true, false)
		if shots.size() != 1 or not player._spell_fired:
			_fail("Skill %d did not launch exactly one projectile" % skill)
			return
		if skill == 1 and shots[0].find_child("BinbunFireVisual", true, false) == null:
			_fail("Binbun visual missing")
			return
		if skill >= 2 and root.find_children(player.skill_name(skill) + "Emitter", "EffekseerEmitter3D", true, false).is_empty():
			_fail("Effekseer visual missing for skill %d" % skill)
			return
		for i in range(75):
			await physics_frame
	# Moving throw retains locomotion and activates the upper-body overlay.
	player.set_move_input(Vector2(0, -1))
	for i in range(15):
		await physics_frame
	var before: Vector3 = player.global_position
	player.request_shot()
	for i in range(25):
		await physics_frame
	if not player._moving_throw or player._active_animation not in ["Walk_Loop", "Jog_Fwd_Loop"] or player.global_position.distance_to(before) < 0.2:
		_fail("Moving throw stopped locomotion")
		return
	player.set_move_input(Vector2.ZERO)
	print("CONTENT_SMOKE_OK character=true no_cube=true ui=true skins=true throw=true skills=true moving=true")
	game.queue_free()
	await process_frame
	quit(0)

func _fail(message: String) -> void:
	printerr("CONTENT_SMOKE_FAILED: " + message)
	quit(1)
