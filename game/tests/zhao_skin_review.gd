extends SceneTree
## Zhao Dust Bunny skin review: same-pose side-by-side proof against the
## supplied no-background reference, plus clean day/night sheets and in-game
## readability shots. Maid is gone, so this harness only poses Zhao.
##
## godot --path game --rendering-method gl_compatibility --audio-driver Dummy \
##   --fixed-fps 60 --resolution 1280x720 \
##   --script res://tests/zhao_skin_review.gd -- OUTDIR

var _player: CharacterBody3D
var _world: Node3D
var _weather: Node
var _cam: Camera3D
var _sun: DirectionalLight3D
var _moon: DirectionalLight3D
var _bg_env: Environment
var _day_energy := 1.15
var _out := ""
var _hidden: Array = []
var _failed := false

const POSE_CLIPS := {"idle": "Idle_Loop", "walk": "Walk_Loop", "run": "Run_Loop", "attack": "Attack_Normal_01"}
const POSE_PHASE := {"idle": 0.0, "walk": 0.30, "run": 0.30, "attack": 0.40}


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	print(("CHECK ok " if ok else "CHECK FAILED ") + label)
	_failed = _failed or not ok


func _step(count := 1) -> void:
	for i in count:
		await physics_frame


func _shot(label: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.is_empty():
		printerr("ZHAO_SKIN: empty image ", label)
		_failed = true
		return
	var err := image.save_jpg(_out.path_join(label + ".jpg"), 0.96)
	if err != OK:
		printerr("ZHAO_SKIN: save failed ", label, " ", err)
		_failed = true
		return
	print("ZHAO_SKIN_SHOT ", label)


func _animator_of(visual: Node) -> AnimationPlayer:
	for prop in visual.get_property_list():
		var pname: String = prop.get("name", "")
		if pname == "native_animator":
			return visual.get("native_animator") as AnimationPlayer
		if pname == "animator":
			return visual.get("animator") as AnimationPlayer
	return null


func _freeze(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	node.set_process(false)
	node.set_physics_process(false)


func _set_pose(visual: Node, clip: String, phase: float) -> void:
	visual.play_original(clip, true)
	_freeze(visual)
	var anim := _animator_of(visual)
	if anim == null:
		return
	if anim.current_animation != clip:
		print("ZHAO_SKIN note: clip unavailable ", clip, " showing ", anim.current_animation)
	var len := anim.current_animation_length
	if len <= 0.0:
		return
	anim.seek(phase * len, true)


## Frame her from the rig, not from a mesh AABB: a skinned MeshInstance3D still
## reports its bind-pose box, which sat far away from the posed body and threw
## the camera out of the frame. Head, ear tips and feet give the real extent.
func _body_span(visual: Node3D) -> Dictionary:
	var skel: Skeleton3D = visual.get("skeleton") as Skeleton3D
	if skel == null:
		return {}
	var top := -INF
	var bottom := INF
	for cand: Array in [
		["Bip001 Head", "Ctr_L_Ear_02", "Ctr_R_Ear_02", "Ctr_L_Ear_01", "Ctr_R_Ear_01"],
		["Bip001 L Foot", "Bip001 R Foot", "Skn_L_Toe0", "Skn_R_Toe0", "Skn_L_Foot_02", "Skn_R_Foot_02"],
	]:
		for bone_name: String in cand:
			var index := skel.find_bone(bone_name)
			if index < 0:
				continue
			var y: float = (skel.global_transform * skel.get_bone_global_pose(index).origin).y
			if cand[0].ends_with("Head") or cand[0].contains("Ear"):
				top = maxf(top, y)
			else:
				bottom = minf(bottom, y)
	if not is_finite(top) or not is_finite(bottom) or bottom >= top:
		return {}
	return {"top": top, "bottom": bottom}


## Place the review camera so the whole body, ears included, fills the frame the
## way the reference art is cropped.
func _fit(dir: Vector3, visual: Node3D, margin := 1.06) -> void:
	var span := _body_span(visual)
	if span.is_empty():
		_camera_front(dir, 0.95)
		return
	var center_y: float = (span["top"] + span["bottom"]) * 0.5
	var height: float = (span["top"] - span["bottom"]) * 1.12
	var dist: float = height * 0.5 * margin / tan(deg_to_rad(_cam.fov * 0.5))
	var aim := _player.global_position + Vector3(0.0, center_y - _player.global_position.y, 0.0)
	_cam.global_position = aim + dir.normalized() * maxf(dist, 0.4)
	_cam.look_at(aim, Vector3.UP)
	print("FIT top=%.2f bottom=%.2f aim=%.2f dist=%.2f" % [span["top"], span["bottom"], center_y, dist])


func _camera_front(offset: Vector3, aim_y := 0.85) -> void:
	_cam.global_position = _player.global_position + offset + Vector3(0.0, aim_y, 0.0)
	_cam.look_at(_player.global_position + Vector3(0.0, aim_y, 0.0), Vector3.UP)


func _hide_world_meshes() -> void:
	for node in _world.get_children():
		if node == _player:
			continue
		if node is Node:
			_hide_meshes_recursive(node)


func _hide_meshes_recursive(node: Node) -> void:
	for child in node.get_children():
		_hide_meshes_recursive(child)
	# Rails, grass and litter are MultiMeshInstances and decals are Decals, so
	# mesh-only hiding left a dotted fence line across the clean sheet.
	var drawable := node is GeometryInstance3D or node is MultiMeshInstance3D \
		or node is Decal or node is SpriteBase3D or node is Label3D
	if drawable:
		if not node.is_visible_in_tree():
			return
		(node as VisualInstance3D).visible = false
		_hidden.append(node)


func _restore_hidden() -> void:
	for node in _hidden:
		if is_instance_valid(node):
			node.visible = true
	_hidden.clear()


## Kept as a hook. Zhao deliberately stays on render layer 1: Light3D only
## illuminates the layers in its own cull mask, so moving her to a private layer
## left her lit by ambient alone and no key-light change could reach her. The
## clean sheets rely on _hide_world_meshes() plus compare.py's tight crop.
func _isolate_on() -> void:
	pass


func _isolate_off() -> void:
	pass


## Measure Zhao's own pixels in the last drawn frame, ignoring the green plate.
## "white" is the share of near-white, low-saturation pixels, which is exactly the
## quantity the supplied no-background art is made of (43.2% of its body).
func _fg_stats() -> Dictionary:
	var image := root.get_texture().get_image()
	var total := 0
	var white := 0
	var sum := 0
	for y in range(0, image.get_height(), 2):
		for x in range(0, image.get_width(), 2):
			var col := image.get_pixel(x, y)
			var r := int(col.r * 255.0)
			var g := int(col.g * 255.0)
			var b := int(col.b * 255.0)
			if g > 25 and g >= r and g >= b and g - maxi(r, b) > 15:
				continue
			var hi := maxi(r, maxi(g, b))
			var lo := mini(r, mini(g, b))
			total += 1
			sum += hi
			if hi >= 205 and (hi - lo) * 6 < hi:
				white += 1
	if total == 0:
		return {"mean": 0.0, "white": 0.0, "count": 0}
	return {"mean": float(sum) / float(total), "white": float(white) / float(total), "count": total}


## Tune the studio key light until the lit fur covers the same share of the
## frame as the reference art, so the sheet compares the skin and not the camera
## exposure. Both too dark (grey cream) and too hot (blown white) fail it.
func _calibrate_key(visual: Node3D, target_white := 0.432) -> void:
	if _sun == null:
		return
	for pass_n in 6:
		_fit(Vector3(0.0, 0.0, 1.0), visual, 1.02)
		await _step(3)
		var stats := _fg_stats()
		print("CALIB pass=%d energy=%.2f mean=%.1f white=%.3f fg=%d" % [pass_n, _sun.light_energy, stats["mean"], stats["white"], stats["count"]])
		if float(stats["count"]) <= 0.0 or float(stats["white"]) <= 0.0:
			return
		if stats["white"] > target_white * 1.12:
			_sun.light_energy = maxf(_sun.light_energy * 0.86, 0.05)
		elif stats["white"] < target_white * 0.88:
			_sun.light_energy = minf(_sun.light_energy * 1.16, 14.0)
		else:
			break

func _set_lighting(day: bool) -> void:
	if _sun == null:
		return
	if _weather != null:
		_weather.set_process(false)
	_sun.look_at_from_position(_player.global_position + Vector3(0.0, 4.0, 3.2), _player.global_position)
	_sun.shadow_enabled = false
	if _moon != null:
		_moon.light_energy = 0.0
	if day:
		# The day key is not a guess any more: _calibrate_key() tunes it to the
		# reference art's own brightness before the first shot is saved.
		_sun.light_energy = _day_energy
		_sun.light_color = Color(1.0, 0.97, 0.92)
		_bg_env.ambient_light_energy = 0.35
	else:
		_sun.light_energy = _day_energy * 0.32
		_sun.light_color = Color(0.70, 0.76, 0.95)
		_bg_env.ambient_light_energy = 0.22


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else ""
	DirAccess.make_dir_recursive_absolute(_out)
	var scene := (load("res://game/Main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _step(90)
	_player = scene.find_child("Player", true, false)
	if _player == null:
		printerr("ZHAO_SKIN: Player missing")
		quit(1)
		return
	_world = _player.get_parent()
	_weather = get_first_node_in_group("weather")
	# Independent camera: the player's SpringArm rewrites its child camera every
	# physics frame, which pushed the old harness's shots off the character.
	_cam = Camera3D.new()
	_cam.name = "SkinReviewCamera"
	_cam.fov = 45.0
	_world.add_child(_cam)
	_cam.current = true
	var hud := scene.get("_hud") as CanvasLayer
	if hud != null:
		hud.visible = false
	_sun = _world.find_child("Sunlight", true, false) as DirectionalLight3D
	_moon = _weather.get("_moon") as DirectionalLight3D if _weather != null else null
	# Pure green background so the exact character silhouette can be masked out
	# and placed next to the transparent no-background reference.
	# A neutral studio box, not the island's environment: ACES plus the lilac
	# ambient and warm grade of the world desaturated the cream fur until it read
	# grey next to the flat-lit reference art. Filmic keeps the highlights from
	# clipping while the colours stay the asset's own. The in-game shots further
	# down still run on the world's real environment.
	_bg_env = Environment.new()
	_bg_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_bg_env.tonemap_exposure = 1.0
	_bg_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_bg_env.ambient_light_color = Color(1.0, 0.99, 0.97)
	_bg_env.ambient_light_energy = 0.35
	_bg_env.background_mode = Environment.BG_COLOR
	_bg_env.background_color = Color(0.0, 1.0, 0.0)
	_bg_env.fog_enabled = false
	_bg_env.volumetric_fog_enabled = false
	_bg_env.glow_enabled = false
	_bg_env.ssr_enabled = false
	var _orig_env := _cam.environment
	_cam.environment = _bg_env
	_freeze(_player)
	var visual := _player.get("_zhao") as Node3D
	_freeze(visual)
	_check(visual != null and _animator_of(visual) != null, "Zhao visual and animator are ready")
	_player.global_position = Vector3(0.0, _world.ground_at(Vector2(0.0, 0.0)) + 0.05, 0.0)
	_player._yaw = 0.0
	_player._visual.rotation.y = 0.0
	_player.velocity = Vector3.ZERO

	_hide_world_meshes()
	for eff in [_player.get("_sword_vfx"), _player.get("_ground_marks"), _player.get("_threat_flash")]:
		if eff != null and is_instance_valid(eff):
			(eff as Node).visible = false
	_isolate_on()

	# ---- Match the studio exposure to the reference art, once ----
	_set_lighting(true)
	_set_pose(visual, "Idle_Loop", 0.0)
	await _step(6)
	await _calibrate_key(visual)
	_day_energy = _sun.light_energy

	# ---- Clean sheets: same Idle_Loop 0.0 pose in four directions ----
	var views := [["front", Vector3(0.0, 0.0, 3.4)], ["right", Vector3(3.4, 0.0, 0.0)], ["left", Vector3(-3.4, 0.0, 0.0)], ["back", Vector3(0.0, 0.0, -3.4)]]
	for time_of_day in [true, false]:
		_set_lighting(time_of_day)
		var tag := "day" if time_of_day else "night"
		_set_pose(visual, "Idle_Loop", 0.0)
		await _step(6)
		for view: Array in views:
			_fit(view[1], visual)
			await _step(4)
			await _shot("zhao_%s_%s" % [tag, view[0]])

	# ---- Tight same-pose portrait matched to the reference's framing ----
	_set_lighting(true)
	_set_pose(visual, "Idle_Loop", 0.0)
	await _step(6)
	_fit(Vector3(0.0, 0.0, 1.0), visual, 1.02)
	await _step(4)
	await _shot("zhao_portrait_front")
	_set_pose(visual, "MainCity_Stand_Idle01_Loop", 0.0)
	await _step(6)
	_fit(Vector3(0.0, 0.0, 1.0), visual, 1.02)
	await _step(4)
	await _shot("zhao_portrait_city")
	# ---- In-game day/night front (world visible) for readability ----
	_isolate_off()
	_restore_hidden()
	_cam.environment = _orig_env
	if _weather != null:
		_weather.set_process(true)
	_bg_env.ambient_light_energy = 0.0
	for eff in [_player.get("_sword_vfx"), _player.get("_ground_marks"), _player.get("_threat_flash")]:
		if eff != null and is_instance_valid(eff):
			(eff as Node).visible = true
	for time_of_day in [true, false]:
		if _weather != null:
			_weather.call("set_hour", 12.0 if time_of_day else 0.0)
		await _step(40)
		var tag := "day" if time_of_day else "night"
		_camera_front(Vector3(0.0, 0.0, 2.8))
		await _step(6)
		await _shot("zhao_ingame_%s_front" % tag)

	# ---- Same four gameplay poses (single character, no Maid) ----
	_hide_world_meshes()
	_cam.environment = _bg_env
	_isolate_on()
	for eff in [_player.get("_sword_vfx"), _player.get("_ground_marks"), _player.get("_threat_flash")]:
		if eff != null and is_instance_valid(eff):
			(eff as Node).visible = false
	_set_lighting(true)
	for pose: String in POSE_CLIPS:
		_set_pose(visual, POSE_CLIPS[pose], POSE_PHASE[pose])
		await _step(6)
		_fit(Vector3(0.0, 0.0, 1.0), visual, 1.14)
		await _step(4)
		await _shot("pose_zhao_%s" % pose)

	_isolate_off()
	_restore_hidden()
	print("ZHAO_SKIN_REVIEW_OK" if not _failed else "ZHAO_SKIN_REVIEW_FAILED")
	quit(0 if not _failed else 1)
