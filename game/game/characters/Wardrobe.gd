extends Control
## Character screen inspired by the character > dressing-room flow: a focused
## model preview, an explicit equipped choice, and an animated return to play.

class PersonIcon extends Control:
	func _draw() -> void:
		var ink := Color(0.94, 0.97, 0.98)
		draw_circle(Vector2(25, 16), 6.0, ink)
		draw_arc(Vector2(25, 38), 12, PI, TAU, 24, ink, 3.0, true)

var player: CharacterBody3D
var _button: Button
var _panel: Control
var _choices: VBoxContainer
var _caption: Label
var _outfit_buttons: Dictionary = {}
var _camera: Camera3D
var _world_camera: Camera3D
var _transitioning := false
var _opened := false
var _tween: Tween
var _hud_visibility: Dictionary = {}

func _ready() -> void:
	name = "Wardrobe"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_button = Button.new()
	_button.name = "OpenCharacter"
	_button.tooltip_text = "Karakter dan skin"
	_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_button.offset_left = -240
	_button.offset_right = -190
	_button.offset_top = 23
	_button.offset_bottom = 73
	_style_button(_button)
	add_child(_button)
	var icon := PersonIcon.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size = Vector2(50, 50)
	_button.add_child(icon)
	_button.pressed.connect(open_wardrobe)

	_panel = Control.new()
	_panel.name = "CharacterScreen"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.visible = false
	add_child(_panel)
	var title := Label.new()
	title.text = "KARAKTER  /  PENAMPILAN"
	title.position = Vector2(30, 24)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.98, 0.91, 0.76))
	_panel.add_child(title)
	var back := Button.new()
	back.name = "CloseCharacter"
	back.text = "Kembali"
	back.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	back.offset_left = -155
	back.offset_right = -25
	back.offset_top = 22
	back.offset_bottom = 72
	_style_button(back)
	_panel.add_child(back)
	back.pressed.connect(close_wardrobe)
	var scroll := ScrollContainer.new()
	scroll.name = "AppearanceScroll"
	scroll.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	scroll.offset_left = -280
	scroll.offset_right = -18
	scroll.offset_top = -275
	scroll.offset_bottom = 275
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	_choices = VBoxContainer.new()
	_choices.name = "SkinChoices"
	_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices.add_theme_constant_override("separation", 6)
	scroll.add_child(_choices)
	_caption = Label.new()
	_caption.text = "Pilih karakter dan outfit\nTersimpan di perangkat ini"
	_caption.add_theme_font_size_override("font_size", 16)
	_caption.add_theme_color_override("font_color", Color(0.98, 0.91, 0.76))
	_choices.add_child(_caption)
	for option in [["mannequin", "Mannequin"], ["male", "Base maskulin"], ["female", "Base feminin"]]:
		var b := Button.new()
		b.name = "Skin_" + option[0]
		b.set_meta("skin", option[0])
		b.text = option[1]
		b.custom_minimum_size = Vector2(220, 40)
		_style_button(b)
		_choices.add_child(b)
		b.pressed.connect(_select_skin.bind(option[0]))
	var heading := Label.new()
	heading.text = "OUTFIT  ·  ketuk untuk ganti / geser"
	heading.add_theme_font_size_override("font_size", 15)
	_choices.add_child(heading)
	for slot in ["body", "arms", "legs", "feet", "hood", "pauldrons", "bracers", "belts", "kneepads"]:
		var b := Button.new()
		b.name = "Outfit_" + slot
		b.custom_minimum_size = Vector2(220, 40)
		_style_button(b)
		_choices.add_child(b)
		_outfit_buttons[slot] = b
		b.pressed.connect(_cycle_outfit.bind(slot))
	var clear := Button.new()
	clear.name = "Outfit_Clear"
	clear.text = "Tanpa outfit"
	clear.custom_minimum_size = Vector2(220, 40)
	_style_button(clear)
	_choices.add_child(clear)
	clear.pressed.connect(_clear_outfit)
	_refresh_choices()

func _style_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.08, 0.11, 0.18, 0.86) if state != "hover" else Color(0.20, 0.24, 0.31, 0.95)
		style.border_color = Color(0.88, 0.93, 0.95, 0.6) if button == _button else Color(0.76, 0.65, 0.43, 0.9)
		style.set_border_width_all(1)
		style.set_corner_radius_all(18 if button == _button else 8)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color(0.98, 0.92, 0.79))
	button.add_theme_font_size_override("font_size", 18)

func _refresh_choices() -> void:
	if _choices == null or player == null:
		return
	for b in _choices.get_children():
		if b is Button and b.has_meta("skin"):
			var selected: bool = b.get_meta("skin") == player.selected_skin
			b.modulate = Color(1.0, 0.83, 0.48) if selected else Color.WHITE
			b.tooltip_text = "Dipakai" if selected else "Pakai penampilan ini"

	var labels := {"body": "Atasan", "arms": "Lengan", "legs": "Celana", "feet": "Sepatu", "hood": "Tudung", "pauldrons": "Pelindung bahu", "bracers": "Pelindung lengan", "belts": "Sabuk", "kneepads": "Pelindung lutut"}
	for slot in _outfit_buttons:
		var value: Variant = player.outfit_slots[slot]
		var desc := ""
		if slot in ["hood", "pauldrons", "bracers", "belts", "kneepads"]:
			desc = "Aktif" if value == true else "Mati"
		else:
			desc = {"none": "Belum dipakai", "peasant": "Peasant", "ranger": "Ranger"}.get(str(value), "—")
		_outfit_buttons[slot].text = "%s: %s" % [labels[slot], desc]
		_outfit_buttons[slot].disabled = player.selected_skin == "mannequin"

func _cycle_outfit(slot: String) -> void:
	if player.selected_skin == "mannequin":
		_caption.text = "Pilih base maskulin atau feminin dulu"
		return
	var slots: Dictionary = player.outfit_slots.duplicate()
	if str(slots.body) == "none":
		slots = {"body": "peasant", "arms": "peasant", "legs": "peasant", "feet": "peasant", "hood": false}
	elif slot in ["hood", "pauldrons", "bracers", "belts", "kneepads"]:
		slots[slot] = not bool(slots.get(slot, false))
	else:
		slots[slot] = "ranger" if slots[slot] == "peasant" else "peasant"
	if player.set_outfit_slots(slots):
		_caption.text = "Outfit dipakai\nTersimpan di perangkat ini"
	else:
		_caption.text = "Outfit gagal dimuat"
	_refresh_choices()

func _clear_outfit() -> void:
	if player.selected_skin != "mannequin":
		player.set_skin(player.selected_skin)
		_caption.text = "Outfit dilepas"
	_refresh_choices()

func _select_skin(skin: String) -> void:
	if player.set_skin(skin):
		_caption.text = "Penampilan dipakai\nTersimpan di perangkat ini"
	else:
		_caption.text = "Model gagal dimuat"
	_refresh_choices()

func open_wardrobe() -> void:
	if _transitioning or _opened or player == null:
		return
	_world_camera = player.get_node_or_null("CameraRig/SpringArm/Camera3D") as Camera3D
	if _world_camera == null:
		return
	_transitioning = true
	_opened = true
	_refresh_choices()
	player.set_wardrobe_open(true)
	_hud_visibility.clear()
	for sibling in get_parent().get_children():
		if sibling != self and sibling is CanvasItem:
			_hud_visibility[sibling] = sibling.visible
			sibling.visible = false
	_panel.visible = true
	_panel.modulate.a = 0.0
	_button.visible = false
	# Animate an independent camera; the player's orbit rig remains untouched.
	_camera = Camera3D.new()
	_camera.name = "WardrobeCamera"
	_camera.fov = 45
	player.get_parent().add_child(_camera)
	_camera.global_transform = _world_camera.global_transform
	_camera.current = true
	# Soft temporary fill makes the appearance legible without changing the world.
	var fill := OmniLight3D.new()
	fill.name = "PreviewFill"
	fill.light_color = Color(0.82, 0.87, 1.0)
	fill.light_energy = 1.2
	fill.omni_range = 7.0
	_camera.add_child(fill)
	var visual: Node3D = player.get_node("CharacterVisual")
	var target := player.global_position + Vector3.UP * 1.0
	var front := visual.global_basis * Vector3(0, 0, 1)
	front.y = 0
	front = front.normalized()
	var desired := Transform3D(Basis.IDENTITY, target + front * 3.6 + Vector3.UP * 0.15).looking_at(target, Vector3.UP)
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_camera, "global_transform", desired, 0.55)
	_tween.tween_property(_panel, "modulate:a", 1.0, 0.45)
	await _tween.finished
	_transitioning = false

func close_wardrobe() -> void:
	if _transitioning or not _opened:
		return
	_transitioning = true
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_camera, "global_transform", _world_camera.global_transform, 0.45)
	_tween.tween_property(_panel, "modulate:a", 0.0, 0.35)
	await _tween.finished
	_world_camera.current = true
	_camera.queue_free()
	_panel.visible = false
	_button.visible = true
	for sibling in _hud_visibility:
		if is_instance_valid(sibling):
			sibling.visible = _hud_visibility[sibling]
	_hud_visibility.clear()
	player.set_wardrobe_open(false)
	_opened = false
	_transitioning = false

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and _opened:
		close_wardrobe()
		get_viewport().set_input_as_handled()
