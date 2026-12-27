extends Node3D
## Minecraft-style building placement. A piece assigned to the backpack's
## bottom hotbar shows a translucent hologram that follows the player; the
## camera slides closer and frames her to the left so the piece and the
## ground under it stay in view. Confirm plants the real kit model (with
## collision) and spends one piece from the backpack; placed pieces persist
## in user://placed.cfg. Pieces are the shop kit GLBs in world/kitmodels/.

const STYLE = preload("res://game/characters/HudStyle.gd")
const MODEL_PATH := "res://game/world/kitmodels/shop_%s.glb"
const SAVE_PATH := "user://placed.cfg"
const FORWARD_DIST := 2.3
const ROTATE_STEPS := 8
const SIDE_OFFSET := 0.85

var player
var backpack

var _active_id := ""
var _ghost: Node3D
var _ghost_mat: StandardMaterial3D
var _base_cache: Dictionary = {}
var _rot_step := 0
var _placed: Array = []
var _ui: CanvasLayer
var _name_label: Label


func _ready() -> void:
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.albedo_color = Color(0.35, 0.85, 1.0, 0.38)
	_build_ui()
	_load_placed()
	_spawn_saved()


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
	end_placement()
	_active_id = item_id
	_rot_step = 0
	_ghost = base.duplicate() as Node3D
	_ghost.name = "Hologram"
	_apply_ghost(_ghost)
	add_child(_ghost)
	_update_ghost()
	if player != null:
		player.set("placing", true)
		player.set("placement_cam", true)
	_ui.visible = true
	_name_label.text = item_id.replace("_", " ").capitalize()
	return true


## Plant the piece at the hologram. Stays in placement mode while pieces
## remain, so a row of fences or wall panels goes down one confirm at a time.
func confirm() -> bool:
	if _ghost == null or _active_id == "":
		return false
	if backpack != null and int(backpack.call("item_count", _active_id)) <= 0:
		end_placement()
		return false
	var spot := _ghost.global_position
	var yaw := _ghost.rotation.y
	_spawn_piece(_active_id, spot, yaw)
	if backpack != null:
		backpack.call("take_item", _active_id)
	_placed.append({"id": _active_id, "x": spot.x, "y": spot.y, "z": spot.z, "r": yaw})
	_save_placed()
	if backpack == null or int(backpack.call("item_count", _active_id)) <= 0:
		end_placement()
	else:
		_update_ghost()
	return true


func cancel() -> void:
	end_placement()


func end_placement() -> void:
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	_active_id = ""
	if player != null:
		player.set("placing", false)
		player.set("placement_cam", false)
	if _ui != null:
		_ui.visible = false


func is_active() -> bool:
	return _ghost != null


func current_item() -> String:
	return _active_id


func placed_count() -> int:
	return _placed.size()


func rotate_step() -> void:
	if _ghost == null:
		return
	_rot_step = (_rot_step + 1) % ROTATE_STEPS
	_update_ghost()


# -------------------------------------------------------------- hologram ---

func _process(_delta: float) -> void:
	if _ghost != null:
		_update_ghost()


func _player_forward() -> Vector3:
	if player == null:
		return Vector3.FORWARD
	var yaw := float(player.get("_yaw"))
	return Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()


func _update_ghost() -> void:
	if _ghost == null or player == null:
		return
	var fwd := _player_forward()
	var spot: Vector3 = player.global_position + fwd * FORWARD_DIST
	spot.y = _ground_y(spot)
	_ghost.global_position = spot
	var yaw := atan2(fwd.x, fwd.z) + PI + float(_rot_step) * TAU / float(ROTATE_STEPS)
	_ghost.rotation = Vector3(0.0, yaw, 0.0)


func _ground_y(spot: Vector3) -> float:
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


func _apply_ghost(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_instance.material_override = _ghost_mat
	for child in node.get_children():
		_apply_ghost(child)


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
	return piece


func _add_collision(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).create_trimesh_collision()
	for child in node.get_children():
		_add_collision(child)


func _load_placed() -> void:
	_placed.clear()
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


## The cached base scenes never enter the tree, so the engine would not
## free their meshes at quit (leaked pages/shaders on exit). Release the
## ghost, the placed pieces and the cache while the tree still tears down.
func _exit_tree() -> void:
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
	_placed.clear()


func _spawn_saved() -> void:
	for entry in _placed:
		var data := entry as Dictionary
		var pos := Vector3(
			float(data.get("x", 0.0)), float(data.get("y", 0.0)), float(data.get("z", 0.0)))
		_spawn_piece(str(data.get("id", "")), pos, float(data.get("r", 0.0)))


# ---------------------------------------------------------------- inputs ---

func _unhandled_input(event: InputEvent) -> void:
	if _ghost == null:
		return
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			confirm()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if not key_event.pressed or key_event.echo:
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

	var hint := Label.new()
	hint.text = "F / klik: pasang · R: putar · Esc: batal"
	hint.add_theme_font_override("font", font)
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.92, 0.87, 0.78))
	hint.add_theme_color_override("font_shadow_color", Color(0.10, 0.07, 0.05, 0.85))
	hint.add_theme_constant_override("shadow_offset_x", 1)
	hint.add_theme_constant_override("shadow_offset_y", 1)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(hint)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)

	var rotate_btn := _make_button("Putar", "PlaceRotate", font)
	rotate_btn.pressed.connect(rotate_step)
	row.add_child(rotate_btn)
	var cancel_btn := _make_button("Batal", "PlaceCancel", font)
	cancel_btn.pressed.connect(cancel)
	row.add_child(cancel_btn)
	var confirm_btn := _make_button("Pasang", "PlaceConfirm", font)
	confirm_btn.custom_minimum_size = Vector2(132, 52)
	confirm_btn.pressed.connect(confirm)
	row.add_child(confirm_btn)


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
