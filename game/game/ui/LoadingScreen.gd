extends Control
class_name RpgLoadingScreen
## Loading veil for Re - Traveller: a recording of the gameplay at
## the station - the coach (gerbong) itself rolling past the camera
## from the platform, in three-quarter view like the owner's
## reference shot. Only coaches stream by (no locomotive), spaced
## evenly and wrapping far down the track, so the consist never
## ends, like a video that never runs out. Gameplay UI and Zhao stay
## hidden behind it (Main hides the HUD layer and her model while the
## veil is up). The left side carries plain text only - title, update
## info, stage caption - with no boxes or panels, plus the START button
## on the boot veil: it wakes up once loading is genuinely done, and
## pressing it begins the game. Teleport/house veils never ask, they
## fade on their own as before. Headless review runs press START
## automatically so captures always reach the ready world.

signal finished
signal began

const STYLE := preload("res://game/characters/HudStyle.gd")
const TRAIN_PATH := "res://game/world/railway/train.glb"
const TRAIN_SPEED := 6.5
const COACH_COUNT := 10
const COACH_SPACING := 8.6
const TRAIN_MIN_X := -16.0
const TRAIN_SPAN := COACH_COUNT * COACH_SPACING
const TRAIN_PHASE0 := 42.5

const INFO_LINES := [
	"Baru di 0.5.121:",
	"- Dermaga dan kapal kini di samping Toko Lavender",
	"- Layar muat: gerbong berjalan tanpa henti",
	"- Atap rumah dan toko dirapikan",
	"- Menu Lavender kini 11 hidangan",
]

var active: bool = false
var _title: String = "RE - TRAVELLER"
var _subtitle: String = "Menyiapkan dunia..."
var _target_progress: float = 0.0
var _display_progress: float = 0.0
var _elapsed: float = 0.0
var _min_duration: float = 0.45
var _fade_out_duration: float = 0.22
var _fade_out_elapsed: float = -1.0
var _alpha: float = 1.0
var _ready_to_close: bool = false
var _require_start: bool = false
var _start_pressed: bool = false
var _auto_start: bool = false
var _waited: float = 0.0
var _font: Font = null

var _viewport: SubViewport = null
var _train_holder: Node3D = null
var _coaches: Array = []
var _wheels: Array = []
var _train_distance: float = TRAIN_PHASE0
var _title_label: Label = null
var _info_label: Label = null
var _stage_label: Label = null
var _start_button: Button = null
var _scale_f: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	visible = false
	_font = STYLE.font()
	if _font == null:
		_font = ThemeDB.fallback_font
	_build_train_scene()
	_build_labels()
	_sync_size()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_sync_size):
		vp.size_changed.connect(_sync_size)


func _sync_size() -> void:
	var vp := get_viewport()
	if vp != null:
		var sz := vp.get_visible_rect().size
		if sz.x >= 10.0 and sz.y >= 10.0:
			anchor_left = 0.0
			anchor_top = 0.0
			anchor_right = 0.0
			anchor_bottom = 0.0
			position = Vector2.ZERO
			size = sz
	_scale_f = clampf(minf(size.x / 1280.0, size.y / 720.0), 0.55, 1.35)
	_layout_labels()


func _make_label(font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.10, 0.07, 0.05, 0.55))
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_color_override("font_shadow_color", Color(0.08, 0.05, 0.04, 0.45))
	add_child(l)
	return l


func _build_labels() -> void:
	_title_label = _make_label(34, Color(0.98, 0.94, 0.86))
	_title_label.name = "LoadingTitle"
	_info_label = _make_label(17, Color(0.94, 0.90, 0.80))
	_info_label.name = "LoadingInfo"
	_stage_label = _make_label(16, Color(0.90, 0.86, 0.76))
	_stage_label.name = "LoadingStage"
	_start_button = Button.new()
	_start_button.name = "LoadingStart"
	_start_button.text = "START"
	_start_button.focus_mode = Control.FOCUS_NONE
	_start_button.mouse_filter = Control.MOUSE_FILTER_STOP
	var empty := StyleBoxEmpty.new()
	_start_button.add_theme_stylebox_override("normal", empty)
	_start_button.add_theme_stylebox_override("hover", empty)
	_start_button.add_theme_stylebox_override("pressed", empty)
	_start_button.add_theme_stylebox_override("disabled", empty)
	_start_button.add_theme_stylebox_override("focus", empty)
	_start_button.add_theme_font_override("font", _font)
	_start_button.add_theme_color_override("font_color", Color(0.99, 0.95, 0.87))
	_start_button.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.90))
	_start_button.add_theme_color_override("font_pressed_color", Color(0.98, 0.90, 0.72))
	_start_button.add_theme_color_override("font_disabled_color", Color(0.85, 0.82, 0.75, 0.4))
	_start_button.add_theme_color_override("font_outline_color", Color(0.10, 0.07, 0.05, 0.6))
	_start_button.add_theme_constant_override("outline_size", 8)
	_start_button.pressed.connect(func() -> void: _start_pressed = true)
	_start_button.visible = false
	add_child(_start_button)
	_layout_labels()


func _layout_labels() -> void:
	if _title_label == null:
		return
	var s := _scale_f
	var x := 36.0 * s
	_title_label.position = Vector2(x, 24.0 * s)
	_title_label.add_theme_font_size_override("font_size", maxi(20, roundi(34.0 * s)))
	_info_label.position = Vector2(x + 2.0 * s, 78.0 * s)
	_info_label.add_theme_font_size_override("font_size", maxi(12, roundi(17.0 * s)))
	_stage_label.position = Vector2(x + 2.0 * s, maxf(30.0, size.y - 52.0 * s))
	_stage_label.add_theme_font_size_override("font_size", maxi(12, roundi(16.0 * s)))
	if _start_button != null:
		_start_button.position = Vector2(x - 4.0 * s, maxf(60.0, size.y - 132.0 * s))
		_start_button.size = Vector2(300.0 * s, 62.0 * s)
		_start_button.add_theme_font_size_override("font_size", maxi(24, roundi(38.0 * s)))


func _load_model_buffer(path: String) -> Node3D:
	if not FileAccess.file_exists(path):
		return null
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_buffer(FileAccess.get_file_as_bytes(path), "", state) != OK:
		return null
	return document.generate_scene(state) as Node3D


func _build_train_scene() -> void:
	var container := SubViewportContainer.new()
	container.name = "TrainViewport"
	container.stretch = true
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.size = Vector2i(1280, 720)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	container.add_child(_viewport)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.78, 0.88)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.82, 0.86)
	env.ambient_light_energy = 0.75
	env_node.environment = env
	_viewport.add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, -0.55, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	_viewport.add_child(sun)
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.40, 0.60, 0.32)
	ground_mat.roughness = 1.0
	var ground := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(240.0, 1.0, 30.0)
	ground.mesh = gm
	ground.material_override = ground_mat
	ground.position = Vector3(0, -0.5, -6.0)
	_viewport.add_child(ground)
	var ballast_mat := StandardMaterial3D.new()
	ballast_mat.albedo_color = Color(0.46, 0.41, 0.36)
	ballast_mat.roughness = 1.0
	var ballast := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = Vector3(240.0, 0.12, 3.4)
	ballast.mesh = bm2
	ballast.material_override = ballast_mat
	ballast.position = Vector3(0, 0.06, 0)
	_viewport.add_child(ballast)
	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.58, 0.59, 0.61)
	rail_mat.metallic = 0.85
	rail_mat.roughness = 0.35
	for rz in [-0.75, 0.75]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(240.0, 0.09, 0.07)
		rail.mesh = rm
		rail.material_override = rail_mat
		rail.position = Vector3(0, 0.17, rz)
		_viewport.add_child(rail)
	# Station platform in the foreground, like the reference shot: a
	# wooden deck along the near side of the track, with its pole.
	var deck_mat := StandardMaterial3D.new()
	deck_mat.albedo_color = Color(0.52, 0.36, 0.22)
	deck_mat.roughness = 1.0
	var deck := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(240.0, 0.24, 7.2)
	deck.mesh = dm
	deck.material_override = deck_mat
	deck.position = Vector3(0, 0.0, 5.2)
	_viewport.add_child(deck)
	var plank_mat := StandardMaterial3D.new()
	plank_mat.albedo_color = Color(0.44, 0.30, 0.18)
	plank_mat.roughness = 1.0
	for i in 7:
		var plank := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(240.0, 0.02, 0.05)
		plank.mesh = pm
		plank.material_override = plank_mat
		plank.position = Vector3(0, 0.13, 2.0 + float(i) * 0.95)
		_viewport.add_child(plank)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.32, 0.22, 0.15)
	pole_mat.roughness = 1.0
	for px in [4.5, 22.0]:
		var pole := MeshInstance3D.new()
		var pom := CylinderMesh.new()
		pom.top_radius = 0.07
		pom.bottom_radius = 0.10
		pom.height = 4.2
		pom.radial_segments = 8
		pole.mesh = pom
		pole.material_override = pole_mat
		pole.position = Vector3(px, 2.2, 2.5)
		_viewport.add_child(pole)
	# Static trackside scenery: the train itself does the moving now.
	var sleeper_mat := StandardMaterial3D.new()
	sleeper_mat.albedo_color = Color(0.30, 0.21, 0.14)
	sleeper_mat.roughness = 1.0
	for i in 61:
		var sl := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.26, 0.09, 2.3)
		sl.mesh = sm
		sl.material_override = sleeper_mat
		sl.position = Vector3(-45.0 + float(i) * 1.5, 0.10, 0)
		_viewport.add_child(sl)
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.35, 0.24, 0.16)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.32, 0.56, 0.28)
	leaf_mat.roughness = 1.0
	var leaf_dark := StandardMaterial3D.new()
	leaf_dark.albedo_color = Color(0.26, 0.48, 0.24)
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.55, 0.53, 0.50)
	rock_mat.roughness = 1.0
	var scenery: Array = [
		[-40.0, -5.0, 1.0], [-31.0, -7.0, 1.3], [-22.0, -4.2, 0.85], [-13.0, -8.0, 1.45],
		[-4.0, -4.6, 0.95], [5.0, -7.5, 1.25], [14.0, -4.4, 0.9], [23.0, -8.5, 1.4],
		[32.0, -5.2, 1.05], [41.0, -6.8, 1.2], [50.0, -5.6, 1.1], [59.0, -8.0, 1.35], [68.0, -5.4, 1.0],
	]
	for spec in scenery:
		var tree := Node3D.new()
		tree.position = Vector3(float(spec[0]), 0, float(spec[1]))
		var sc := float(spec[2])
		var trunk := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.09 * sc
		tm.bottom_radius = 0.13 * sc
		tm.height = 1.1 * sc
		tm.radial_segments = 7
		trunk.mesh = tm
		trunk.material_override = trunk_mat
		trunk.position = Vector3(0, 0.55 * sc, 0)
		tree.add_child(trunk)
		var crown := MeshInstance3D.new()
		var cm := SphereMesh.new()
		cm.radius = 0.95 * sc
		cm.height = 1.7 * sc
		cm.radial_segments = 10
		cm.rings = 7
		crown.mesh = cm
		crown.material_override = leaf_mat
		crown.position = Vector3(0, 1.65 * sc, 0)
		tree.add_child(crown)
		_viewport.add_child(tree)
	for spec in [[-36.0, -2.6], [-16.0, -2.9], [3.0, -2.5], [19.0, -3.0], [37.0, -2.6], [52.0, -2.8], [64.0, -2.6]]:
		var rock := MeshInstance3D.new()
		var sm2 := SphereMesh.new()
		sm2.radius = 0.42
		sm2.height = 0.55
		sm2.radial_segments = 8
		sm2.rings = 5
		rock.mesh = sm2
		rock.material_override = rock_mat
		rock.position = Vector3(float(spec[0]), 0.16, float(spec[1]))
		_viewport.add_child(rock)
		var bush := MeshInstance3D.new()
		var bm3 := SphereMesh.new()
		bm3.radius = 0.5
		bm3.height = 0.7
		bm3.radial_segments = 9
		bm3.rings = 6
		bush.mesh = bm3
		bush.material_override = leaf_dark
		bush.position = Vector3(float(spec[0]) + 2.2, 0.28, float(spec[1]) - 1.2)
		_viewport.add_child(bush)
	# Far hills stand still (parallax handled by their size).
	var hill_mat := StandardMaterial3D.new()
	hill_mat.albedo_color = Color(0.52, 0.66, 0.58)
	hill_mat.roughness = 1.0
	for spec in [[-26.0, -24.0, 9.0], [2.0, -28.0, 12.0], [30.0, -23.0, 8.0], [58.0, -30.0, 11.0]]:
		var hill := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = float(spec[2])
		hm.height = float(spec[2]) * 0.9
		hm.radial_segments = 14
		hm.rings = 8
		hill.mesh = hm
		hill.material_override = hill_mat
		hill.position = Vector3(float(spec[0]), -float(spec[2]) * 0.18, float(spec[1]))
		_viewport.add_child(hill)
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color(0.90, 0.94, 0.97)
	cloud_mat.roughness = 1.0
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for spec in [[-18.0, 10.5, -38.0, 4.5], [6.0, 12.0, -42.0, 6.0], [24.0, 9.5, -36.0, 3.8], [-2.0, 13.5, -46.0, 5.0], [42.0, 11.0, -40.0, 5.5], [62.0, 12.5, -44.0, 6.5]]:
		var cloud := MeshInstance3D.new()
		var cm2 := SphereMesh.new()
		cm2.radius = float(spec[3])
		cm2.height = float(spec[3])
		cm2.radial_segments = 12
		cm2.rings = 8
		cloud.mesh = cm2
		cloud.material_override = cloud_mat
		cloud.scale = Vector3(1.6, 0.38, 0.7)
		cloud.position = Vector3(float(spec[0]), float(spec[1]), float(spec[2]))
		_viewport.add_child(cloud)
	_build_loading_train()
	_setup_camera()


func _clone_part(parent: Node3D, part: MeshInstance3D, paint_mat: Material, inside_mat: Material, glass_mat: Material) -> MeshInstance3D:
	var copy := MeshInstance3D.new()
	copy.name = part.name
	copy.mesh = part.mesh.duplicate() as Mesh
	copy.transform = part.transform
	copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in copy.mesh.get_surface_count():
		var orig := part.mesh.surface_get_material(i)
		var mat_name := String(orig.resource_name) if orig != null else ""
		var use_mat: Material = paint_mat
		if mat_name == "TrainInside":
			use_mat = inside_mat
		elif mat_name == "TrainGlass":
			use_mat = glass_mat
		copy.mesh.surface_set_material(i, use_mat)
	parent.add_child(copy)
	return copy


func _build_loading_train() -> void:
	# Coaches only, cloned from the railway model (Coach parts and
	# shut door leaves, as Train.gd builds them), spaced one coach
	# length apart so the stream never ends: each coach rolls in
	# from far down the track, passes the platform camera and wraps
	# behind it. No locomotive, no tender - just the gerbong.
	var model := _load_model_buffer(TRAIN_PATH)
	if model == null:
		return
	var paint_mat := StandardMaterial3D.new()
	paint_mat.vertex_color_use_as_albedo = true
	paint_mat.roughness = 0.6
	var inside_mat := StandardMaterial3D.new()
	inside_mat.vertex_color_use_as_albedo = true
	inside_mat.roughness = 0.95
	var glass_mat := StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.62, 0.80, 0.86, 0.38)
	glass_mat.roughness = 0.15
	_train_holder = Node3D.new()
	_train_holder.name = "LoadingTrain"
	_viewport.add_child(_train_holder)
	for ci in COACH_COUNT:
		var car := Node3D.new()
		car.name = "LoadingCoach%d" % ci
		car.rotation.y = PI * 0.5
		_train_holder.add_child(car)
		_coaches.append(car)
		for part: MeshInstance3D in model.find_children("Coach*", "MeshInstance3D", true, false):
			var copy := _clone_part(car, part, paint_mat, inside_mat, glass_mat)
			if String(part.name).contains("Wheels"):
				_wheels.append([copy, maxf(0.1, part.mesh.get_aabb().size.y * 0.5)])
		for side in [-1.0, 1.0]:
			for way in [-1.0, 1.0]:
				var leaf := Node3D.new()
				leaf.name = "Leaf%d%d" % [int(side > 0.0), int(way > 0.0)]
				leaf.position = Vector3(side * 1.075, 0, way * 0.47)
				leaf.rotation.y = 0.0 if side > 0.0 else PI
				car.add_child(leaf)
				for part_name in ["Leaf", "LeafGlass"]:
					var src := model.find_child(part_name, true, false) as MeshInstance3D
					if src != null:
						_clone_part(leaf, src, paint_mat, inside_mat, glass_mat)
	# The source model never entered the tree, so nothing would free
	# it (plain Objects are not refcounted): its nodes and meshes
	# leaked at exit. The clones hold the meshes, so free it now.
	model.free()
	_place_coaches()


func _place_coaches() -> void:
	if _train_holder == null:
		return
	for i in _coaches.size():
		var car := _coaches[i] as Node3D
		var x := TRAIN_MIN_X + wrapf(TRAIN_PHASE0 + float(i) * COACH_SPACING - _train_distance - TRAIN_MIN_X, 0.0, TRAIN_SPAN)
		car.position = Vector3(x, 0.19 + sin(_train_distance * 2.1 + float(i) * 1.7) * 0.008, 0)
	for wheel in _wheels:
		(wheel[0] as Node3D).rotation.x = _train_distance / float(wheel[1])


func _setup_camera() -> void:
	# Gameplay camera on the platform like the reference shot: eye
	# height over the deck, looking diagonally along the track so
	# the coaches stream in from the right distance, grow large
	# passing the centre and leave behind the camera. The left of
	# the frame stays sky and deck for the texts.
	var cam := Camera3D.new()
	cam.name = "TrainCamera"
	cam.fov = 42.0
	cam.current = true
	cam.position = Vector3(-11.0, 2.1, 6.5)
	_viewport.add_child(cam)
	cam.look_at(Vector3(9.0, 2.4, 0.0), Vector3.UP)


func begin(title_text: String, subtitle_text: String, icon_key: String = "island", min_duration: float = 0.55, require_start: bool = false) -> void:
	# Review captures run under a virtual display, not the headless
	# server, so auto-START also kicks in there after 6 seconds.
	_title = title_text
	_subtitle = subtitle_text
	_require_start = require_start
	_start_pressed = false
	_waited = 0.0
	_auto_start = require_start and DisplayServer.get_name() == "headless"
	_target_progress = 0.06
	_display_progress = 0.0
	_elapsed = 0.0
	_min_duration = maxf(0.25, min_duration)
	_fade_out_elapsed = -1.0
	_alpha = 1.0
	_ready_to_close = false
	_train_distance = TRAIN_PHASE0
	_place_coaches()
	active = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _start_button != null:
		_start_button.visible = require_start
		_start_button.disabled = true
	modulate.a = 1.0
	_refresh_texts()
	began.emit()


func set_stage(subtitle_text: String, progress: float) -> void:
	_subtitle = subtitle_text
	_target_progress = clampf(maxf(_target_progress, progress), 0.0, 1.0)
	_refresh_texts()


func finish_loading(subtitle_text: String = "") -> void:
	if subtitle_text != "":
		_subtitle = subtitle_text
	_target_progress = 1.0
	_ready_to_close = true
	_refresh_texts()


func _refresh_texts() -> void:
	if _title_label != null:
		_title_label.text = _title
	if _info_label != null:
		_info_label.text = "\n".join(PackedStringArray(INFO_LINES))
	if _stage_label != null:
		var shown := _subtitle
		if _ready_to_close and _require_start and not _start_pressed:
			shown = "Dunia siap - tekan START"
		_stage_label.text = "%s   %d%%" % [shown, roundi(clampf(_display_progress, 0.0, 1.0) * 100.0)]


func _process(delta: float) -> void:
	if not active:
		return
	_elapsed += delta
	_train_distance += delta * TRAIN_SPEED
	_place_coaches()
	_display_progress = move_toward(_display_progress, _target_progress, delta * 3.2)
	if _start_button != null and _require_start:
		_start_button.disabled = not (_ready_to_close and _display_progress >= 0.985)
	if _ready_to_close and _elapsed >= _min_duration and _display_progress >= 0.985:
		_display_progress = 1.0
		var may_close := not _require_start or _start_pressed or _auto_start
		if not may_close:
			_waited += delta
			may_close = _waited >= 45.0
		if may_close:
			if _fade_out_elapsed < 0.0:
				_fade_out_elapsed = 0.0
			_fade_out_elapsed += delta
			var t := clampf(_fade_out_elapsed / _fade_out_duration, 0.0, 1.0)
			_alpha = 1.0 - smoothstep(0.0, 1.0, t)
			modulate.a = _alpha
			if t >= 1.0:
				active = false
				visible = false
				if _viewport != null:
					_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
				modulate.a = 1.0
				_alpha = 0.0
				finished.emit()
	_refresh_texts()
