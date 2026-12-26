extends Control
## The gear at the top right and the cream settings card it opens. Every row is
## live: it applies at once and is saved to user://settings.cfg. Sliders and
## toggles are round, the card is warm cream with gold accents, and the gear is
## drawn in the same soft grade as the rest of the HUD.

signal back_requested

const GameSettings := preload("res://game/GameSettings.gd")
const HUD := preload("res://game/characters/HudStyle.gd")

const CREAM := Color(0.965, 0.930, 0.855)
const CREAM_DEEP := Color(0.905, 0.855, 0.745)
const INK := Color(0.235, 0.196, 0.145)
const INK_SOFT := Color(0.430, 0.368, 0.290)
const GOLD := Color(0.812, 0.647, 0.286)
const GOLD_LIGHT := Color(0.949, 0.831, 0.541)
const QUALITY_NAMES := ["Rendah", "Sedang", "Tinggi"]
const FPS_NAMES := ["30", "60", "Tanpa batas"]

var player: Node
var _values: Dictionary = {}
var _gear: Button
var _backdrop: ColorRect
var _panel: PanelContainer
var _fps_label: Label
var _sensitivity: HSlider
var _music: HSlider
var _sfx: HSlider
var _quality: Array[Button] = []
var _fps: Array[Button] = []
var _show_fps: CheckButton
var _knob: Texture2D
var _tick: Texture2D


func _ready() -> void:
	name = "Settings"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_values = GameSettings.load_values()
	_knob = _round_texture(72, GOLD_LIGHT, GOLD)
	_tick = _round_texture(28, CREAM, CREAM_DEEP)

	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.06, 0.05, 0.04, 0.52)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.visible = false
	add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.name = "SettingsCard"
	_panel.add_theme_stylebox_override("panel", _card())
	_panel.custom_minimum_size = Vector2(760, 0)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.visible = false
	add_child(_panel)
	var column := VBoxContainer.new()
	column.name = "Rows"
	column.add_theme_constant_override("separation", 12)
	_panel.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	column.add_child(head)
	var title := Label.new()
	title.text = "Pengaturan"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", INK)
	head.add_child(title)
	var rule := Control.new()
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.custom_minimum_size = Vector2(0, 20)
	rule.draw.connect(func() -> void:
		var y := rule.size.y * 0.62
		rule.draw_line(Vector2(0, y), Vector2(rule.size.x, y), Color(GOLD, 0.55), 2.0, true))
	head.add_child(rule)
	var close := Button.new()
	close.name = "CloseSettings"
	close.text = "Tutup"
	close.custom_minimum_size = Vector2(126, 46)
	_dress(close, 18)
	close.pressed.connect(close_panel)
	head.add_child(close)

	_quality = _choices(column, "Kualitas grafik", QUALITY_NAMES, int(_values.quality), func(i: int) -> void: _changed("quality", i))
	_sensitivity = _slider(column, "Sensitivitas kamera", 0.4, 2.0, 0.05, float(_values.sensitivity), "%0.2f", func(v: float) -> void: _changed("sensitivity", v))
	_music = _slider(column, "Volume musik", 0.0, 1.0, 0.05, float(_values.music), "%d%%", func(v: float) -> void: _changed("music", v), 100.0)
	_sfx = _slider(column, "Volume suara", 0.0, 1.0, 0.05, float(_values.sfx), "%d%%", func(v: float) -> void: _changed("sfx", v), 100.0)
	_fps = _choices(column, "Batas FPS", FPS_NAMES, int(_values.fps), func(i: int) -> void: _changed("fps", i))
	_show_fps = _toggle(column, "Tampilkan FPS", bool(_values.show_fps), func(on: bool) -> void: _changed("show_fps", on))

	var back := Button.new()
	back.name = "BackToLauncher"
	back.text = "Kembali ke Peluncur"
	back.custom_minimum_size = Vector2(0, 52)
	_dress(back, 20)
	back.pressed.connect(func() -> void: back_requested.emit())
	column.add_child(back)

	# The gear: a soft cream disc with a gold cog, in the top right corner.
	_gear = Button.new()
	_gear.name = "SettingsGear"
	_gear.flat = true
	_gear.focus_mode = Control.FOCUS_NONE
	_gear.custom_minimum_size = Vector2.ZERO # The offsets below set its size.
	_gear.anchor_left = 0.0
	_gear.anchor_right = 0.0
	var shade := TextureRect.new()
	shade.name = "GearShadow"
	shade.texture = _art("icon_gear")
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.offset_left = 2.0
	shade.offset_top = 3.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.modulate = Color(0.05, 0.06, 0.08, 0.38)
	_gear.add_child(shade)
	var icon := TextureRect.new()
	icon.name = "GearIcon"
	icon.texture = _art("icon_gear")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.modulate = Color(1.0, 1.0, 1.0, 0.97)
	_gear.add_child(icon)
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


# The gear lives at the same place the HUD draws it (TouchOverlay's constants).
class TouchOverlayGear:
	const SIZE := 66.0 # The round emblem's ink is 60 of these 66 units tall in the picture.
	const CENTER := Vector2(1829.0, 53.0) # Same place TouchOverlay gives the gear.


func _process(_delta: float) -> void:
	if _fps_label.visible:
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	_place_gear()


# The gear is put exactly where the HUD layout says, on every screen size.
func _place_gear() -> void:
	if _gear == null:
		return
	var view := get_viewport_rect().size
	var scale := 1.0
	if is_instance_valid(player) and player.has_method("hud_scale"):
		scale = float(player.call("hud_scale", view))
	var unit: float = scale / 1.5
	var reach: float = TouchOverlayGear.SIZE * unit * 0.5
	var center := Vector2(
		view.x - (1920.0 - TouchOverlayGear.CENTER.x) * unit,
		TouchOverlayGear.CENTER.y * unit)
	_gear.offset_left = center.x - reach
	_gear.offset_right = center.x + reach
	_gear.offset_top = center.y - reach
	_gear.offset_bottom = center.y + reach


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


# ------------------------------------------------------------------- the rows --
func _row(column: VBoxContainer, text: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 18)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 21)
	label.add_theme_color_override("font_color", INK_SOFT)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(label)
	column.add_child(line)
	return line


func _slider(column: VBoxContainer, text: String, low: float, high: float, step: float, value: float,
		format: String, on_change: Callable, unit_scale := 1.0) -> HSlider:
	var line := _row(column, text)
	var read := Label.new()
	read.name = "Value"
	read.custom_minimum_size = Vector2(74, 0)
	read.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	read.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	read.add_theme_font_size_override("font_size", 19)
	read.add_theme_color_override("font_color", INK)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(330, 44)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	var trough := StyleBoxFlat.new()
	trough.bg_color = Color(CREAM_DEEP, 0.9)
	trough.set_corner_radius_all(7)
	trough.content_margin_top = 7.0
	trough.content_margin_bottom = 7.0
	slider.add_theme_stylebox_override("slider", trough)
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD
	fill.set_corner_radius_all(7)
	fill.content_margin_top = 7.0
	fill.content_margin_bottom = 7.0
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	slider.add_theme_icon_override("grabber", _knob)
	slider.add_theme_icon_override("grabber_highlight", _knob)
	slider.add_theme_constant_override("grabber_offset", 0)
	read.text = format % (value * unit_scale)
	slider.value_changed.connect(func(v: float) -> void:
		read.text = format % (v * unit_scale)
		on_change.call(v))
	line.add_child(slider)
	line.add_child(read)
	return slider


func _choices(column: VBoxContainer, text: String, names: Array, selected: int, on_change: Callable) -> Array[Button]:
	var line := _row(column, text)
	var group := ButtonGroup.new()
	var made: Array[Button] = []
	for i in names.size():
		var pick := Button.new()
		pick.name = "Pick%d" % i
		pick.text = str(names[i])
		pick.toggle_mode = true
		pick.button_group = group
		pick.button_pressed = i == selected
		pick.custom_minimum_size = Vector2(88, 42)
		pick.focus_mode = Control.FOCUS_NONE
		_dress(pick, 17)
		pick.toggled.connect(func(on: bool) -> void:
			if on:
				on_change.call(i))
		line.add_child(pick)
		made.append(pick)
	return made


func _toggle(column: VBoxContainer, text: String, value: bool, on_change: Callable) -> CheckButton:
	var line := _row(column, text)
	var check := CheckButton.new()
	check.button_pressed = value
	check.focus_mode = Control.FOCUS_NONE
	check.custom_minimum_size = Vector2(96, 46)
	check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	check.add_theme_icon_override("checked", _pill(true))
	check.add_theme_icon_override("unchecked", _pill(false))
	check.add_theme_icon_override("checked_disabled", _pill(true))
	check.add_theme_icon_override("unchecked_disabled", _pill(false))
	check.add_theme_constant_override("h_separation", 0)
	check.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	check.toggled.connect(on_change)
	line.add_child(check)
	return check


func _dress(button: Button, font_size: int) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(CREAM_DEEP, 0.85)
	normal.set_corner_radius_all(16)
	normal.content_margin_left = 16.0
	normal.content_margin_right = 16.0
	normal.content_margin_top = 7.0
	normal.content_margin_bottom = 7.0
	normal.border_color = Color(GOLD, 0.45)
	normal.set_border_width_all(1)
	var hot := normal.duplicate() as StyleBoxFlat
	hot.bg_color = Color(0.945, 0.905, 0.815)
	hot.border_color = Color(GOLD, 0.85)
	var down := normal.duplicate() as StyleBoxFlat
	down.bg_color = GOLD
	down.border_color = GOLD_LIGHT
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hot)
	button.add_theme_stylebox_override("pressed", down)
	button.add_theme_stylebox_override("hover_pressed", down)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_focus_color"]:
		button.add_theme_color_override(state, INK)
	button.add_theme_color_override("font_pressed_color", Color(0.24, 0.18, 0.08))
	button.add_theme_color_override("font_hover_pressed_color", Color(0.24, 0.18, 0.08))
	button.add_theme_font_size_override("font_size", font_size)


func _card() -> StyleBoxFlat:
	var card := StyleBoxFlat.new()
	card.bg_color = Color(CREAM, 0.985)
	card.set_corner_radius_all(26)
	card.border_color = Color(GOLD_LIGHT, 0.9)
	card.set_border_width_all(2)
	card.shadow_color = Color(0.05, 0.04, 0.03, 0.35)
	card.shadow_size = 18
	card.set_content_margin_all(26)
	card.content_margin_bottom = 22
	return card


# A gold pill with a cream knob, or the empty cream trough.
func _pill(on: bool) -> Texture2D:
	var width := 96
	var height := 46
	var image := Image.create(width * 2, height * 2, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var left := width * 0.5
	var right := width * 1.5
	var mid := height
	var radius := height * 0.5
	var body := GOLD if on else Color(CREAM_DEEP, 0.95)
	var knob := CREAM if on else Color(0.998, 0.988, 0.965)
	var knob_x := right - radius * 1.15 if on else left + radius * 1.15
	_row_fill(image, left, right, mid - radius, mid + radius, radius, body)
	_soft_disc(image, Vector2(knob_x, mid), radius * 0.82, knob)
	var edge := GOLD if on else Color(GOLD, 0.45)
	_ring(image, left, right, mid, radius, edge)
	return ImageTexture.create_from_image(image)


func _row_fill(image: Image, left: float, right: float, top: float, bottom: float, radius: float, color: Color) -> void:
	var from := int(round(left))
	var to := int(round(right))
	for y in range(int(round(top)), int(round(bottom)) + 1):
		var inset := 0.0
		var span := radius
		var centre_y: float = top + radius if y < top + radius else (bottom - radius if y > bottom - radius else y)
		var dy: float = y - centre_y
		if absf(dy) > 0.0:
			inset = span - sqrt(maxf(span * span - dy * dy, 0.0))
		var x0 := int(round(from + inset))
		var x1 := int(round(to - inset))
		for x in range(x0, x1 + 1):
			image.set_pixel(clampi(x, 0, image.get_width() - 1), clampi(y, 0, image.get_height() - 1), color)


func _soft_disc(image: Image, centre: Vector2, radius: float, color: Color) -> void:
	var reach := int(ceil(radius)) + 2
	for y in range(int(centre.y) - reach, int(centre.y) + reach + 1):
		for x in range(int(centre.x) - reach, int(centre.x) + reach + 1):
			if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
				continue
			var distance := Vector2(x, y).distance_to(centre)
			var shade := color
			shade.a = color.a * clampf(radius - distance + 0.6, 0.0, 1.0)
			if shade.a > 0.0:
				var under := image.get_pixel(x, y)
				image.set_pixel(x, y, under.blend(shade))


func _ring(image: Image, left: float, right: float, mid: float, radius: float, color: Color) -> void:
	var centre := (left + right) * 0.5
	var half := (right - left) * 0.5
	for a in range(0, 720):
		var angle := TAU * a / 720.0
		for side: float in [-1.0, 1.0]:
			var x := centre + cos(angle) * half
			var y := mid + sin(angle) * radius * side
			for dy: int in [-1, 0, 1]:
				var px := int(round(x))
				var py := int(round(y)) + dy
				if px >= 0 and py >= 0 and px < image.get_width() and py < image.get_height():
					image.set_pixel(px, py, image.get_pixel(px, py).blend(color))


func _round_texture(size: int, inner: Color, outer: Color) -> Texture2D:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var centre := Vector2(size, size) * 0.5
	var radius := size * 0.5 - 1.0
	for y in size:
		for x in size:
			var distance := Vector2(x + 0.5, y + 0.5).distance_to(centre)
			var shade := inner.lerp(outer, clampf(distance / radius, 0.0, 1.0))
			shade.a = clampf(radius - distance + 0.8, 0.0, 1.0)
			image.set_pixel(x, y, shade)
	return ImageTexture.create_from_image(image)


func _art(name: String) -> Texture2D:
	if not FileAccess.file_exists(HUD_ART_DIR + name + ".png"):
		return null
	var image := Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(HUD_ART_DIR + name + ".png")) != OK:
		return null
	return ImageTexture.create_from_image(image)

const HUD_ART_DIR := "res://game/hud/icons/"
