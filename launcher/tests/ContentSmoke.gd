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
		await process_frame
		if not player._held_spear.visible or player._held_spear.global_position.distance_to(player._fireball_hand_position()) > 0.15:
			_fail("Spear is not held at the animated hand")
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
		if skill == 1 and shots[0].find_child("BinbunFireVisual", true, false) == null:
			_fail("Binbun visual missing")
			return
		if skill >= 2 and root.find_children(player.skill_name(skill) + "Emitter", "EffekseerEmitter3D", true, false).is_empty():
			_fail("Effekseer visual missing for skill %d" % skill)
			return
		for shot in shots:
			shot.queue_free()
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
	for shot in root.find_children("MagicProjectile", "Node3D", true, false):
		shot.queue_free()
	for i in range(90):
		await physics_frame
	player.select_skill(0)
	var throw_start: Vector3 = player.global_position
	player.request_shot()
	for i in range(80):
		await physics_frame
	var long_shots := root.find_children("MagicProjectile", "Node3D", true, false)
	if long_shots.size() != 1 or long_shots[0].global_position.distance_to(throw_start) < 30.0:
		_fail("Spear did not travel at least 30 metres")
		return
	for shot in long_shots:
		shot.queue_free()
	for i in range(50):
		await physics_frame
	var target := Target.new()
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3, 4, 0.2)
	shape_node.shape = shape
	target.add_child(shape_node)
	player.get_parent().add_child(target)
	target.global_position = player.global_position + Vector3(0, 1.3, -30)
	player.request_shot()
	for i in range(110):
		await physics_frame
	if target.hits != 1:
		_fail("Spear sweep did not hit distant target exactly once")
		return
	target.queue_free()
	print("CONTENT_SMOKE_OK character=true skins=true spear=true skills=true moving=true range=true collision=true")
	game.queue_free()
	await process_frame
	quit(0)

func _fail(message: String) -> void:
	printerr("CONTENT_SMOKE_FAILED: " + message)
	quit(1)
