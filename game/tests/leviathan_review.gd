extends SceneTree
## Leviathan: the body from the supplied FBX, her clips, her anchor, her portrait
## on the HUD banner, and the whole combat suite on her - then back to Zhao.
## godot --path game --fixed-fps 60 --script res://tests/leviathan_review.gd -- OUTDIR
var _out := ""
var _camera: Camera3D
var _failed := false
var _player
var _world: Node3D
var _overlay
var _scene: Node


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	print(("CHECK ok " if ok else "CHECK FAILED ") + label)
	_failed = _failed or not ok


func _step(count := 1) -> void:
	for i in count:
		await physics_frame


# Frames her whole body, anchor and all, from her front right.
func _frame_camera() -> void:
	if _camera == null or _player == null:
		return
	_camera.global_position = _player.global_position + Vector3(2.5, 1.9, -4.0)
	_camera.look_at(_player.global_position + Vector3(0.0, 1.05, 0.0), Vector3.UP)


func _shot(name: String) -> void:
	if _out.is_empty():
		return
	if _camera != null:
		_frame_camera()
		_camera.make_current()
		await _step(2)
		_frame_camera()
		_camera.make_current()
	await RenderingServer.frame_post_draw
	var live := root.get_viewport().get_camera_3d()
	var skel: Skeleton3D = _player._zhao.skeleton
	var head: Vector3 = skel.global_transform * skel.get_bone_global_pose(skel.find_bone("Bip001 Head")).origin
	var chain: Node3D = _player._zhao
	print("SHOT %s camera=%s player=%s head=%s skel=%s vis=%s self=%s model=%s" % [name, (live.name if live != null else "none"), _player.global_position, head, skel.global_position, _player._visual.global_position, chain.global_position, (chain.get_node("LeviathanModel") as Node3D).global_position])
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))


func _touch(at: Vector2, down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = 2
	touch.position = at
	touch.pressed = down
	root.push_input(touch, true)


# Waits for her to finish whatever clip she is on, without eating another wait's budget.
func _settle(body) -> void:
	var waited := 0
	while (body._native_action or _player._sword_time > 0.0 or _player._shot_timer > 0.0) and waited < 400:
		await _step(1)
		waited += 1
	await _step(4)


# Walks or runs her for a stretch of time and reports what her body did against
# what her own clip says her feet do. A slip near zero means no sliding.
func _travel(stick: Vector2, frames: int, warmup := 24) -> Dictionary:
	var last: Vector3 = _player.global_position
	var distance := 0.0
	for i in frames + warmup:
		_player.set_move_input(stick)
		await _step(1)
		var now: Vector3 = _player.global_position
		if i >= warmup:
			distance += Vector2(now.x - last.x, now.z - last.z).length()
		last = now
	var clip: String = _player._zhao.playing_clip()
	var stride: float = float(_player._zhao._gait.get(clip, [0.0])[0])
	var pace: float = _player._zhao.native_animator.speed_scale
	var seconds: float = frames / 60.0
	var body_speed := distance / maxf(seconds, 0.001)
	var expected := stride * pace
	return {"clip": clip, "body": body_speed, "stride": stride, "pace": pace, "expected": expected, "slip": absf(body_speed - expected) / maxf(expected, 0.001), "moved": distance}


# Watches the anchor for a stretch of frames: how far its grip ever strays from
# her right hand, how low its tip ever goes, and whether it ever disappears.
func _anchor_watch(frames: int) -> Dictionary:
	var hand := int(-1)
	if _player._zhao.skeleton != null:
		hand = _player._zhao.skeleton.find_bone("Bip001 R Hand")
	var grip_off := 0.0
	var lowest := 1e9
	var hidden := 0
	var ground: float = _player.global_position.y
	for i in frames:
		await _step(1)
		var body = _player._zhao
		if body.anchor_mesh == null:
			hidden += 1
			continue
		if not body.anchor_mesh.visible:
			hidden += 1
		var grip: Vector3 = body.sword_grip_position()
		if hand >= 0:
			var palm: Vector3 = body.skeleton.global_transform * body.skeleton.get_bone_global_pose(hand).origin
			grip_off = maxf(grip_off, grip.distance_to(palm))
		lowest = minf(lowest, body.sword_tip_position().y - ground)
	return {"grip": grip_off, "low": lowest, "hidden": hidden}


func _hud(on: bool) -> void:
	var hud := _scene.get_node_or_null("HUD")
	if hud != null:
		hud.visible = on


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_out = args[0]
	_scene = (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	preload("res://tests/stage.gd").open_ground(_scene)
	await _step(80)
	_player = _scene.find_child("Player", true, false)
	_world = _player.get_parent()
	_overlay = _scene.find_child("TouchOverlay", true, false)
	var view: Vector2 = root.get_visible_rect().size
	var zhao_before: String = str(_player.portrait_path())
	await _step(20)
	# ---------------------------------------------------------------- the switch --
	var switched: bool = _player.set_character("leviathan")
	await _step(30)
	_check(switched and _player.character_id == "leviathan", "she can be switched to at once")
	var body = _player._zhao
	var start_position: Vector3 = _player.global_position
	_check(body != null and String(body.name) == "LeviathanVisual", "her own body is standing there")
	if body == null:
		print("LEVIATHAN_REVIEW_FAILED")
		quit(1)
		return
	var skeleton: Skeleton3D = body.skeleton
	_check(skeleton != null and skeleton.get_bone_count() == 63, "the FBX skeleton came in with its 63 bones (%d)" % (skeleton.get_bone_count() if skeleton != null else -1))
	_check(skeleton != null and skeleton.find_bone("Bip001 Pelvis") >= 0 and skeleton.find_bone("d_102701_Bone002") >= 0, "both the body bones and her own dynamic bones are there")
	_check(body._clips.size() >= 60, "the authored clips are in memory (%d)" % body._clips.size())
	_check(not body.playing_clip().is_empty(), "she is playing one of her own clips (%s)" % body.playing_clip())
	var parts := 0
	var drawn := 0
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		parts += 1
		if mesh.visible:
			drawn += 1
	_check(parts >= 3, "body, face, hair and the anchor are drawn (%d parts, %d visible)" % [parts, drawn])
	_check(body.weapon != null, "the giant anchor is in her hand")
	var reach: float = body.sword_tip_position().distance_to(body.sword_grip_position())
	_check(reach > 0.6, "the anchor has length (%.2f m)" % reach)
	# The banner follows her: her own portrait, and the medallion with it.
	_check(str(_player.portrait_path()) != zhao_before and str(_player.portrait_path()).ends_with("leviathan/portrait.png"), "the HUD portrait is hers")
	await _step(6)
	var face = _overlay.portrait_texture()
	_check(face != null and face.get_width() == 368, "her portrait texture was read (%s)" % (str(face.get_size()) if face != null else "none"))
	await _shot("31_hud_leviathan")
	# ------------------------------------------------------------- seen up close --
	_camera = Camera3D.new()
	_camera.fov = 42.0
	_camera.near = 0.05
	_world.add_child(_camera)
	_frame_camera()
	_camera.current = true
	_hud(false)
	await _step(30)
	await _shot("32_leviathan_berdiri")
	# ------------------------------------------------------------ moving feet ----
	var rest_watch := await _anchor_watch(30)
	_check(rest_watch.hidden == 0 and rest_watch.grip < 0.32 and rest_watch.low > -0.02, "standing: the anchor is in her hand and off the ground (grip %.2f m, tip %.2f m)" % [rest_watch.grip, rest_watch.low])
	var walk := await _travel(Vector2(0.0, -0.42), 78)
	print("GAIT walk clip=%s body=%.2f stride=%.2f pace=%.2f slip=%.1f%% moved=%.2f" % [walk.clip, walk.body, walk.stride, walk.pace, walk.slip * 100.0, walk.moved])
	await _shot("41_jalan")
	var walk_watch := await _anchor_watch(20)
	_check(walk.clip.contains("Walk") and walk.body > 0.4, "a half stick walks her (%s at %.2f m/s)" % [walk.clip, walk.body])
	_check(walk.slip < 0.16, "walking: her body matches her steps (%.1f%% slip)" % (walk.slip * 100.0))
	_check(walk_watch.hidden == 0 and walk_watch.grip < 0.32 and walk_watch.low > -0.02, "walking: the anchor stays in her hand (grip %.2f m, tip %.2f m)" % [walk_watch.grip, walk_watch.low])
	var run := await _travel(Vector2(0.0, -1.0), 96)
	print("GAIT run clip=%s body=%.2f stride=%.2f pace=%.2f slip=%.1f%% moved=%.2f cap=%.2f" % [run.clip, run.body, run.stride, run.pace, run.slip * 100.0, run.moved, float(_player._zhao.move_speed_cap())])
	await _shot("42_lari")
	var run_watch := await _anchor_watch(20)
	_check((run.clip.contains("Run") or run.clip.contains("Sprint")) and run.body > 1.6, "a full stick runs her (%s at %.2f m/s)" % [run.clip, run.body])
	_check(run.slip < 0.16, "running: her body matches her steps (%.1f%% slip)" % (run.slip * 100.0))
	_check(run_watch.hidden == 0 and run_watch.grip < 0.32 and run_watch.low > -0.02, "running: the anchor stays in her hand (grip %.2f m, tip %.2f m)" % [run_watch.grip, run_watch.low])
	_player.set_move_input(Vector2.ZERO)
	await _settle(body)
	# Back to the clean patch of ground she started on, so no stray enemy joins in.
	_player.global_position = start_position
	_player.velocity = Vector3.ZERO
	_player.health = _player.max_health
	await _step(20)
	# ------------------------------------------------------------- her combat -----
	var clips := {}
	for i in 3:
		_player.request_sword_attack()
		await _step(7)
		clips[body.playing_clip()] = true
		if i == 0:
			await _shot("43_serang")
		await _step(26)
	_check(clips.size() >= 2, "the combo steps through her own attack clips %s" % str(clips.keys()))
	_player.request_sword_attack()
	var fight_watch := await _anchor_watch(24)
	_check(fight_watch.hidden == 0 and fight_watch.grip < 0.32, "striking: the anchor never leaves her hand (grip %.2f m, tip %.2f m)" % [fight_watch.grip, fight_watch.low])
	# Effects: the ice of her blows is drawn where the anchor meets the air.
	var fx_before := 0
	for child in _world.find_children("*", "Node3D", true, false):
		if child.name.begins_with("SwordVfx") or child.name.begins_with("GroundMarks"):
			fx_before += 1
	_check(fx_before > 0, "the strike effects are in the world with her")
	await _settle(body)
	# Held ATK: the charge goes off by itself.
	_player.health = _player.max_health
	var charges_before: int = _player.charges
	_touch(_player.sword_button_center(view), true)
	var held := 0
	while _player.charges == charges_before and held < 150:
		await _step(1)
		held += 1
	_touch(_player.sword_button_center(view), false)
	await _step(30)
	print("CHARGE charges %d -> %d after %.2f s" % [charges_before, _player.charges, held / 60.0])
	_check(_player.charges > charges_before, "holding ATTACK charges her blow")
	await _settle(body)
	# SKILL throws her ice.
	_player.health = _player.max_health
	_player.energy = 1.0
	_player.select_skill(0)
	var shot: bool = _player.cast_skill(0)
	await _step(24)
	print("SKILL shot=%s timer=%.2f energy=%.2f clip=%s" % [shot, _player._shot_timer, _player.energy, body.playing_clip()])
	_check(shot and _player._shot_timer > 0.0, "SKILL leaves her hands")
	await _step(200)
	# ULT.
	_player.health = _player.max_health
	_player.energy = 1.0
	await _step(10)
	var ult: bool = _player.cast_skill(1)
	await _step(26)
	_check(ult and body.action_clip().contains("SwitchIn"), "ULT plays her switched-in clip (%s)" % body.action_clip())
	await _settle(body)
	_player.health = _player.max_health
	# Dodge, parry and counter run on the same bones.
	_player.request_evade()
	await _step(10)
	var dodged: String = body.action_clip()
	_check(dodged.begins_with("Evade"), "she dodges (%s)" % dodged)
	await _step(60)
	var guard: Node3D = _world.get_node_or_null("ComplexCorrupted")
	if guard != null:
		_player._open_counter(guard, 1.0)
		await _step(4)
		_check(_player.counter_share() > 0.5, "a counter window opens on her too")
	await _step(60)
	# ------------------------------------------------------ the character screen --
	_hud(true)
	_camera.current = false
	_player.health = _player.max_health
	await _settle(body)
	var wardrobe = _scene.find_child("Wardrobe", true, false)
	wardrobe.open_wardrobe()
	await _step(90)
	var rows: int = wardrobe._cards.get_child_count()
	_check(wardrobe._panel.visible and rows == 2, "the screen lists both characters (%d)" % rows)
	# Back to Zhao: the old body is untouched by all of this.
	wardrobe._wear("zhao")
	await _step(60)
	_check(_player.character_id == "zhao" and String(_player._zhao.name) == "ZhaoVisual", "and Zhao comes back")
	_check(str(_player.portrait_path()).ends_with("hud/portrait.webp"), "with her own portrait again")
	await _step(40)
	print("LEVIATHAN_REVIEW_FAILED" if _failed else "LEVIATHAN_REVIEW_OK")
	quit(1 if _failed else 0)
