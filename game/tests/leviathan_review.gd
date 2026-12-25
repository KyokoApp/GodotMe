extends SceneTree
## Leviathan: the body from the supplied FBX, her clips, her anchor, her portrait
## on the HUD banner, and the whole combat suite on her - then back to Zhao.
## godot --path game --fixed-fps 60 --script res://tests/leviathan_review.gd -- OUTDIR
var _out := ""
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


func _shot(name: String) -> void:
	if _out.is_empty():
		return
	await RenderingServer.frame_post_draw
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
	await _shot("30_hud_zhao")
	# ---------------------------------------------------------------- the switch --
	var switched: bool = _player.set_character("leviathan")
	await _step(30)
	_check(switched and _player.character_id == "leviathan", "she can be switched to at once")
	var body = _player._zhao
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
	print("PARTS children=%d all=%d node3d=%d meshes=%d" % [body.get_child_count(), body.find_children("*", "", true, false).size(), body.find_children("*", "Node3D", true, false).size(), body.find_children("*", "MeshInstance3D", true, false).size()])
	for child in body.get_children():
		print("PARTS top ", child.name, " class=", child.get_class(), " kids=", child.get_child_count())
	var parts := 0
	var drawn := 0
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		print("PARTS mesh ", mesh.name, " class=", mesh.get_class(), " visible=", mesh.visible, " parent=", mesh.get_parent().name)
		if mesh.mesh == null:
			continue
		parts += 1
		if mesh.visible:
			drawn += 1
		print("PARTS box ", mesh.mesh.get_aabb().size, " surfaces=", mesh.mesh.get_surface_count())
	print("PARTS anchor=", body.anchor_mesh, " weapon=", body.weapon)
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
	var camera := Camera3D.new()
	camera.fov = 34.0
	camera.near = 0.05
	_player.add_child(camera)
	camera.global_position = _player.global_position + Vector3(1.35, 1.15, -1.95)
	camera.look_at(_player.global_position + Vector3(0.0, 0.85, 0.0), Vector3.UP)
	camera.current = true
	_hud(false)
	await _step(30)
	await _shot("32_leviathan_berdiri")
	# ------------------------------------------------------------- her combat -----
	var clips := {}
	for i in 3:
		_player.request_sword_attack()
		await _step(7)
		clips[body.playing_clip()] = true
		await _shot("33_leviathan_serang_%d" % (i + 1))
		await _step(26)
	_check(clips.size() >= 2, "the combo steps through her own attack clips %s" % str(clips.keys()))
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
	await _shot("34_leviathan_charge")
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
	await _shot("35_leviathan_skill")
	print("SKILL shot=%s timer=%.2f energy=%.2f clip=%s" % [shot, _player._shot_timer, _player.energy, body.playing_clip()])
	_check(shot and _player._shot_timer > 0.0, "SKILL leaves her hands")
	await _step(200)
	# ULT.
	_player.health = _player.max_health
	_player.energy = 1.0
	await _step(10)
	var ult: bool = _player.cast_skill(1)
	await _step(26)
	await _shot("36_leviathan_ult")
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
	camera.current = false
	var wardrobe = _scene.find_child("Wardrobe", true, false)
	wardrobe.open_wardrobe()
	await _step(90)
	await _shot("37_pilih_karakter")
	var rows: int = wardrobe._cards.get_child_count()
	_check(wardrobe._panel.visible and rows == 2, "the screen lists both characters (%d)" % rows)
	# Back to Zhao: the old body is untouched by all of this.
	wardrobe._wear("zhao")
	await _step(60)
	_check(_player.character_id == "zhao" and String(_player._zhao.name) == "ZhaoVisual", "and Zhao comes back")
	_check(str(_player.portrait_path()).ends_with("hud/portrait.webp"), "with her own portrait again")
	await _shot("38_kembali_ke_zhao")
	await _step(40)
	print("LEVIATHAN_REVIEW_FAILED" if _failed else "LEVIATHAN_REVIEW_OK")
	quit(1 if _failed else 0)
