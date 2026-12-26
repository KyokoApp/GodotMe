extends Control
## The gear at the top right and its settings panel. The gear opens the panel; the panel
## covers the game and closes with its button. Every change applies at once and is saved.
signal back_requested

const GameSettings := preload("res://game/GameSettings.gd")
const GOLD := Color(0.96, 0.80, 0.36)
const QUALITY_NAMES := ["Rendah", "Sedang", "Tinggi"]
const FPS_NAMES := ["30 FPS", "60 FPS", "Tanpa batas"]

var player: Node
var _values: Dictionary = {}
var _gear: Button
var _backdrop: ColorRect
var _panel: PanelContainer
var _fps_label: Label
var _quality: OptionButton
var _sensitivity: HSlider
var _music: HSlider
var _sfx: HSlider
var _fps: OptionButton
var _show_fps: CheckButton

func _ready() -> void:
	name = "Settings"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_values = GameSettings.load_values()

	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.02, 0.03, 0.05, 0.45)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.visible = false
	add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _style(Color(0.05, 0.06, 0.08, 0.90), 28.0, GOLD, 1.5))
	_panel.custom_minimum_size = Vector2(560, 0)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.visible = false
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	_panel.add_child(column)
	var title := Label.new()
	title.text = "Pengaturan"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", GOLD)
	column.add_child(title)

	_quality = OptionButton.new()
	for item in QUALITY_NAMES:
		_quality.add_item(item)
	_quality.select(clampi(int(_values.quality), 0, 2))
	_quality.item_selected.connect(func(i: int) -> void: _changed("quality", i))
	_row(column, "Kualitas grafik", _quality)

	_sensitivity = _slider(column, "Sensitivitas kamera", 0.4, 2.0, 0.05, float(_values.sensitivity), func(v: float) -> void: _changed("sensitivity", v))
	_music = _slider(column, "Volume musik", 0.0, 1.0, 0.05, float(_values.music), func(v: float) -> void: _changed("music", v))
	_sfx = _slider(column, "Volume suara", 0.0, 1.0, 0.05, float(_values.sfx), func(v: float) -> void: _changed("sfx", v))

	_fps = OptionButton.new()
	for item in FPS_NAMES:
		_fps.add_item(item)
	_fps.select(clampi(int(_values.fps), 0, 2))
	_fps.item_selected.connect(func(i: int) -> void: _changed("fps", i))
	_row(column, "Batas FPS", _fps)

	_show_fps = CheckButton.new()
	_show_fps.button_pressed = bool(_values.show_fps)
	_show_fps.toggled.connect(func(on: bool) -> void: _changed("show_fps", on))
	_row(column, "Tampilkan FPS", _show_fps)

	var back := Button.new()
	back.text = "Kembali ke Peluncur"
	back.custom_minimum_size = Vector2(0, 46)
	back.pressed.connect(func() -> void: back_requested.emit())
	column.add_child(back)
	var close := Button.new()
	close.text = "Tutup"
	close.custom_minimum_size = Vector2(0, 46)
	close.pressed.connect(close_panel)
	column.add_child(close)
	# Pill buttons instead of plain boxes, in the panel's own soft style.
	for button in [back, close]:
		var pill := _style(Color(1, 1, 1, 0.07), 23.0, GOLD, 1.2)
		pill.content_margin_left = 16.0
		pill.content_margin_right = 16.0
		pill.content_margin_top = 4.0
		pill.content_margin_bottom = 4.0
		for state in ["normal", "hover", "pressed", "focus"]:
			button.add_theme_stylebox_override(state, pill)

	# The gear: a soft translucent disc with a gold rim and a white cog.
	_gear = Button.new()
	_gear.flat = true
	_gear.custom_minimum_size = Vector2(72, 72)
	_gear.anchor_left = 1.0
	_gear.anchor_right = 1.0
	_gear.offset_left = -147.0
	_gear.offset_right = -75.0
	_gear.offset_top = 34.0
	_gear.offset_bottom = 106.0
	_gear.draw.connect(_draw_gear)
	_gear.pressed.connect(open_panel)
	add_child(_gear)

	_fps_label = Label.new()
	_fps_label.anchor_left = 0.5
	_fps_label.anchor_right = 0.5
	_fps_label.offset_left = -60.0
	_fps_label.offset_right = 60.0
	_fps_label.offset_top = 12.0
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fps_label.add_theme_font_size_override("font_size", 18)
	_fps_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	_fps_label.visible = bool(_values.show_fps)
	_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fps_label)

	GameSettings.apply(_values, get_viewport())

func _process(_delta: float) -> void:
	if _fps_label.visible:
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()

func set_player(value: Node) -> void:
	player = value
	if player != null:
		player.set("look_sensitivity", float(_values.sensitivity))

func set_gear_visible(on: bool) -> void:
	_gear.visible = on
	if not on:
		close_panel()

func open_panel() -> void:
	_backdrop.visible = true
	_panel.visible = true
	if player != null:
		player.set("settings_open", true)

func close_panel() -> void:
	_backdrop.visible = false
	_panel.visible = false
	if player != null:
		player.set("settings_open", false)

func _changed(key: String, value: Variant) -> void:
	_values[key] = value
	if key == "sensitivity" and player != null:
		player.set("look_sensitivity", float(value))
	GameSettings.apply(_values, get_viewport())
	GameSettings.save(_values)
	if key == "show_fps":
		_fps_label.visible = bool(value)

func _row(column: VBoxContainer, text: String, control: Control) -> void:
	var line := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	control.custom_minimum_size = Vector2(230, 40)
	line.add_child(control)
	column.add_child(line)

func _slider(column: VBoxContainer, text: String, low: float, high: float, step: float, value: float, on_change: Callable) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(230, 40)
	slider.value_changed.connect(on_change)
	_row(column, text, slider)
	return slider

func _style(fill: Color, radius: float, edge: Color, width: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(int(radius))
	box.border_color = Color(edge, 0.6)
	box.set_border_width_all(int(width))
	box.set_content_margin_all(24)
	return box

func _draw_gear() -> void:
	var c := _gear.size * 0.5
	var r := minf(_gear.size.x, _gear.size.y) * 0.5 - 3.0
	_gear.draw_circle(c, r, Color(0.07, 0.09, 0.11, 0.42), true, -1.0, true)
	_gear.draw_arc(c, r - 1.0, 0.0, TAU, 64, Color(GOLD, 0.7), 1.6, true)
	for i in 8:
		var a := TAU * float(i) / 8.0
		_gear.draw_line(c + Vector2.from_angle(a) * r * 0.52, c + Vector2.from_angle(a) * r * 0.74, Color(1, 1, 1, 0.95), 4.0, true)
	_gear.draw_arc(c, r * 0.46, 0.0, TAU, 40, Color(1, 1, 1, 0.95), 2.4, true)
