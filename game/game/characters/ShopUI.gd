extends Control
## The shop, top right beside her axe: medieval building pieces (rendered
## from the Medieval Village kit's own models) bought with the wood and
## stone gathered by farming. A bought piece goes straight into the
## backpack. Prices are paced so a piece of work takes a little
## gathering: a wooden wall is 12 wood (one felled tree pays 18), a fence
## half of that, stonework priced by the stone a few rocks pay out.

const STYLE = preload("res://game/characters/HudStyle.gd")
const ITEM_ART := preload("res://game/characters/ItemArt.gd")
const WOOD_ICON := "res://game/ui/icons/icon_wood.png"
const STONE_ICON := "res://game/ui/icons/icon_stone.png"

const CATALOG := [
	{"id": "fence", "name": "Pagar Kayu", "wood": 6, "stone": 0},
	{"id": "wood_wall", "name": "Dinding Kayu", "wood": 12, "stone": 0},
	{"id": "gate", "name": "Pintu Kayu", "wood": 14, "stone": 2},
	{"id": "stone_wall", "name": "Tembok Batu", "wood": 0, "stone": 10},
	{"id": "crate", "name": "Peti Kayu", "wood": 4, "stone": 0},
]

var farm
var backpack

var _font: Font
var _panel_root: Control
var _wood_label: Label
var _stone_label: Label
var _feedback: Label
var _price_labels: Array = []
var _buy_buttons: Array = []


func _ready() -> void:
	# The HUD root is sized by hand (no anchors): match its size/offset,
	# like the farming UI does. The button anchors to this root's top right.
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	var parent := get_parent()
	if parent is Control:
		size = (parent as Control).size
		position = (parent as Control).position
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = STYLE.font()
	_build_button()
	_build_panel()
	_panel_root.visible = false
	get_viewport().size_changed.connect(_resync)
	if farm != null:
		farm.counts_changed.connect(_on_counts)
		_on_counts(int(farm.get("wood")), int(farm.get("stone")), "")


func _resync() -> void:
	var parent := get_parent()
	if parent is Control:
		size = (parent as Control).size
		position = (parent as Control).position


func toggle_panel() -> void:
	if _panel_root.visible:
		close_panel()
	else:
		open_panel()


func open_panel() -> void:
	_refresh_prices()
	_panel_root.visible = true
	_set_player_flag(true)


func close_panel() -> void:
	_panel_root.visible = false
	_set_player_flag(false)


func _set_player_flag(open: bool) -> void:
	var p = backpack.get("player") if backpack != null else null
	if p != null:
		p.set("shop_open", open)


# ------------------------------------------------------------------ button --
func _build_button() -> void:
	var button := Button.new()
	button.name = "ShopButton"
	button.tooltip_text = "Toko"
	button.focus_mode = Control.FOCUS_NONE
	STYLE.dress_rpg(button, _font, 17)
	button.custom_minimum_size = Vector2(48, 48)
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 0.0
	button.anchor_bottom = 0.0
	# Same size as the axe beside it, tight in the same top-right row.
	button.offset_left = -242.0
	button.offset_right = -194.0
	button.offset_top = 16.0
	button.offset_bottom = 64.0
	add_child(button)
	var icon = ITEM_ART.new()
	icon.set("item_id", "shop")
	icon.name = "ShopIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.anchor_left = 0.5
	icon.anchor_right = 0.5
	icon.anchor_top = 0.5
	icon.anchor_bottom = 0.5
	icon.offset_left = -16.0
	icon.offset_right = 16.0
	icon.offset_top = -16.0
	icon.offset_bottom = 16.0
	button.add_child(icon)
	button.pressed.connect(toggle_panel)


# ------------------------------------------------------------------- panel --
func _build_panel() -> void:
	_panel_root = Control.new()
	_panel_root.name = "ShopPanel"
	_panel_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel_root)
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.10, 0.07, 0.05, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			close_panel())
	_panel_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_root.add_child(center)

	var panel := Panel.new()
	panel.name = "PanelBox"
	panel.custom_minimum_size = Vector2(660, 420)
	var outer := StyleBoxFlat.new()
	outer.bg_color = Color(0.32, 0.20, 0.13, 0.98)
	outer.border_color = Color(0.78, 0.61, 0.42)
	outer.set_border_width_all(3)
	outer.set_corner_radius_all(8)
	outer.anti_aliasing = true
	panel.add_theme_stylebox_override("panel", outer)
	center.add_child(panel)

	var tab := PanelContainer.new()
	tab.name = "Tab"
	var tab_box := StyleBoxFlat.new()
	tab_box.bg_color = Color(0.60, 0.42, 0.27)
	tab_box.border_color = Color(0.35, 0.22, 0.14)
	tab_box.set_border_width_all(2)
	tab_box.set_corner_radius_all(6)
	tab_box.content_margin_left = 16.0
	tab_box.content_margin_right = 16.0
	tab_box.content_margin_top = 3.0
	tab_box.content_margin_bottom = 5.0
	tab_box.anti_aliasing = true
	tab.add_theme_stylebox_override("panel", tab_box)
	tab.anchor_left = 0.5
	tab.anchor_right = 0.5
	tab.offset_left = -100.0
	tab.offset_right = 100.0
	tab.offset_top = -14.0
	tab.offset_bottom = 24.0
	tab.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.add_child(tab)
	var tab_label := Label.new()
	tab_label.text = "TOKO"
	tab_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tab_label.add_theme_font_override("font", _font)
	tab_label.add_theme_font_size_override("font_size", 18)
	tab_label.add_theme_color_override("font_color", Color(0.24, 0.15, 0.10))
	tab.add_child(tab_label)

	var inset := PanelContainer.new()
	inset.name = "Inset"
	var inset_box := StyleBoxFlat.new()
	inset_box.bg_color = Color(0.24, 0.15, 0.10, 0.98)
	inset_box.border_color = Color(0.72, 0.55, 0.38)
	inset_box.set_border_width_all(2)
	inset_box.set_corner_radius_all(6)
	inset_box.content_margin_left = 12.0
	inset_box.content_margin_right = 12.0
	inset_box.content_margin_top = 12.0
	inset_box.content_margin_bottom = 12.0
	inset_box.anti_aliasing = true
	inset.add_theme_stylebox_override("panel", inset_box)
	inset.set_anchors_preset(Control.PRESET_FULL_RECT)
	inset.offset_left = 16.0
	inset.offset_right = -16.0
	inset.offset_top = 28.0
	inset.offset_bottom = -16.0
	panel.add_child(inset)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	inset.add_child(column)
	column.add_child(_build_header())
	var grid := GridContainer.new()
	grid.name = "ShopGrid"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	for i in CATALOG.size():
		grid.add_child(_build_card(i))
	_feedback = Label.new()
	_feedback.name = "ShopFeedback"
	_feedback.custom_minimum_size = Vector2(0, 24)
	_feedback.add_theme_font_override("font", _font)
	_feedback.add_theme_font_size_override("font_size", 16)
	_feedback.add_theme_color_override("font_color", Color(0.92, 0.76, 0.58))
	column.add_child(_feedback)


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.name = "ShopStock"
	row.add_theme_constant_override("separation", 10)
	var title := Label.new()
	title.text = "Persediaanmu:"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	row.add_child(title)
	_wood_label = _stock_chip(row, "HeaderWoodCount", WOOD_ICON)
	_stone_label = _stock_chip(row, "HeaderStoneCount", STONE_ICON)
	return row


func _stock_chip(row: HBoxContainer, chip_name: String, icon_path: String) -> Label:
	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = _icon_texture(icon_path)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(26, 26)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var label := Label.new()
	label.name = chip_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = "0"
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	return label


func _build_card(index: int) -> Control:
	var entry: Dictionary = CATALOG[index]
	var card := PanelContainer.new()
	card.name = "Card%d" % index
	card.custom_minimum_size = Vector2(300, 86)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.38, 0.25, 0.17)
	box.border_color = Color(0.72, 0.55, 0.38)
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	box.anti_aliasing = true
	card.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	# The piece's picture is rendered from the medieval kit model itself.
	var icon := TextureRect.new()
	icon.texture = _icon_texture("res://game/ui/icons/shop_%s.png" % str(entry["id"]))
	icon.name = "CardIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(58, 58)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	var name_label := Label.new()
	name_label.text = str(entry["name"])
	name_label.add_theme_font_override("font", _font)
	name_label.add_theme_font_size_override("font_size", 18)
	name_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	texts.add_child(name_label)
	var price := Label.new()
	price.name = "Price%d" % index
	price.add_theme_font_override("font", _font)
	price.add_theme_font_size_override("font_size", 16)
	texts.add_child(price)
	_price_labels.append(price)
	var buy := Button.new()
	buy.name = "Buy%d" % index
	buy.text = "Beli"
	buy.focus_mode = Control.FOCUS_NONE
	STYLE.dress_rpg(buy, _font, 16)
	buy.custom_minimum_size = Vector2(74, 44)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.pressed.connect(_buy.bind(index))
	row.add_child(buy)
	_buy_buttons.append(buy)
	return card


func _price_text(entry: Dictionary) -> String:
	var parts: Array = []
	if int(entry["wood"]) > 0:
		parts.append("%d kayu" % int(entry["wood"]))
	if int(entry["stone"]) > 0:
		parts.append("%d batu" % int(entry["stone"]))
	return " · ".join(parts)


func _afford(entry: Dictionary) -> bool:
	if farm == null:
		return false
	return int(farm.get("wood")) >= int(entry["wood"]) and int(farm.get("stone")) >= int(entry["stone"])


func _refresh_prices() -> void:
	for i in CATALOG.size():
		var entry: Dictionary = CATALOG[i]
		var afford := _afford(entry)
		_price_labels[i].text = _price_text(entry)
		_price_labels[i].add_theme_color_override("font_color",
				Color(0.98, 0.93, 0.85) if afford else Color(0.96, 0.60, 0.48))
		_buy_buttons[i].disabled = not afford
		_buy_buttons[i].modulate.a = 1.0 if afford else 0.45


func _buy(index: int) -> void:
	var entry: Dictionary = CATALOG[index]
	if farm == null or backpack == null:
		return
	if bool(farm.call("spend", int(entry["wood"]), int(entry["stone"]))):
		backpack.call("add_item", str(entry["id"]))
		_feedback.text = "%s dibeli — masuk backpack." % str(entry["name"])
		_refresh_prices()


func _on_counts(wood: int, stone: int, _kind: String) -> void:
	if _wood_label != null:
		_wood_label.text = str(wood)
	if _stone_label != null:
		_stone_label.text = str(stone)
	_refresh_prices()


func _unhandled_key_input(event: InputEvent) -> void:
	if _panel_root.visible and event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		close_panel()
		get_viewport().set_input_as_handled()


func _icon_texture(path: String) -> Texture2D:
	# Packed textures are loaded from raw bytes in this game (there is no
	# import remap inside the packs for ResourceLoader to resolve).
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
		return ImageTexture.create_from_image(img)
	return null
