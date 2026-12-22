extends SceneTree
class TestTarget extends StaticBody3D:
	var hit_count := 0
	var damage_received := 0.0
	var received_source: Object
	func receive_fireball_hit(damage: float, source: Object, _point: Vector3, _direction: Vector3) -> void:
		hit_count += 1
		damage_received += damage
		received_source = source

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
	root.set_meta("arena_test_mode", true)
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
	if cube.get_node_or_null("LeftShoe") != null or cube.get_node_or_null("RightShoe") != null:
		_fail("Shoes should no longer be present")
		return
	var wind: Node3D = cube.get_node_or_null("HoverWind")
	if wind == null or wind.get_child_count() != 3:
		_fail("Three continuous wind rings missing")
		return
	var radii: Array[float] = []
	for ring in wind.get_children():
		if not ring is MeshInstance3D or ring.mesh == null or not ring.material_override is ShaderMaterial:
			_fail("Invalid hover wind ring")
			return
		var shader := ring.material_override.shader as Shader
		if shader == null or not shader.code.contains("smooth_noise"):
			_fail("Wind ring dissolve shader missing from mounted pack")
			return
		radii.append(ring.scale.x)
	if absf(radii[0] - radii[1]) < 0.005 and absf(radii[1] - radii[2]) < 0.005:
		_fail("Wind rings are not staggered")
		return
	if absf(cube.get_node("CubeModel").position.y - wind.position.y - 0.72) > 0.01:
		_fail("Wind is not below the cube")
		return
	var first_radius: float = wind.get_child(0).scale.x
	for i in range(12):
		await physics_frame
	if absf(wind.get_child(0).scale.x - first_radius) < 0.005:
		_fail("Wind rings are not expanding")
		return
	# Sample one full ring lifecycle deterministically, including wrap/fade.
	var saved_clock: float = cube.clock
	cube.clock = 0.0
	cube._update_wind()
	var r0: float = wind.get_child(0).scale.x
	var a0: float = wind.get_child(0).material_override.get_shader_parameter("opacity")
	cube.clock = 0.675
	cube._update_wind()
	var r1: float = wind.get_child(0).scale.x
	var a1: float = wind.get_child(0).material_override.get_shader_parameter("opacity")
	cube.clock = 1.35
	cube._update_wind()
	var r2: float = wind.get_child(0).scale.x
	cube.clock = 2.699
	cube._update_wind()
	var end_alpha: float = wind.get_child(0).material_override.get_shader_parameter("opacity")
	if a0 > 0.001 or a1 < 0.1 or end_alpha > 0.001 or r1 <= r0 or r2 <= r1 or (r1 - r0) <= (r2 - r1):
		_fail("Wind ring does not ease out and fade at the cycle boundaries")
		return
	cube.clock = saved_clock
	cube._update_wind()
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
	var arena = player.get_parent().get_node_or_null("ArenaDirector")
	if arena == null or arena.state != "test_paused":
		_fail("Arena director missing or test isolation failed")
		return
	if player.get_parent().get_node_or_null("RuinedArena") == null:
		_fail("Ruined arena missing")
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
	if cube.get_node_or_null("FireChargeGlints") == null or player.get_node("MagicChargeAudio").stream == null:
		_fail("Classic fire anticipation visual or charge sound missing")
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
		var bursts := root.find_children("MagicReleaseSparks", "Node3D", true, false)
		if bursts.is_empty() or bursts.back().get_child_count() == 0:
			_fail("Skill release sparks missing: %d" % skill)
			return
		var spark := bursts.back().get_child(0) as MeshInstance3D
		var expected: Color = player.SKILL_TINTS[skill]
		if spark == null or spark.material_override.albedo_color != expected or player.get_node("MagicReleaseAudio").stream == null:
			_fail("Skill release color or audio missing: %d" % skill)
			return
		if skill == 1 and root.find_children("BinbunFireVisual", "Node3D", true, false).is_empty():
			_fail("Binbun visual missing")
			return
		if skill >= 2:
			var effect_name: String = player.skill_name(skill)
			var emitters := root.find_children(effect_name + "Emitter", "EffekseerEmitter3D", true, false)
			if emitters.size() != 1 or emitters[0].get("effect") == null or not emitters[0].call("is_playing"):
				_fail("Original Effekseer emitter missing: " + effect_name)
				return
			var effect: Resource = emitters[0].get("effect")
			var references: Dictionary = effect.get("subresources")
			for key in references:
				if references[key] == null:
					_fail("Effect resource missing: " + str(key))
					return
		for i in range(80):
			await physics_frame
	player.select_skill(0)
	var target := TestTarget.new()
	player.get_parent().add_child(target)
	target.global_position = player.global_position + Vector3(0, 1.0, -4.0)
	var target_shape := CollisionShape3D.new()
	var target_box := BoxShape3D.new()
	target_box.size = Vector3(4.0, 4.0, 0.2)
	target_shape.shape = target_box
	target.add_child(target_shape)
	await physics_frame
	player.request_shot()
	var saw_flash := false
	var saw_impact_audio := false
	for i in range(90):
		await physics_frame
		var contacts := root.find_children("FireContactImpact", "Node3D", true, false)
		if not contacts.is_empty():
			if contacts.back().find_child("ToonImpactFlash", true, false) != null:
				saw_flash = true
			var audio := contacts.back().find_child("FireImpactAudio", true, false) as AudioStreamPlayer3D
			if audio != null and audio.stream != null:
				saw_impact_audio = true
	if not saw_flash or not saw_impact_audio:
		_fail("Classic fire contact flash or impact audio missing")
		return
	if target.hit_count != 1 or absf(target.damage_received - 10.0) > 0.01 or target.received_source != player:
		_fail("Fireball hit count, damage or source was incorrect")
		return
	target.queue_free()
	var start: Vector3 = player.global_position
	player.set_move_input(Vector2(0, -1))
	for i in range(15):
		await physics_frame
	for i in range(15):
		await physics_frame
	if player.global_position.distance_to(start) < 0.2 or absf(Vector2(wind.global_position.x - player.global_position.x, wind.global_position.z - player.global_position.z).length() - Vector2(0.9, 0.35).length()) > 0.05:
		_fail("Cube or wind did not follow movement")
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
	# Exercise real arena progression, telegraphs, damage and restart.
	arena.start_run()
	for i in range(30):
		await physics_frame
	arena._spawn_next_wave()
	await physics_frame
	var enemies := get_nodes_in_group("arena_enemies")
	if arena.wave != 1 or enemies.size() != 3:
		_fail("Wave one did not create three enemies")
		return
	# A real player projectile must damage a target using auto-aim.
	var first = enemies[0]
	first.global_position = player.global_position + Vector3(0, 0, -3.5)
	player.request_shot()
	for i in range(35):
		await physics_frame
	if not is_instance_valid(first) or first.hp >= first.max_hp:
		_fail("Auto-aimed projectile did not damage an arena enemy")
		return
	# Let one warning expire with the player inside; damage is applied once.
	player._invulnerable = 0.0
	var before_hp: float = player.hp
	first.global_position = Vector3(player.global_position.x, 0.0, player.global_position.z)
	first.state = "warning"
	first.timer = 0.07
	first.marker.visible = true
	for i in range(8):
		await physics_frame
	if player.hp >= before_hp or first.state != "recovery":
		_fail("Telegraphed enemy attack did not damage player")
		return
	for enemy in get_nodes_in_group("arena_enemies"):
		enemy.receive_fireball_hit(1000.0, player, enemy.global_position, Vector3.FORWARD)
	if arena.state != "waiting" or arena.remaining != 0:
		_fail("Wave one did not complete")
		return
	arena._spawn_next_wave()
	if arena.wave != 2 or get_nodes_in_group("arena_enemies").size() != 4:
		_fail("Wave two did not create four enemies")
		return
	for enemy in get_nodes_in_group("arena_enemies"):
		enemy.receive_fireball_hit(1000.0, player, enemy.global_position, Vector3.FORWARD)
	arena._spawn_next_wave()
	var boss = arena.boss
	if arena.wave != 3 or not is_instance_valid(boss) or not boss.is_boss or boss.hp != boss.max_hp:
		_fail("Boss wave missing")
		return
	boss.global_position = Vector3(player.global_position.x, 0, player.global_position.z)
	boss.state = "approach"
	await physics_frame
	await physics_frame
	if boss.state != "warning" or not boss.marker.visible:
		_fail("Boss attack has no readable warning")
		return
	boss.receive_fireball_hit(1000.0, player, boss.global_position, Vector3.FORWARD)
	if arena.state != "victory":
		_fail("Defeating boss did not win")
		return
	await process_frame
	await process_frame
	var retry := overlays[0].get_node_or_null("RetryButton") as Button
	if retry == null or not retry.visible:
		_fail("Victory retry button missing")
		return
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = retry.global_position + retry.size * 0.5
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)
	await process_frame
	if arena.state != "waiting" or arena.wave != 0 or player.hp != player.max_hp:
		_fail("Clicking retry did not reset the arena")
		return
	player._invulnerable = 0.0
	player.receive_arena_damage(999.0)
	await physics_frame
	await physics_frame
	if arena.state != "defeat":
		_fail("Player defeat was not detected")
		return
	retry.pressed.emit()
	if arena.state != "waiting" or player.hp != player.max_hp:
		_fail("Defeat retry failed")
		return
	game.queue_free()
	await process_frame
	root.remove_meta("arena_test_mode")
	game = scene.instantiate()
	root.add_child(game)
	for i in range(20):
		await physics_frame
	player = root.find_child("Player", true, false)
	var exploration = player.get_parent().get_node_or_null("Exploration")
	var lpc = player.get_node_or_null("LPCVisual")
	if exploration == null or lpc == null or lpc.textures.size() != 4 or get_nodes_in_group("arena_enemies").size() != 4:
		_fail("Exploration zone, LPC sheets, or scattered enemies missing")
		return
	for direction in [Vector3.FORWARD, Vector3.LEFT, Vector3.BACK, Vector3.RIGHT]:
		lpc.update_visual(direction, true, 0.0, 0.1)
		var expected: int = [Vector3.FORWARD, Vector3.LEFT, Vector3.BACK, Vector3.RIGHT].find(direction)
		if lpc.facing != expected:
			_fail("LPC facing direction is incorrect")
			return
	lpc.update_visual(Vector3.ZERO, false, 0.8, 0.1)
	if lpc.animation != "slash":
		_fail("Slash animation missing")
		return
	lpc.update_visual(Vector3.ZERO, false, 0.4, 0.1)
	if lpc.animation != "spellcast":
		_fail("Spellcast animation missing")
		return
	player._invulnerable = 0.0
	player.receive_arena_damage(20.0)
	lpc.update_visual(Vector3.ZERO, false, 0.0, 0.01)
	if lpc.animation != "hurt":
		_fail("Hurt animation missing")
		return
	player.global_position = exploration.FIRE + Vector3(1.2, 0.05, 0)
	await process_frame
	await process_frame
	var interact := root.find_child("InteractButton", true, false) as Button
	if interact == null or not interact.visible:
		_fail("Bonfire interaction button missing")
		return
	var fire_click := InputEventMouseButton.new()
	fire_click.button_index = MOUSE_BUTTON_LEFT
	fire_click.position = interact.global_position + interact.size * 0.5
	fire_click.pressed = true
	root.push_input(fire_click, true)
	fire_click.pressed = false
	root.push_input(fire_click, true)
	await process_frame
	if not exploration.lit or player.hp != player.max_hp:
		_fail("Bonfire did not light and heal")
		return
	player._invulnerable = 0.0
	player.receive_arena_damage(999.0)
	for i in range(80):
		await physics_frame
	if player.hp != player.max_hp or player.global_position.distance_to(exploration.respawn) > 0.6:
		_fail("Bonfire respawn failed")
		return
	print("CONTENT_SMOKE_OK companion=true skills=true lpc=true exploration=true bonfire=true respawn=true")
	game.queue_free()
	await process_frame
	quit(0)

func _fail(message: String) -> void:
	printerr("CONTENT_SMOKE_FAILED: " + message)
	quit(1)
