extends Control
## Character screen inspired by the character > dressing-room flow: a focused
## model preview, an explicit equipped choice, and an animated return to play.

const STYLE := preload("res://game/characters/HudStyle.gd")

class PersonIcon extends Control:
	func _draw() -> void:
		var ink := STYLE.WHITE
		draw_arc(Vector2(25, 14), 5.0, 0.0, TAU, 24, ink, 2.5, true)
		draw_arc(Vector2(25, 32), 9.5, PI, TAU, 24, ink, 2.5, true)

var player: CharacterBody3D
var _button: Button
var _face: Font
var _panel: Control
var _choices: VBoxContainer
var _caption: Label
var _camera: Camera3D
var _world_camera: Camera3D
var _transitioning := false
var _opened := false
var _tween: Tween
var _hud_visibility: Dictionary = {}
var _mannequin: Label
var _character_buttons: Dictionary = {}

func _ready() -> void:
	name = "Wardrobe"
	_face = STYLE.font()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_button = Button.new()
	_button.name = "OpenCharacter"
	_button.tooltip_text = "Karakter"
	_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_button.custom_minimum_size = Vector2(48, 48)
	_button.offset_left = -128
	_button.offset_right = -80
	_button.offset_top = 16
	_button.offset_bottom = 64
	# Dressed like the gear and axe buttons beside it: same terracotta
	# plate, same 48 x 48 size, so the row reads as one family.
	STYLE.dress_rpg(_button, _face, 17)
	add_child(_button)
	var icon := PersonIcon.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.anchor_left = 0.5
	icon.anchor_right = 0.5
	icon.anchor_top = 0.5
	icon.anchor_bottom = 0.5
	icon.offset_left = -25.0
	icon.offset_right = 25.0
	icon.offset_top = -20.0
	icon.offset_bottom = 20.0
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
	title.add_theme_font_override("font", _face)
	title.add_theme_color_override("font_color", STYLE.WHITE)
	_on_plate(title)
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
	_choices = VBoxContainer.new()
	_choices.name = "SkinChoices"
	_choices.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_choices.offset_left = -245
	_choices.offset_right = -25
	_choices.offset_top = -50
	_choices.offset_bottom = 50
	_panel.add_child(_choices)
	_caption = Label.new()
	_caption.text = "PENAMPILAN"
	_caption.add_theme_font_size_override("font_size", 16)
	_caption.add_theme_font_override("font", _face)
	_caption.add_theme_color_override("font_color", STYLE.WHITE)
	_on_plate(_caption)
	_choices.add_child(_caption)
	var mannequin := Label.new()
	mannequin.name = "MannequinOnly"
	mannequin.text = "Zhao  ·  Dipakai"
	mannequin.add_theme_font_size_override("font_size", 18)
	mannequin.add_theme_font_override("font", _face)
	mannequin.add_theme_color_override("font_color", STYLE.WHITE)
	_on_plate(mannequin)
	_choices.add_child(mannequin)
	_mannequin = mannequin
	for spec in [["zhao", "Zhao", "CharacterZhao"], ["maid", "Maid", "CharacterMaid"], ["miyabi", "Miyabi", "CharacterMiyabi"]]:
		var pick := Button.new()
		pick.name = spec[2]
		pick.text = spec[1]
		pick.custom_minimum_size = Vector2(200, 44)
		_style_button(pick)
		var char_id: String = spec[0]
		pick.pressed.connect(func() -> void: _choose_character(char_id))
		_choices.add_child(pick)
		_character_buttons[char_id] = pick

# White words need a dark plate over grass and clouds.
func _on_plate(label: Label) -> void:
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(STYLE.BLACK, 0.8)
	plate.skew = Vector2(0.28, 0.0)
	plate.content_margin_left = 16.0
	plate.content_margin_right = 16.0
	plate.content_margin_top = 4.0
	plate.content_margin_bottom = 4.0
	label.add_theme_stylebox_override("normal", plate)
	label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

func _style_button(button: Button) -> void:
	STYLE.dress(button, _face, 18)

func _choose_character(id: String) -> void:
	if player == null or not player.has_method("set_character"):
		return
	player.call("set_character", id)
	_refresh_character_buttons()


func _refresh_character_buttons() -> void:
	var current := "zhao"
	if player != null and player.get("character_id") != null:
		current = String(player.get("character_id"))
	var titles := {"zhao": "Zhao", "maid": "Maid", "miyabi": "Miyabi"}
	if _mannequin != null:
		_mannequin.text = "%s  ·  Dipakai" % String(titles.get(current, "Zhao"))
	for id in _character_buttons.keys():
		(_character_buttons[id] as Button).disabled = String(id) == current


func open_wardrobe() -> void:
	if _transitioning or _opened or player == null or player.get("ride") != null:
		return
	_world_camera = player.get_node_or_null("CameraRig/SpringArm/Camera3D") as Camera3D
	if _world_camera == null:
		return
	_transitioning = true
	_opened = true
	_refresh_character_buttons()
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
	var target := player.global_position + Vector3.UP * 0.65
	var front := visual.global_basis * Vector3(0, 0, 1)
	front.y = 0
	front = front.normalized()
	var desired := Transform3D(Basis.IDENTITY, target + front * 2.35 + Vector3.UP * 0.10).looking_at(target, Vector3.UP)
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
