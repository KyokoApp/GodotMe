extends Control
## The gear settings panel: shadow reach, graphics quality, frame-rate limit,
## music and effects volume, camera sensitivity and the FPS counter. Every
## change is applied at once and saved to user://settings.cfg (GameSettings),
## so it is still there after the game is reopened. Styled like the rest of
## the HUD (HudStyle): faded orange, soft corners, cream labels.
signal back_to_launcher
signal fps_toggled(on: bool)

const GameSettings = preload("res://game/GameSettings.gd")
const STYLE = preload("res://game/characters/HudStyle.gd")

var player: Node3D
var _values := {}
var _shadow_buttons: Array[Button] = []
var _quality_buttons: Array[Button] = []
var _fps_buttons: Array[Button] = []
var _show_fps_buttons: Array[Button] = []
var _music_slider: HSlider
var _sfx_slider: HSlider
var _sensitivity_slider: HSlider
var _panel: PanelContainer
var _home := Rect2() # The panel's centred offsets (left/top/right/bottom).
var _tween: Tween
const SLIDE := 190.0
const OPEN_TIME := 0.34
const CLOSE_TIME := 0.30

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	_fit_to_screen()
	get_viewport().size_changed.connect(_fit_to_screen)
	visible = false

## The HUD root is hand-sized, so anchoring alone once left this panel
## hugging a corner: match the parent's spot and the viewport's size,
## the same way the backpack does.
func _fit_to_screen() -> void:
	var parent := get_parent()
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	if parent is Control:
		position = (parent as Control).position
	size = get_viewport().get_visible_rect().size

## Slides in from above to the middle of the screen; closing slides
## back up the same way before it hides.
func open_panel() -> void:
	_values = GameSettings.load_values()
	_sync()
	var was_hidden := not visible
	visible = true
	if was_hidden:
		_panel.offset_top = _home.position.y - SLIDE
		_panel.offset_bottom = _home.size.y - SLIDE
		_panel.modulate.a = 0.0
	_animate(true)
	if player != null:
		player.set("settings_open", true)

func close_panel() -> void:
	if not visible:
		return
	_animate(false)
	if player != null:
		player.set("settings_open", false)

func _animate(opening: bool) -> void:
	if _tween != null:
		_tween.kill()
	var target_top := _home.position.y if opening else _home.position.y - SLIDE
	var target_bottom := _home.size.y if opening else _home.size.y - SLIDE
	var target_alpha := 1.0 if opening else 0.0
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_panel, "offset_top", target_top, OPEN_TIME if opening else CLOSE_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if opening else Tween.EASE_IN)
	_tween.tween_property(_panel, "offset_bottom", target_bottom, OPEN_TIME if opening else CLOSE_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if opening else Tween.EASE_IN)
	_tween.tween_property(_panel, "modulate:a", target_alpha, OPEN_TIME if opening else CLOSE_TIME)
	if not opening:
		_tween.set_parallel(false)
		_tween.tween_callback(func() -> void:
			visible = false)

func _build() -> void:
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.10, 0.07, 0.05, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			close_panel())
	add_child(dim)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	_panel = panel
	panel.custom_minimum_size = Vector2(720, 540)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.40, 0.26, 0.18, 0.95)
	box.border_color = Color(0.84, 0.66, 0.50, 0.90)
	box.set_border_width_all(1)
	box.set_corner_radius_all(12)
	box.content_margin_left = 28.0
	box.content_margin_right = 28.0
	box.content_margin_top = 22.0
	box.content_margin_bottom = 22.0
	box.anti_aliasing = true
	panel.add_theme_stylebox_override("panel", box)
	add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "Pengaturan"
	title.add_theme_font_override("font", STYLE.font())
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	vbox.add_child(title)

	_shadow_buttons = _segments(vbox, "Bayangan", ["ShadowOff", "ShadowLow", "ShadowHigh"], ["Mati", "Rendah", "Tinggi"])
	for i in _shadow_buttons.size():
		_shadow_buttons[i].pressed.connect(_on_shadow.bind(i))
	_quality_buttons = _segments(vbox, "Kualitas", ["QualityLow", "QualityMedium", "QualityHigh"], ["Rendah", "Sedang", "Tinggi"])
	for i in _quality_buttons.size():
		_quality_buttons[i].pressed.connect(_on_quality.bind(i))
	_fps_buttons = _segments(vbox, "Batas FPS", ["Fps30", "Fps60", "FpsUnlimited"], ["30", "60", "Tanpa batas"])
	for i in _fps_buttons.size():
		_fps_buttons[i].pressed.connect(_on_fps.bind(i))
	_show_fps_buttons = _segments(vbox, "Tampilkan FPS", ["ShowFpsOff", "ShowFpsOn"], ["Tidak", "Ya"])
	for i in _show_fps_buttons.size():
		_show_fps_buttons[i].pressed.connect(_on_show_fps.bind(i))

	_music_slider = _slider(vbox, "Musik", 0.0, 1.0, 0.01, "MusicSlider")
	_music_slider.value_changed.connect(func(v: float) -> void:
		_values["music"] = v
		_apply_all())
	_sfx_slider = _slider(vbox, "Efek Suara", 0.0, 1.0, 0.01, "SfxSlider")
	_sfx_slider.value_changed.connect(func(v: float) -> void:
		_values["sfx"] = v
		_apply_all())
	_sensitivity_slider = _slider(vbox, "Sensitivitas Kamera", 0.3, 2.0, 0.05, "SensitivitySlider")
	_sensitivity_slider.value_changed.connect(func(v: float) -> void:
		_values["sensitivity"] = v
		_apply_all())

	var button_row := HBoxContainer.new()
	button_row.add_theme_constant_override("separation", 10)
	vbox.add_child(button_row)
	var back_button := Button.new()
	back_button.name = "BackToLauncher"
	back_button.text = "Kembali ke Peluncur"
	back_button.focus_mode = Control.FOCUS_NONE
	back_button.custom_minimum_size = Vector2(240, 50)
	STYLE.dress_rpg(back_button, STYLE.font(), 17)
	back_button.pressed.connect(func() -> void:
		back_to_launcher.emit())
	button_row.add_child(back_button)
	var close_button := Button.new()
	close_button.name = "CloseSettings"
	close_button.text = "Tutup"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.custom_minimum_size = Vector2(150, 50)
	STYLE.dress_rpg(close_button, STYLE.font(), 17)
	close_button.pressed.connect(close_panel)
	button_row.add_child(close_button)
	_center_panel(panel)

## Centre the panel on the screen by its measured size; the slide
## animation then only has to move the offsets.
func _center_panel(panel: PanelContainer) -> void:
	var ms := panel.get_combined_minimum_size()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.offset_left = -ms.x * 0.5
	panel.offset_right = ms.x * 0.5
	panel.offset_top = -ms.y * 0.5
	panel.offset_bottom = ms.y * 0.5
	_home = Rect2(panel.offset_left, panel.offset_top, panel.offset_right, panel.offset_bottom)


func _segments(parent: Container, label_text: String, names: Array, labels: Array) -> Array[Button]:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var lab := Label.new()
	lab.text = label_text
	lab.custom_minimum_size = Vector2(196, 0)
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.add_theme_font_override("font", STYLE.font())
	lab.add_theme_font_size_override("font_size", 19)
	lab.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	row.add_child(lab)
	var buttons: Array[Button] = []
	for i in names.size():
		var b := Button.new()
		b.name = String(names[i])
		b.text = String(labels[i])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(138, 46)
		STYLE.dress_rpg(b, STYLE.font(), 18)
		row.add_child(b)
		buttons.append(b)
	parent.add_child(row)
	return buttons

func _slider(parent: Container, label_text: String, lo: float, hi: float, step: float, slider_name: String) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var lab := Label.new()
	lab.text = label_text
	lab.custom_minimum_size = Vector2(196, 0)
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.add_theme_font_override("font", STYLE.font())
	lab.add_theme_font_size_override("font_size", 19)
	lab.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	row.add_child(lab)
	var slider := HSlider.new()
	slider.name = slider_name
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.custom_minimum_size = Vector2(430, 32)
	slider.focus_mode = Control.FOCUS_NONE
	row.add_child(slider)
	parent.add_child(row)
	return slider

## The chosen segment wears the brighter pressed look; the rest stay calm.
func _paint(buttons: Array[Button], selected: int) -> void:
	for i in buttons.size():
		var on := i == selected
		var box := StyleBoxFlat.new()
		if on:
			box.bg_color = Color(0.58, 0.39, 0.27, 0.98)
			box.border_color = Color(0.92, 0.76, 0.58, 0.98)
			box.set_border_width_all(2)
		else:
			box.bg_color = Color(0.40, 0.26, 0.18, 0.94)
			box.border_color = Color(0.84, 0.66, 0.50, 0.90)
			box.set_border_width_all(1)
		box.set_corner_radius_all(12)
		box.content_margin_left = 16.0
		box.content_margin_right = 16.0
		box.content_margin_top = 8.0
		box.content_margin_bottom = 8.0
		box.anti_aliasing = true
		for state in ["normal", "hover", "pressed", "focus"]:
			buttons[i].add_theme_stylebox_override(state, box)

func _sync() -> void:
	_paint(_shadow_buttons, clampi(int(_values.get("shadow", 2)), 0, 2))
	_paint(_quality_buttons, clampi(int(_values.get("quality", 1)), 0, 2))
	_paint(_fps_buttons, clampi(int(_values.get("fps", 1)), 0, 2))
	_paint(_show_fps_buttons, 1 if bool(_values.get("show_fps", false)) else 0)
	_music_slider.set_value_no_signal(float(_values.get("music", 0.8)))
	_sfx_slider.set_value_no_signal(float(_values.get("sfx", 1.0)))
	_sensitivity_slider.set_value_no_signal(float(_values.get("sensitivity", 1.0)))

func _apply_all() -> void:
	if _values.is_empty():
		return
	GameSettings.save(_values)
	GameSettings.apply(_values, get_viewport())
	if player != null:
		player.set("look_sensitivity", float(_values.get("sensitivity", 1.0)))
		var sun := player.get_parent().get_node_or_null("Sunlight") as DirectionalLight3D
		GameSettings.apply_shadows(_values, sun)
	fps_toggled.emit(bool(_values.get("show_fps", false)))

func _on_shadow(i: int) -> void:
	_values["shadow"] = i
	_paint(_shadow_buttons, i)
	_apply_all()

func _on_quality(i: int) -> void:
	_values["quality"] = i
	_paint(_quality_buttons, i)
	_apply_all()

func _on_fps(i: int) -> void:
	_values["fps"] = i
	_paint(_fps_buttons, i)
	_apply_all()

func _on_show_fps(i: int) -> void:
	_values["show_fps"] = i == 1
	_paint(_show_fps_buttons, i)
	_apply_all()

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		close_panel()
		get_viewport().set_input_as_handled()
