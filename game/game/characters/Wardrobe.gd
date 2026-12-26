extends Control
## Character screen inspired by the character > dressing-room flow: a focused
## model preview, an explicit equipped choice, and an animated return to play.

const STYLE := preload("res://game/characters/HudStyle.gd")
const GOLD := Color(0.96, 0.80, 0.36)

class PersonIcon extends Control:
	# The soft disc the settings gear uses, with the same little figure inside:
	# the character button is a circle now, not a small black box.
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		if r <= 4.0:
			return
		draw_circle(c + Vector2(1.5, 2.5), r, Color(0.0, 0.0, 0.05, 0.22), true, -1.0, true)
		draw_circle(c, r, Color(0.10, 0.13, 0.16, 0.42), true, -1.0, true)
		draw_arc(c, r - 1.0, 0.0, TAU, 64, Color(GOLD, 0.7), 1.6, true)
		var ink := STYLE.WHITE
		var thick := maxf(r * 0.09, 1.5)
		draw_arc(c + Vector2(0.0, -r * 0.28), r * 0.24, 0.0, TAU, 24, ink, thick, true)
		draw_arc(c + Vector2(0.0, r * 0.08), r * 0.42, PI, TAU, 24, ink, thick, true)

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

func _ready() -> void:
	name = "Wardrobe"
	_face = STYLE.font()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_button = Button.new()
	_button.name = "OpenCharacter"
	_button.tooltip_text = "Karakter"
	_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_button.offset_left = -223
	_button.offset_right = -159
	_button.offset_top = 34
	_button.offset_bottom = 98
	_button.flat = true
	_button.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "focus"]:
		_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_child(_button)
	var icon := PersonIcon.new()
	icon.name = "CharacterIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	STYLE.dress_rpg(button, _face, 18)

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
