extends Control
## The character screen: a cream card with one row per character - her portrait,
## her name and what she fights with - and a single button to wear her. The body,
## its clips, the portrait on the HP banner and the medallion all follow the
## choice at once. The icon in the top right corner opens it.

const STYLE := preload("res://game/characters/HudStyle.gd")
const HUD_ART := "res://game/hud/icons/"
const CREAM := Color(0.965, 0.930, 0.855)
const CREAM_DEEP := Color(0.905, 0.855, 0.745)
const INK := Color(0.235, 0.196, 0.145)
const INK_SOFT := Color(0.430, 0.368, 0.290)
const GOLD := Color(0.812, 0.647, 0.286)
const GOLD_LIGHT := Color(0.949, 0.831, 0.541)
# Where the HUD draws this icon (same place as TouchOverlay.CHARACTER_CENTER).
const ICON_CENTER := Vector2(1830.0, 52.0)
const ICON_SIZE := 58.0

var player: CharacterBody3D
var _button: Button
var _face: Font
var _panel: Control
var _cards: VBoxContainer
var _camera: Camera3D
var _world_camera: Camera3D
var _transitioning := false
var _opened := false
var _tween: Tween
var _hud_visibility: Dictionary = {}


func _ready() -> void:
	name = "Wardrobe"
	_face = STYLE.font()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_button = Button.new()
	_button.name = "OpenCharacter"
	_button.tooltip_text = "Karakter"
	_button.flat = true
	_button.focus_mode = Control.FOCUS_NONE
	_button.anchor_left = 1.0
	_button.anchor_right = 1.0
	var half: float = ICON_SIZE / 3.0 # On the 1280x720 canvas the mockup is drawn at 2/3.
	_button.offset_left = -(1920.0 - ICON_CENTER.x) / 1.5 - half
	_button.offset_right = _button.offset_left + half * 2.0
	_button.offset_top = ICON_CENTER.y / 1.5 - half
	_button.offset_bottom = _button.offset_top + half * 2.0
	_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for state in ["normal", "hover", "pressed"]:
		var box := StyleBoxEmpty.new()
		_button.add_theme_stylebox_override(state, box)
	add_child(_button)
	var icon := TextureRect.new()
	icon.name = "CharacterIcon"
	icon.texture = _art("icon_character")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.modulate = Color(0.15, 0.12, 0.09, 0.86)
	_button.add_child(icon)
	_button.pressed.connect(open_wardrobe)

	_panel = Control.new()
	_panel.name = "CharacterScreen"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.visible = false
	add_child(_panel)
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.05, 0.04, 0.45)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(shade)
	var card := PanelContainer.new()
	card.name = "CharacterCard"
	card.add_theme_stylebox_override("panel", _card_style())
	card.custom_minimum_size = Vector2(680, 0)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	card.add_child(column)
	var head := HBoxContainer.new()
	var title := Label.new()
	title.text = "Karakter"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	column.add_child(head)
	_cards = VBoxContainer.new()
	_cards.name = "CharacterRows"
	_cards.add_theme_constant_override("separation", 10)
	column.add_child(_cards)
	var back := Button.new()
	back.name = "CloseCharacter"
	back.text = "Kembali"
	back.custom_minimum_size = Vector2(0, 50)
	_dress(back, 19)
	back.pressed.connect(close_wardrobe)
	column.add_child(back)


func _row(id: String, info: Dictionary) -> Control:
	var row := PanelContainer.new()
	row.name = "Row_" + id
	var box := StyleBoxFlat.new()
	box.bg_color = Color(CREAM_DEEP, 0.55)
	box.set_corner_radius_all(18)
	box.set_content_margin_all(12)
	box.border_color = Color(GOLD, 0.35 if id != player.character_id else 0.95)
	box.set_border_width_all(2 if id == player.character_id else 1)
	row.add_theme_stylebox_override("panel", box)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	row.add_child(line)
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2(96, 96)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture = _picture(str(info.get("card", "")))
	line.add_child(picture)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	line.add_child(words)
	var name := Label.new()
	name.text = str(info.get("name", id))
	name.add_theme_font_size_override("font_size", 24)
	name.add_theme_color_override("font_color", INK)
	words.add_child(name)
	var blurb := Label.new()
	blurb.text = str(info.get("blurb", ""))
	blurb.add_theme_font_size_override("font_size", 17)
	blurb.add_theme_color_override("font_color", INK_SOFT)
	words.add_child(blurb)
	var pick := Button.new()
	pick.name = "Wear_" + id
	pick.text = "Dipakai" if id == player.character_id else "Pakai"
	pick.disabled = id == player.character_id
	pick.custom_minimum_size = Vector2(132, 48)
	pick.focus_mode = Control.FOCUS_NONE
	_dress(pick, 19)
	pick.pressed.connect(func() -> void: _wear(id))
	line.add_child(pick)
	return row


func _wear(id: String) -> void:
	if player == null:
		return
	if not player.set_character(id):
		return
	_refresh()
	# The preview camera keeps framing her from her new front.
	_aim_camera(0.45)


func _refresh() -> void:
	for child in _cards.get_children():
		child.queue_free()
	for id: String in player.CHARACTERS:
		_cards.add_child(_row(id, player.CHARACTERS[id]))


func _card_style() -> StyleBoxFlat:
	var card := StyleBoxFlat.new()
	card.bg_color = Color(CREAM, 0.985)
	card.set_corner_radius_all(26)
	card.border_color = Color(GOLD_LIGHT, 0.9)
	card.set_border_width_all(2)
	card.shadow_color = Color(0.05, 0.04, 0.03, 0.35)
	card.shadow_size = 18
	card.set_content_margin_all(26)
	return card


func _dress(button: Button, font_size: int) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(CREAM_DEEP, 0.9)
	normal.set_corner_radius_all(16)
	normal.content_margin_left = 16.0
	normal.content_margin_right = 16.0
	normal.content_margin_top = 8.0
	normal.content_margin_bottom = 8.0
	normal.border_color = Color(GOLD, 0.5)
	normal.set_border_width_all(1)
	var hot := normal.duplicate() as StyleBoxFlat
	hot.bg_color = Color(0.945, 0.905, 0.815)
	hot.border_color = Color(GOLD, 0.9)
	var down := normal.duplicate() as StyleBoxFlat
	down.bg_color = GOLD
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box: StyleBoxFlat = normal
		if state == "hover":
			box = hot
		elif state == "pressed":
			box = down
		elif state == "disabled":
			box = normal.duplicate() as StyleBoxFlat
			box.bg_color = Color(GOLD, 0.35)
		button.add_theme_stylebox_override(state, box)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, INK)
	button.add_theme_color_override("font_pressed_color", Color(0.24, 0.18, 0.08))
	button.add_theme_font_size_override("font_size", font_size)


func _art(name: String) -> Texture2D:
	if not FileAccess.file_exists(HUD_ART + name + ".png"):
		return null
	var image := Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(HUD_ART + name + ".png")) != OK:
		return null
	return ImageTexture.create_from_image(image)


func _picture(path: String) -> Texture2D:
	if path.is_empty() or not FileAccess.file_exists(path):
		return null
	var image := Image.new()
	var data := FileAccess.get_file_as_bytes(path)
	var ok: int = image.load_webp_from_buffer(data) if path.ends_with(".webp") else image.load_png_from_buffer(data)
	if ok != OK:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func open_wardrobe() -> void:
	if _transitioning or _opened or player == null or player.get("ride") != null:
		return
	_world_camera = player.get_node_or_null("CameraRig/SpringArm/Camera3D") as Camera3D
	if _world_camera == null:
		return
	_transitioning = true
	_opened = true
	player.set_wardrobe_open(true)
	_hud_visibility.clear()
	for sibling in get_parent().get_children():
		if sibling != self and sibling is CanvasItem:
			_hud_visibility[sibling] = sibling.visible
			sibling.visible = false
	_refresh()
	_panel.visible = true
	_panel.modulate.a = 0.0
	_button.visible = false
	_camera = Camera3D.new()
	_camera.name = "WardrobeCamera"
	_camera.fov = 42
	player.get_parent().add_child(_camera)
	_camera.global_transform = _world_camera.global_transform
	_camera.current = true
	var fill := OmniLight3D.new()
	fill.name = "PreviewFill"
	fill.light_color = Color(0.86, 0.90, 1.0)
	fill.light_energy = 1.3
	fill.omni_range = 7.0
	_camera.add_child(fill)
	_aim_camera(0.55)
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_panel, "modulate:a", 1.0, 0.35)
	await _tween.finished
	_transitioning = false


func _aim_camera(time: float) -> void:
	if not is_instance_valid(_camera) or player == null:
		return
	var visual: Node3D = player.get_node("CharacterVisual")
	var target := player.global_position + Vector3.UP * 0.85
	var front := visual.global_basis * Vector3(0, 0, 1)
	front.y = 0
	front = front.normalized()
	var desired := Transform3D(Basis.IDENTITY, target + front * 2.6 + Vector3.UP * 0.06).looking_at(target, Vector3.UP)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_camera, "global_transform", desired, time)


func close_wardrobe() -> void:
	if _transitioning or not _opened:
		return
	_transitioning = true
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_camera, "global_transform", _world_camera.global_transform, 0.4)
	_tween.tween_property(_panel, "modulate:a", 0.0, 0.3)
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
