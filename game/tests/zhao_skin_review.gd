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
	var len := anim.current_animation_length
	if len <= 0.0:
		return
	anim.seek(phase * len, true)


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
	if node is MeshInstance3D:
		if not node.is_visible_in_tree():
			return
		node.visible = false
		_hidden.append(node)


func _restore_hidden() -> void:
	for node in _hidden:
		if is_instance_valid(node):
			node.visible = true
	_hidden.clear()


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
		_sun.light_energy = 2.4
		_sun.light_color = Color(1.0, 0.98, 0.94)
		_bg_env.ambient_light_energy = 0.7
	else:
		_sun.light_energy = 0.9
		_sun.light_color = Color(0.7, 0.76, 0.95)
		_bg_env.ambient_light_energy = 0.5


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
	_bg_env = Environment.new()
	_bg_env.background_mode = Environment.BG_COLOR
	_bg_env.background_color = Color(0.0, 1.0, 0.0)
	_bg_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_bg_env.ambient_light_color = Color(1.0, 1.0, 1.0)
	_bg_env.ambient_light_energy = 0.35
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

	# ---- Clean sheets: same Idle_Loop 0.0 pose in four directions ----
	var views := [["front", Vector3(0.0, 0.0, 3.4)], ["right", Vector3(3.4, 0.0, 0.0)], ["left", Vector3(-3.4, 0.0, 0.0)], ["back", Vector3(0.0, 0.0, -3.4)]]
	for time_of_day in [true, false]:
		_set_lighting(time_of_day)
		var tag := "day" if time_of_day else "night"
		_set_pose(visual, "Idle_Loop", 0.0)
		await _step(6)
		for view: Array in views:
			_camera_front(view[1])
			await _step(4)
			await _shot("zhao_%s_%s" % [tag, view[0]])

	# ---- Tight same-pose portrait matched to the reference's framing ----
	_set_lighting(true)
	_set_pose(visual, "Idle_Loop", 0.0)
	await _step(6)
	_camera_front(Vector3(0.0, 0.0, 2.35), 0.95)
	await _step(4)
	await _shot("zhao_portrait_front")
	# Diagnostics: raw diffuse UV sampling and Godot's built-in lighting.
	var zhao_root := visual.find_child("ZhaoModel", true, false) as Node3D
	var saved_mats := []
	for mi in zhao_root.find_children("*", "MeshInstance3D", true, false):
		for surf in (mi as MeshInstance3D).mesh.get_surface_count():
			var sm := (mi as MeshInstance3D).get_surface_override_material(surf) as ShaderMaterial
			if sm == null:
				continue
			saved_mats.append([mi, surf, sm])
	var raw_shader := Shader.new()
	raw_shader.code = "shader_type spatial; render_mode unshaded; uniform sampler2D albedo_tex : source_color; void fragment() { ALBEDO = texture(albedo_tex, UV).rgb; }"
	for entry in saved_mats:
		var sm: ShaderMaterial = entry[2]
		var raw := ShaderMaterial.new()
		raw.shader = raw_shader
		raw.set_shader_parameter("albedo_tex", sm.get_shader_parameter("albedo_tex"))
		(entry[0] as MeshInstance3D).set_surface_override_material(int(entry[1]), raw)
	await _step(4)
	await _shot("zhao_diag_raw_diffuse")
	for entry in saved_mats:
		var sm: ShaderMaterial = entry[2]
		var std := StandardMaterial3D.new()
		std.albedo_texture = sm.get_shader_parameter("albedo_tex")
		std.roughness = 1.0
		(entry[0] as MeshInstance3D).set_surface_override_material(int(entry[1]), std)
	await _step(4)
	await _shot("zhao_diag_standard")
	# Light-space probes: R = attenuation, G = clamped dot(NORMAL, LIGHT),
	# B = directional flag. Then the same probe multiplied by LIGHT_COLOR / PI.
	var probe_shader := Shader.new()
	probe_shader.code = "shader_type spatial; render_mode cull_disabled, ambient_light_disabled; void fragment() { ALBEDO = vec3(1.0); EMISSION = vec3(0.0); } void light() { DIFFUSE_LIGHT = vec3(ATTENUATION, max(dot(NORMAL, LIGHT), 0.0), LIGHT_IS_DIRECTIONAL ? 1.0 : 0.0); }"
	for entry in saved_mats:
		var probe := ShaderMaterial.new()
		probe.shader = probe_shader
		(entry[0] as MeshInstance3D).set_surface_override_material(int(entry[1]), probe)
	await _step(4)
	await _shot("zhao_diag_lightspace")
	var energy_shader := Shader.new()
	energy_shader.code = "shader_type spatial; render_mode cull_disabled, ambient_light_disabled; void fragment() { ALBEDO = vec3(1.0); EMISSION = vec3(0.0); } void light() { DIFFUSE_LIGHT = (LIGHT_COLOR / PI) * (0.2 + 0.8 * max(dot(NORMAL, LIGHT), 0.0)) * ATTENUATION; }"
	for entry in saved_mats:
		var probe := ShaderMaterial.new()
		probe.shader = energy_shader
		(entry[0] as MeshInstance3D).set_surface_override_material(int(entry[1]), probe)
	await _step(4)
	await _shot("zhao_diag_lightenergy")
	for entry in saved_mats:
		(entry[0] as MeshInstance3D).set_surface_override_material(int(entry[1]), entry[2])
	print("DIAG SUN energy=", _sun.light_energy, " z=", _sun.global_transform.basis.z, " weather=", _weather != null)

	# ---- In-game day/night front (world visible) for readability ----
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
	for eff in [_player.get("_sword_vfx"), _player.get("_ground_marks"), _player.get("_threat_flash")]:
		if eff != null and is_instance_valid(eff):
			(eff as Node).visible = false
	_set_lighting(true)
	for pose: String in POSE_CLIPS:
		_set_pose(visual, POSE_CLIPS[pose], POSE_PHASE[pose])
		await _step(6)
		_camera_front(Vector3(0.0, 0.0, 3.4))
		await _step(4)
		await _shot("pose_zhao_%s" % pose)

	_restore_hidden()
	print("ZHAO_SKIN_REVIEW_OK" if not _failed else "ZHAO_SKIN_REVIEW_FAILED")
	quit(0 if not _failed else 1)
