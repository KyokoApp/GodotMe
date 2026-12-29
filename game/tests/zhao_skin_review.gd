extends SceneTree
## Zhao Dust Bunny skin review + Maid/Zhao same-pose review.
##
## Captures, for the owner's per-pixel comparison with the preview:
##   - Clean character sheets on a plain green background (world meshes hidden,
##     own key light) so the character can be masked and compared with the
##     transparent preview: Zhao in day and night, front/right/left/back.
##   - In-game day/night front shots (world visible) so readability and glare
##     can be judged in the real scene.
##   - Zhao and Maid each in the same four poses (idle/walk/run/attack) on the
##     clean background, so the two can be placed side by side and their pose
##     alignment compared directly.
##
## godot --path game --rendering-method gl_compatibility --audio-driver Dummy \
##   --fixed-fps 60 --resolution 1280x720 \
##   --script res://tests/zhao_skin_review.gd -- OUTDIR

var _player: CharacterBody3D
var _world: Node3D
var _weather: Node
var _cam: Camera3D
var _fill: SpotLight3D
var _sun: DirectionalLight3D
var _moon: DirectionalLight3D
var _weather_orig_process: bool
var _sun_orig_rot: Vector3
var _sun_orig_shadow: bool
var _sun_orig_energy: float
var _sun_orig_color: Color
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
	var err := image.save_jpg(_out.path_join(label + ".jpg"), 0.94)
	if err != OK:
		printerr("ZHAO_SKIN: save failed ", label, " ", err)
		_failed = true
		return
	print("ZHAO_SKIN_SHOT ", label)


func _animator_of(visual: Node) -> AnimationPlayer:
	# This Godot build lacks Object.has/has_property, so scan the property list.
	for prop in visual.get_property_list():
		var pname: String = prop.get("name", "")
		if pname == "native_animator":
			return visual.get("native_animator") as AnimationPlayer
		if pname == "animator":
			return visual.get("animator") as AnimationPlayer
	return null


func _freeze(node: Node) -> void:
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


func _camera_front(offset: Vector3) -> void:
	_cam.global_position = _player.global_position + offset + Vector3(0.0, 1.0, 0.0)
	_cam.look_at(_player.global_position + Vector3(0.0, 0.85, 0.0), Vector3.UP)


func _hide_world_meshes() -> void:
	# Hide the diorama's geometry so only the character and lights remain.
	# World lights stay on (repositioned by _set_lighting) to light the sheets.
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
	# Weather._process rewrites the sun/moon every frame, so stop it for the
	# clean sheets and drive the sun/moon ourselves.
	if _weather != null:
		_weather.set_process(false)
	# Reposition the world sun to light the character from front-top so the
	# clean sheets are evenly lit regardless of the diorama's afternoon angle.
	_sun.look_at_from_position(_player.global_position + Vector3(0.0, 4.0, 3.2), _player.global_position)
	_sun.shadow_enabled = false
	if _moon != null:
		_moon.light_energy = 0.0
	if day:
		_sun.light_energy = 2.4
		_sun.light_color = Color(1.0, 0.98, 0.94)
		_bg_env.ambient_light_energy = 0.7
	else:
		_sun.light_energy = 0.5
		_sun.light_color = Color(0.6, 0.68, 0.9)
		_bg_env.ambient_light_energy = 0.25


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
	_weather_orig_process = _weather.get_process() if _weather != null else false
	_cam = _player.find_child("Camera3D", true, false) as Camera3D
	if _cam == null:
		printerr("ZHAO_SKIN: camera missing")
		quit(1)
		return
	_fill = _cam.find_child("CharacterFill", true, false) as SpotLight3D
	# Use the diorama's own sun for the clean sheets (proven portrait pattern):
	# keep world lights on, hide only meshes, and reposition the sun front-top.
	_sun = _world.find_child("Sunlight", true, false) as DirectionalLight3D
	if _sun != null:
		_sun_orig_rot = _sun.rotation_degrees
		_sun_orig_shadow = _sun.shadow_enabled
		_sun_orig_energy = _sun.light_energy
		_sun_orig_color = _sun.light_color
	# Weather._process rewrites the sun/moon every frame; grab the moon so we
	# can neutralise it for the clean sheets and restore Weather for in-game.
	_moon = _weather.get("_moon") as DirectionalLight3D if _weather != null else null
	# Plain green camera background so the character can be masked out in post.
	# A camera-level Environment overrides the diorama's WorldEnvironment.
	_bg_env = Environment.new()
	_bg_env.background_mode = Environment.BG_COLOR
	_bg_env.background_color = Color(0.0, 1.0, 0.0)
	_bg_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_bg_env.ambient_light_color = Color(1.0, 1.0, 1.0)
	_bg_env.ambient_light_energy = 0.35
	var _orig_env := _cam.environment
	_cam.environment = _bg_env
	# Stop the player and the visual from driving the camera/animator.
	_freeze(_player)
	var visual := _player.get("_zhao") as Node3D
	_freeze(visual)
	_player.global_position = Vector3(0.0, _world.ground_at(Vector2(0.0, 0.0)) + 0.05, 0.0)
	_player._yaw = 0.0
	_player._visual.rotation.y = 0.0
	_player.velocity = Vector3.ZERO

	# ---- Clean character sheets (green background) ----
	_hide_world_meshes()
	# Also hide the player's own transient effects for a clean silhouette.
	for eff in [_player.get("_sword_vfx"), _player.get("_ground_marks"), _player.get("_threat_flash")]:
		if eff != null and is_instance_valid(eff):
			(eff as Node).visible = false
	_check(visual != null and _animator_of(visual) != null, "Zhao visual and animator are ready")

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

	# ---- In-game day/night front (world visible) for readability ----
	_restore_hidden()
	_cam.environment = _orig_env
	if _sun != null:
		_sun.rotation_degrees = _sun_orig_rot
		_sun.shadow_enabled = _sun_orig_shadow
		_sun.light_energy = _sun_orig_energy
		_sun.light_color = _sun_orig_color
	if _weather != null:
		_weather.set_process(_weather_orig_process)
	_bg_env.ambient_light_energy = 0.0
	for eff in [_player.get("_sword_vfx"), _player.get("_ground_marks"), _player.get("_threat_flash")]:
		if eff != null and is_instance_valid(eff):
			(eff as Node).visible = true
	for time_of_day in [true, false]:
		if _weather != null:
			_weather.call("set_hour", 12.0 if time_of_day else 0.0)
		await _step(40)
		var tag := "day" if time_of_day else "night"
		_camera_front(Vector3(0.0, 0.0, 4.2))
		await _step(6)
		await _shot("zhao_ingame_%s_front" % tag)

	# ---- Zhao and Maid in the same four poses (clean background) ----
	_hide_world_meshes()
	_cam.environment = _bg_env
	for eff in [_player.get("_sword_vfx"), _player.get("_ground_marks"), _player.get("_threat_flash")]:
		if eff != null and is_instance_valid(eff):
			(eff as Node).visible = false
	_set_lighting(true)
	for pose: String in POSE_CLIPS:
		# Zhao in this pose.
		_player.set_character("zhao")
		await _step(10)
		var vz := _player.get("_zhao") as Node3D
		_freeze(vz)
		_set_pose(vz, POSE_CLIPS[pose], POSE_PHASE[pose])
		await _step(6)
		_camera_front(Vector3(0.0, 0.0, 3.4))
		await _step(4)
		await _shot("pose_zhao_%s" % pose)
		# Maid in the same pose.
		_player.set_character("maid")
		await _step(10)
		var vm := _player.get("_zhao") as Node3D
		_freeze(vm)
		_set_pose(vm, POSE_CLIPS[pose], POSE_PHASE[pose])
		await _step(6)
		_camera_front(Vector3(0.0, 0.0, 3.4))
		await _step(4)
		await _shot("pose_maid_%s" % pose)

	_restore_hidden()
	print("ZHAO_SKIN_REVIEW_OK" if not _failed else "ZHAO_SKIN_REVIEW_FAILED")
	quit(0 if not _failed else 1)
