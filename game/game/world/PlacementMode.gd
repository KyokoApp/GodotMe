extends Node3D
## Minecraft-style building placement. A piece assigned to the backpack's
## bottom hotbar shows a translucent hologram that follows the player on a
## strict 1 m grid (45-degree yaw steps), so walls meet roofs and floors
## tile exactly. The camera slides closer and frames her to the left. The
## hologram is blue while the spot is free and red when it would overlap a
## piece already standing there; confirm plants the real kit model (with
## collision) and spends one piece from the backpack. The hammer slot in
## the hotbar starts demolish mode instead: the piece in reach glows red
## and confirming smashes it away. Placed pieces persist in
## user://placed.cfg. Pieces are the shop kit GLBs in world/kitmodels/.

const STYLE = preload("res://game/characters/HudStyle.gd")
const MODEL_PATH := "res://game/world/kitmodels/shop_%s.glb"
const SAVE_PATH := "user://placed.cfg"
const FORWARD_DIST := 2.3
const GRID := 1.0
const ROTATE_STEPS := 8
const DEMOLISH_REACH := 2.2

const MODE_NONE := 0
const MODE_PLACE := 1
const MODE_DEMOLISH := 2

var player
var backpack

var _mode := MODE_NONE
var _active_id := ""
var _active_label := ""
var _ghost: Node3D
var _ghost_mat: StandardMaterial3D
var _bad_mat: StandardMaterial3D
var _base_cache: Dictionary = {}
var _aabb_cache: Dictionary = {}
var _rot_step := 0
var _valid := true
var _placed: Array = []
var _placed_nodes: Array = []
var _target: Node3D
var _ui: CanvasLayer
var _name_label: Label
var _hint_label: Label
var _confirm_btn: Button
var _rotate_btn: Button


func _ready() -> void:
	_ghost_mat = _make_ghost_mat(Color(0.35, 0.85, 1.0, 0.38))
	_bad_mat = _make_ghost_mat(Color(1.0, 0.28, 0.22, 0.48))
	_build_ui()
	_load_placed()
	_spawn_saved()


func _make_ghost_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	return mat


# ------------------------------------------------------------ public API ---

## Begin placing `item_id`, if the backpack still owns at least one.
func begin(item_id: String) -> bool:
	if item_id == "":
		return false
	if backpack != null and int(backpack.call("item_count", item_id)) <= 0:
		return false
	var base := _base_scene(item_id)
	if base == null:
		return false
	end_mode()
	_mode = MODE_PLACE
	_active_id = item_id
	_active_label = item_id.replace("_", " ").capitalize()
	_rot_step = 0
	_valid = true
	_ghost = base.duplicate() as Node3D
	_ghost.name = "Hologram"
	_apply_material(_ghost, _ghost_mat, true)
	add_child(_ghost)
	_update_ghost()
	_enter_mode_ui()
	return true


func begin_demolish() -> bool:
	end_mode()
	_mode = MODE_DEMOLISH
	_target = null
	_enter_mode_ui()
	_update_target()
	return true


func toggle_demolish() -> void:
	if _mode == MODE_DEMOLISH:
		end_mode()
	else:
		begin_demolish()


## Place the piece (or smash the target). Stays in the mode while pieces
## remain to place / targets remain to smash.
func confirm() -> bool:
	if _mode == MODE_DEMOLISH:
		return _confirm_demolish()
	if _mode != MODE_PLACE or _ghost == null or _active_id == "":
		return false
	if not _valid:
		return false
	if backpack != null and int(backpack.call("item_count", _active_id)) <= 0:
		end_mode()
		return false
	var spot := _ghost.global_position
	var yaw := _ghost.rotation.y
	var piece := _spawn_piece(_active_id, spot, yaw)
	if piece == null:
		return false
	if backpack != null:
		backpack.call("take_item", _active_id)
	_placed.append({"id": _active_id, "x": spot.x, "y": spot.y, "z": spot.z, "r": yaw})
	_placed_nodes.append(piece)
	_save_placed()
	if backpack == null or int(backpack.call("item_count", _active_id)) <= 0:
		end_mode()
	else:
		_update_ghost()
	return true


func _confirm_demolish() -> bool:
	if _target == null or not is_instance_valid(_target):
		return false
	var idx := _placed_nodes.find(_target)
	var piece := _target
	_target = null
	if idx >= 0:
		_placed.remove_at(idx)
		_placed_nodes.remove_at(idx)
		_save_placed()
	piece.queue_free()
	_update_target()
	return true


func cancel() -> void:
	end_mode()


func end_mode() -> void:
	_clear_highlight()
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	_mode = MODE_NONE
	_active_id = ""
	_target = null
	if player != null:
		player.set("placing", false)
		player.set("placement_cam", false)
	if _ui != null:
		_ui.visible = false
	_refresh_hammer()


func is_active() -> bool:
	return _mode != MODE_NONE


func is_demolishing() -> bool:
	return _mode == MODE_DEMOLISH


## Whether the hologram spot is free (placement) or a piece is in reach
## (demolish).
func is_valid() -> bool:
	return _valid if _mode == MODE_PLACE else _target != null


func current_item() -> String:
	return _active_id


func placed_count() -> int:
	return _placed.size()


func target_piece() -> Node3D:
	return _target


func rotate_step() -> void:
	if _mode != MODE_PLACE or _ghost == null:
		return
	_rot_step = (_rot_step + 1) % ROTATE_STEPS
	_update_ghost()


# -------------------------------------------------------------- hologram ---

func _process(_delta: float) -> void:
	if _mode == MODE_PLACE:
		_update_ghost()
	elif _mode == MODE_DEMOLISH:
		_update_target()


func _player_forward() -> Vector3:
	if player == null:
		return Vector3.FORWARD
	var yaw := float(player.get("_yaw"))
	return Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()


func _spot_ahead() -> Vector3:
	var fwd := _player_forward()
	var spot: Vector3 = player.global_position + fwd * FORWARD_DIST
	spot.x = roundf(spot.x / GRID) * GRID
	spot.z = roundf(spot.z / GRID) * GRID
	spot.y = _ground_y_at(spot)
	return spot


func _snapped_yaw(fwd: Vector3) -> float:
	var step := TAU / float(ROTATE_STEPS)
	var base_yaw := roundf((atan2(fwd.x, fwd.z) + PI) / step) * step
	return base_yaw + float(_rot_step) * step


func _update_ghost() -> void:
	if _ghost == null or player == null:
		return
	var fwd := _player_forward()
	_ghost.global_position = _spot_ahead()
	_ghost.rotation = Vector3(0.0, _snapped_yaw(fwd), 0.0)
	var free_spot := _spot_is_free()
	if free_spot != _valid:
		_valid = free_spot
		_apply_material(_ghost, _ghost_mat if _valid else _bad_mat, true)
		_name_label.text = _active_label + ("" if _valid else " — terhalang")


func _ground_y_at(spot: Vector3) -> float:
	var from := spot + Vector3.UP * 14.0
	var to := spot + Vector3.DOWN * 30.0
	var exclude: Array[RID] = []
	if player is CollisionObject3D:
		exclude.append((player as CollisionObject3D).get_rid())
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		return (hit.position as Vector3).y
	return (player as Node3D).global_position.y


## The hologram's world box against every standing piece's box (both
## shrunk a touch, so neighbours on the grid may touch but not overlap).
func _spot_is_free() -> bool:
	var box := _shrunk(_ghost.global_transform * _local_aabb(_active_id))
	for node in _placed_nodes:
		if is_instance_valid(node) and box.intersects(_shrunk(node.get_meta("aabb") as AABB)):
			return false
	return true


func _shrunk(box: AABB) -> AABB:
	var out := box
	var sx := minf(0.04, box.size.x * 0.2)
	var sy := minf(0.02, box.size.y * 0.2)
	var sz := minf(0.04, box.size.z * 0.2)
	out.position += Vector3(sx, sy, sz)
	out.size -= Vector3(sx, sy, sz) * 2.0
	return out


func _apply_material(node: Node, mat: Material, is_ghost := false) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if is_ghost and mat != null:
			mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_instance.material_override = mat
	for child in node.get_children():
		_apply_material(child, mat, is_ghost)


# -------------------------------------------------------------- demolish ---

func _update_target() -> void:
	if _mode != MODE_DEMOLISH or player == null:
		return
	var spot := _spot_ahead()
	var best: Node3D
	var best_dist := DEMOLISH_REACH
	for node in _placed_nodes:
		if not is_instance_valid(node):
			continue
		var d := _aabb_distance(node.get_meta("aabb") as AABB, spot)
		if d < best_dist:
			best = node as Node3D
			best_dist = d
	if best != _target:
		_clear_highlight()
		_target = best
		if _target != null:
			_apply_material(_target, _bad_mat)
			_name_label.text = "Hancurkan: %s" % _piece_label(_target)
		else:
			_name_label.text = "Hancurkan — dekatkan ke potongan"


func _piece_label(node: Node3D) -> String:
	var idx := _placed_nodes.find(node)
	if idx >= 0 and idx < _placed.size():
		var data := _placed[idx] as Dictionary
		return str(data.get("id", "")).replace("_", " ").capitalize()
	return node.name


func _clear_highlight() -> void:
	if _target != null and is_instance_valid(_target):
		_apply_material(_target, null)
	_target = null


func _aabb_distance(box: AABB, point: Vector3) -> float:
	var closest := Vector3(
		clampf(point.x, box.position.x, box.position.x + box.size.x),
		clampf(point.y, box.position.y, box.position.y + box.size.y),
		clampf(point.z, box.position.z, box.position.z + box.size.z))
	return closest.distance_to(point)


# --------------------------------------------------------------- pieces ----

func _base_scene(item_id: String) -> Node3D:
	if _base_cache.has(item_id):
		return _base_cache[item_id] as Node3D
	var path := MODEL_PATH % item_id
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_buffer(FileAccess.get_file_as_bytes(path), "", state)
	if error != OK:
		push_error("Model kit gagal dimuat: %s (%d)" % [path, error])
		return null
	var scene_node := document.generate_scene(state) as Node3D
	_base_cache[item_id] = scene_node
	return scene_node


func _local_aabb(item_id: String) -> AABB:
	if _aabb_cache.has(item_id):
		return _aabb_cache[item_id] as AABB
	var box := _accum_aabb(_base_scene(item_id), Transform3D.IDENTITY)
	_aabb_cache[item_id] = box
	return box


func _accum_aabb(node: Node, parent_t: Transform3D) -> AABB:
	var t := parent_t
	if node is Node3D:
		t = parent_t * (node as Node3D).transform
	var out := AABB(Vector3.ZERO, Vector3(-1.0, -1.0, -1.0))
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var own_box: AABB = t * mi.mesh.get_aabb()
			out = own_box if out.size.x < 0.0 else out.merge(own_box)
	for child in node.get_children():
		var child_box := _accum_aabb(child, t)
		if child_box.size.x >= 0.0:
			out = child_box if out.size.x < 0.0 else out.merge(child_box)
	return out


func _spawn_piece(item_id: String, pos: Vector3, yaw: float) -> Node3D:
	var base := _base_scene(item_id)
	if base == null:
		return null
	var piece := base.duplicate() as Node3D
	piece.name = "Placed_" + item_id
	add_child(piece)
	piece.global_position = pos
	piece.rotation = Vector3(0.0, yaw, 0.0)
	_add_collision(piece)
	piece.set_meta("aabb", _world_aabb(piece))
	return piece


func _world_aabb(root: Node3D) -> AABB:
	var out := AABB(Vector3.ZERO, Vector3(-1.0, -1.0, -1.0))
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.mesh != null:
				var box: AABB = mi.global_transform * mi.mesh.get_aabb()
				out = box if out.size.x < 0.0 else out.merge(box)
		for child in node.get_children():
			stack.append(child)
	return out


func _add_collision(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).create_trimesh_collision()
	for child in node.get_children():
		_add_collision(child)


func _load_placed() -> void:
	_placed.clear()
	_placed_nodes.clear()
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	var parsed = JSON.parse_string(str(cfg.get_value("placed", "data", "[]")))
	if parsed is Array:
		for entry in parsed:
			if entry is Dictionary and (entry as Dictionary).has("id"):
				_placed.append(entry)


func _save_placed() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("placed", "data", JSON.stringify(_placed))
	cfg.save(SAVE_PATH)


func _spawn_saved() -> void:
	for entry in _placed:
		var data := entry as Dictionary
		var pos := Vector3(
			float(data.get("x", 0.0)), float(data.get("y", 0.0)), float(data.get("z", 0.0)))
		var node := _spawn_piece(str(data.get("id", "")), pos, float(data.get("r", 0.0)))
		if node != null:
			_placed_nodes.append(node)


# ---------------------------------------------------------------- inputs ---

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT and _mode != MODE_NONE:
			confirm()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return
		if _mode == MODE_NONE:
			if key_event.keycode == KEY_F:
				toggle_demolish()
				get_viewport().set_input_as_handled()
			return
		match key_event.keycode:
			KEY_ESCAPE:
				cancel()
				get_viewport().set_input_as_handled()
			KEY_R:
				rotate_step()
				get_viewport().set_input_as_handled()
			KEY_F, KEY_ENTER, KEY_KP_ENTER:
				confirm()
				get_viewport().set_input_as_handled()


# -------------------------------------------------------------------- ui ---

func _enter_mode_ui() -> void:
	if player != null:
		player.set("placing", true)
		player.set("placement_cam", true)
	_ui.visible = true
	if _mode == MODE_PLACE:
		_name_label.text = _active_label
		_hint_label.text = "F / klik: pasang · R: putar · Esc: batal"
		_confirm_btn.text = "Pasang"
		_rotate_btn.visible = true
	else:
		_name_label.text = "Hancurkan — dekatkan ke potongan"
		_hint_label.text = "F / klik: hancurkan · Esc: batal"
		_confirm_btn.text = "Hancurkan"
		_rotate_btn.visible = false
	_refresh_hammer()


func _refresh_hammer() -> void:
	if backpack != null:
		backpack.call("refresh_hotbar_styles")


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.name = "PlacementUI"
	_ui.visible = false
	add_child(_ui)
	var font := STYLE.font()

	var box := VBoxContainer.new()
	box.name = "PlacementBox"
	box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -372.0
	box.offset_right = -16.0
	box.offset_top = -392.0
	box.offset_bottom = -300.0
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(box)

	_name_label = Label.new()
	_name_label.name = "PlacementName"
	_name_label.add_theme_font_override("font", font)
	_name_label.add_theme_font_size_override("font_size", 20)
	_name_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	_name_label.add_theme_color_override("font_shadow_color", Color(0.10, 0.07, 0.05, 0.85))
	_name_label.add_theme_constant_override("shadow_offset_x", 1)
	_name_label.add_theme_constant_override("shadow_offset_y", 1)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_name_label)

	_hint_label = Label.new()
	_hint_label.name = "PlacementHint"
	_hint_label.add_theme_font_override("font", font)
	_hint_label.add_theme_font_size_override("font_size", 14)
	_hint_label.add_theme_color_override("font_color", Color(0.92, 0.87, 0.78))
	_hint_label.add_theme_color_override("font_shadow_color", Color(0.10, 0.07, 0.05, 0.85))
	_hint_label.add_theme_constant_override("shadow_offset_x", 1)
	_hint_label.add_theme_constant_override("shadow_offset_y", 1)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_hint_label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)

	_rotate_btn = _make_button("Putar", "PlaceRotate", font)
	_rotate_btn.pressed.connect(rotate_step)
	row.add_child(_rotate_btn)
	var cancel_btn := _make_button("Batal", "PlaceCancel", font)
	cancel_btn.pressed.connect(cancel)
	row.add_child(cancel_btn)
	_confirm_btn = _make_button("Pasang", "PlaceConfirm", font)
	_confirm_btn.custom_minimum_size = Vector2(132, 52)
	_confirm_btn.pressed.connect(confirm)
	row.add_child(_confirm_btn)


func _make_button(text: String, node_name: String, font: Font) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(96, 52)
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.92))
	button.add_theme_color_override("font_pressed_color", Color(0.90, 0.82, 0.70))
	button.add_theme_stylebox_override("normal", _button_style(Color(0.32, 0.20, 0.13, 0.92)))
	button.add_theme_stylebox_override("hover", _button_style(Color(0.42, 0.27, 0.18, 0.95)))
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.24, 0.15, 0.10, 0.95)))
	button.add_theme_stylebox_override("focus", _button_style(Color(0.32, 0.20, 0.13, 0.0)))
	return button


func _button_style(bg: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = Color(0.78, 0.61, 0.42)
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.anti_aliasing = true
	return box


## The cached base scenes never enter the tree, so the engine would not
## free their meshes at quit (leaked pages/shaders on exit). Release the
## ghost, the placed pieces and the cache while the tree still tears down.
func _exit_tree() -> void:
	_clear_highlight()
	if _ghost != null:
		remove_child(_ghost)
		_ghost.free()
		_ghost = null
	_active_id = ""
	for child in get_children().duplicate():
		if child.name.begins_with("Placed_"):
			remove_child(child)
			child.free()
	for key in _base_cache.keys():
		(_base_cache[key] as Node).free()
	_base_cache.clear()
	_ghost_mat = null
	_bad_mat = null
	_placed.clear()
	_placed_nodes.clear()
