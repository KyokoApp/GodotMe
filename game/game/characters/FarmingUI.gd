extends Control
## Farming tools, top-right corner: her axe button sits tight against the
## character button and the settings gear. Pressing it drops the resource
## counters down below the axe (wood and stone, with the amounts gathered);
## pressing again tucks them back up under the button. The counts themselves
## live in the world (Farming.gd) and arrive over its counts_changed signal.

const STYLE = preload("res://game/characters/HudStyle.gd")
const AXE_PATH := "res://game/ui/icons/icon_axe.png"
const WOOD_PATH := "res://game/ui/icons/icon_wood.png"
const STONE_PATH := "res://game/ui/icons/icon_stone.png"

var farm

var _flyout_open := false
var _flyout: Control
var _slide: Control
var _wood_chip: PanelContainer
var _stone_chip: PanelContainer
var _wood_label: Label
var _stone_label: Label
var _tween: Tween


func _ready() -> void:
	# The HUD root is sized by hand (no anchors): match its size/offset,
	# like the backpack UI does. Buttons anchor to this root's top right.
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	var parent := get_parent()
	if parent is Control:
		size = (parent as Control).size
		position = (parent as Control).position
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_flyout()
	_build_axe_button()
	get_viewport().size_changed.connect(_resync)
	if farm != null:
		farm.counts_changed.connect(_on_counts)
		_wood_label.text = str(int(farm.get("wood")))
		_stone_label.text = str(int(farm.get("stone")))


func _resync() -> void:
	var parent := get_parent()
	if parent is Control:
		size = (parent as Control).size
		position = (parent as Control).position


func _build_axe_button() -> void:
	var button := Button.new()
	button.name = "AxeButton"
	button.tooltip_text = "Alat farming"
	button.focus_mode = Control.FOCUS_NONE
	STYLE.dress_rpg(button, STYLE.font(), 17)
	button.custom_minimum_size = Vector2(48, 48)
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 0.0
	button.anchor_bottom = 0.0
	# Tight against the character button (whose right edge is at -80).
	button.offset_left = -186.0
	button.offset_right = -138.0
	button.offset_top = 16.0
	button.offset_bottom = 64.0
	add_child(button)
	var icon := TextureRect.new()
	icon.name = "AxeIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = _icon_texture(AXE_PATH)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.anchor_left = 0.5
	icon.anchor_right = 0.5
	icon.anchor_top = 0.5
	icon.anchor_bottom = 0.5
	icon.offset_left = -15.0
	icon.offset_right = 15.0
	icon.offset_top = -15.0
	icon.offset_bottom = 15.0
	button.add_child(icon)
	button.pressed.connect(_toggle_flyout)


func _build_flyout() -> void:
	_flyout = Control.new()
	_flyout.name = "ResourceFlyout"
	_flyout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flyout.anchor_left = 1.0
	_flyout.anchor_right = 1.0
	_flyout.anchor_top = 0.0
	_flyout.anchor_bottom = 0.0
	# Below the axe button (its bottom edge is at 64), right-aligned with it.
	_flyout.offset_left = -354.0
	_flyout.offset_right = -138.0
	_flyout.offset_top = 70.0
	_flyout.offset_bottom = 118.0
	_flyout.modulate = Color(1, 1, 1, 0)
	_flyout.visible = false
	add_child(_flyout)
	_slide = Control.new()
	_slide.name = "FlyoutSlide"
	_slide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slide.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slide.position.y = -34.0
	_flyout.add_child(_slide)
	var row := HBoxContainer.new()
	row.name = "ResourceRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	_slide.add_child(row)
	_wood_chip = _make_chip("WoodChip", WOOD_PATH)
	_wood_label = _wood_chip.get_meta("label") as Label
	row.add_child(_wood_chip)
	_stone_chip = _make_chip("StoneChip", STONE_PATH)
	_stone_label = _stone_chip.get_meta("label") as Label
	row.add_child(_stone_chip)


func _make_chip(chip_name: String, icon_path: String) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.name = chip_name
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.custom_minimum_size = Vector2(104, 48)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.40, 0.26, 0.18, 0.94)
	box.border_color = Color(0.84, 0.66, 0.50, 0.90)
	box.set_border_width_all(1)
	box.set_corner_radius_all(10)
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 6.0
	box.content_margin_bottom = 6.0
	chip.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	chip.add_child(row)
	var icon := TextureRect.new()
	icon.name = "ChipIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = _icon_texture(icon_path)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(28, 28)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var label := Label.new()
	label.name = chip_name.replace("Chip", "Count")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = "0"
	label.add_theme_font_override("font", STYLE.font())
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	chip.set_meta("label", label)
	return chip


func _toggle_flyout() -> void:
	if _flyout_open:
		_close_flyout()
	else:
		_open_flyout()


func _open_flyout() -> void:
	_flyout_open = true
	_flyout.visible = true
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_slide, "position:y", 0.0, 0.38) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_flyout, "modulate:a", 1.0, 0.3)


func _close_flyout() -> void:
	_flyout_open = false
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_slide, "position:y", -34.0, 0.3) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_flyout, "modulate:a", 0.0, 0.25)
	_tween.set_parallel(false)
	_tween.tween_callback(Callable(self, "_hide_flyout"))


func _hide_flyout() -> void:
	if not _flyout_open:
		_flyout.visible = false


func _on_counts(wood: int, stone: int, kind: String) -> void:
	_wood_label.text = str(wood)
	_stone_label.text = str(stone)
	if kind == "wood":
		_pulse(_wood_chip)
	elif kind == "stone":
		_pulse(_stone_chip)


func _pulse(chip: PanelContainer) -> void:
	chip.pivot_offset = chip.size * 0.5
	var tw := create_tween()
	tw.tween_property(chip, "scale", Vector2(1.16, 1.16), 0.09)
	tw.tween_property(chip, "scale", Vector2.ONE, 0.16)


func _icon_texture(path: String) -> Texture2D:
	# Packed textures are loaded from raw bytes in this game (there is no
	# import remap inside the packs for ResourceLoader to resolve).
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
		return ImageTexture.create_from_image(img)
	return null
