extends Control
class_name RpgLoadingScreen
## Loading veil for Re - Traveller: the train runs endlessly past the
## camera (a small 3D scene in its own world: the railway's train model
## standing on the rails while sleepers, trees and rocks scroll by, so
## the gerbong looks forever on the move). Gameplay UI and Zhao stay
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
const SCROLL_SPEED := 6.5
const SCROLL_SPAN := 90.0

const INFO_LINES := [
	"Baru di 0.5.120:",
	"- Menu Toko Lavender kini 11 hidangan",
"- Dermaga dan kapal feri pindah ke barat daya",
	"- Atap rumah dan toko dirapikan",
	"- Layar muat baru: kereta berjalan",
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
var _scroll_nodes: Array = []
var _train_node: Node3D = null
var _train_framed: bool = false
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


func _node_aabb(node: Node3D, parent_xf: Transform3D) -> AABB:
	var xf := parent_xf * node.transform
	var result := AABB()
	var first := true
	if node is MeshInstance3D:
		var local := (node as MeshInstance3D).get_aabb()
		result = xf * local
		first = false
	for child in node.get_children():
		if child is Node3D:
			var ca := _node_aabb(child as Node3D, xf)
			if ca.size.length() > 0.0:
				result = ca if first else result.merge(ca)
				first = false
	return result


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
	# Sleepers, trees, rocks and bushes stream past and wrap around,
	# which is what makes the standing train look forever in motion.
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
		_scroll_nodes.append(sl)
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
		[32.0, -5.2, 1.05], [41.0, -6.8, 1.2],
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
		_scroll_nodes.append(tree)
	for spec in [[-36.0, -2.6], [-16.0, -2.9], [3.0, -2.5], [19.0, -3.0], [37.0, -2.6]]:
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
		_scroll_nodes.append(rock)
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
		_scroll_nodes.append(bush)
	# Far hills stand still (parallax handled by their size).
	var hill_mat := StandardMaterial3D.new()
	hill_mat.albedo_color = Color(0.52, 0.66, 0.58)
	hill_mat.roughness = 1.0
	for spec in [[-26.0, -24.0, 9.0], [2.0, -28.0, 12.0], [30.0, -23.0, 8.0]]:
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
	_train_node = _load_model_buffer(TRAIN_PATH)
	if _train_node != null:
		_viewport.add_child(_train_node)


func _paint_train() -> void:
	# Flat railway colours per named part (the GLB ships vertex
	# colours that blow out to white under this scene's sun).
	var palette := {
		"Loco": Color(0.16, 0.20, 0.24),
		"Tender": Color(0.16, 0.20, 0.24),
		"Coach": Color(0.62, 0.20, 0.16),
		"CoachInside": Color(0.45, 0.30, 0.20),
		"CoachGlass": Color(0.55, 0.75, 0.82),
	}
	var stack: Array = [_train_node]
	while not stack.is_empty():
		var cur: Node3D = stack.pop_back()
		if cur is MeshInstance3D:
			var inst := cur as MeshInstance3D
			for key in palette.keys():
				if String(cur.name).begins_with(String(key)):
					var mat := StandardMaterial3D.new()
					mat.albedo_color = palette[key]
					mat.vertex_color_use_as_albedo = false
					mat.roughness = 0.55
					if String(key) == "CoachGlass":
						mat.albedo_color.a = 0.35
						mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					inst.material_override = mat
					break
		for ch in cur.get_children():
			if ch is Node3D:
				stack.append(ch)


func _frame_train() -> void:
	_train_framed = true
	if _train_node == null:
		return
	# The model rides in its own track and carries fitted windows;
	# our sleepers/rails below do that job and the leaves read as
	# stains at this size, so hide those two fitted nodes.
	for hide_name in ["Track", "TrackFar", "Leaf", "LeafGlass"]:
		var hide_node := _train_node.find_child(hide_name, true, false) as Node3D
		if hide_node != null:
			hide_node.visible = false
	# The GLB's vertex colours are baked per-mesh for the world
# shadow side, but in this little sun they wash out to blank
	# white, so give each named part its flat railway colour.
	_paint_train()
	var raw := _node_aabb(_train_node, Transform3D.IDENTITY)
	if raw.size.length() <= 0.0:
		return
	if raw.size.z > raw.size.x:
		_train_node.rotation.y = PI * 0.5
	var local := _node_aabb(_train_node, Transform3D.IDENTITY)
	var cam := Camera3D.new()
	cam.name = "TrainCamera"
	cam.fov = 45.0
	cam.current = true
	var center := local.get_center()
	# Sit the train on the rails, a little right of centre so the left
	# text side stays clear.
	_train_node.position += Vector3(4.0 - center.x, 0.20 - local.position.y, -center.z)
	local = _node_aabb(_train_node, Transform3D.IDENTITY)
	center = local.get_center()
	var tan_h := tan(deg_to_rad(cam.fov * 0.5)) * (1280.0 / 720.0)
	var dist := (local.size.x * 0.5 + 3.0) / maxf(tan_h, 0.05)
	cam.position = Vector3(center.x, center.y + local.size.y * 0.18, -center.z + dist + local.size.z * 0.5)
	_viewport.add_child(cam)
	cam.look_at(Vector3(center.x - 1.2, center.y, center.z), Vector3.UP)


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
	if not _train_framed:
		_frame_train()
	_elapsed += delta
	var step := delta * SCROLL_SPEED
	for node in _scroll_nodes:
		var n3 := node as Node3D
		if n3 != null:
			n3.position.x += step
			if n3.position.x > SCROLL_SPAN * 0.5:
				n3.position.x -= SCROLL_SPAN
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
