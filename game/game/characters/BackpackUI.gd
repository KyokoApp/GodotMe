extends Control
## The backpack UI (no items yet): the long hotbar along the bottom of the
## screen, its backpack slot opening a paged box panel. Followed from the
## owner's drawings: cream slots in a dark leather bar, the backpack icon
## (recoloured into the HUD's faded-orange family) in the last slot, and a
## tab-headed panel with a grid of boxes and side arrows turning pages.

const STYLE = preload("res://game/characters/HudStyle.gd")
const ICON_PATH := "res://game/ui/icons/icon_backpack.png"
const SLOT := Vector2(50, 44)
const GRID_COLS := 7
const SLOTS_PER_PAGE := 21
const PAGES := 9
const SAVE_PATH := "user://backpack.cfg"
# Owned pieces fill the box in the shop's order, one slot per kind.
const ITEM_ORDER := ["fence", "wood_wall", "gate", "stone_wall", "crate", "floor_brick", "floor_redbrick", "floor_unevenbrick", "floor_wooddark", "floor_wooddark_half1", "floor_wooddark_half2", "floor_wooddark_half3", "floor_wooddark_overhangcorner", "floor_wooddark_overhangcorner2", "floor_woodlight", "floor_woodlight_overhangcorner", "floor_woodlight_overhangcorner2", "stair_interior_rails", "stair_interior_simple", "stair_interior_solid", "stair_interior_solidextended", "stairs_exterior_nofirststep", "stairs_exterior_platform", "stairs_exterior_platform45", "stairs_exterior_platform45clean", "stairs_exterior_platformu", "stairs_exterior_sideplatform", "stairs_exterior_sides", "stairs_exterior_sides45", "stairs_exterior_sidesu", "stairs_exterior_singleside", "stairs_exterior_singlesidethick", "stairs_exterior_straight", "stairs_exterior_straight_center", "stairs_exterior_straight_l", "stairs_exterior_straight_r", "window_roof_thin", "window_roof_wide", "window_thin_flat1", "window_thin_round1", "window_wide_flat1", "window_wide_round1", "windowshutters_thin_flat_closed", "windowshutters_thin_flat_open", "windowshutters_thin_round_closed", "windowshutters_thin_round_open", "windowshutters_wide_flat_closed", "windowshutters_wide_flat_open", "windowshutters_wide_round_closed", "windowshutters_wide_round_open", "balcony_cross_corner", "balcony_cross_straight", "balcony_simple_corner", "balcony_simple_straight", "door_1_round", "door_2_flat", "door_2_round", "doorframe_flat_brick", "doorframe_flat_wooddark", "doorframe_round_brick", "doorframe_round_wooddark", "overhang_plaster_corner", "overhang_plaster_corner_front", "overhang_plaster_long", "overhang_plaster_short", "overhang_roof_plaster", "overhang_roof_unevenbricks", "overhang_roofincline_plaster", "overhang_roofincline_unevenbricks", "overhang_side_plaster_long_l", "overhang_side_plaster_long_r", "overhang_side_plaster_short_l", "overhang_side_plaster_short_r", "overhang_side_unevenbrick_long_l", "overhang_side_unevenbrick_long_r", "overhang_side_unevenbrick_short_l", "overhang_side_unevenbrick_short_r", "overhang_unevenbrick_corner", "overhang_unevenbrick_corner_front", "overhang_unevenbrick_long", "overhang_unevenbrick_short", "prop_support", "wall_arch", "wall_bottomcover", "wall_plaster_door_flat", "wall_plaster_door_round", "wall_plaster_door_roundinset", "wall_plaster_straight", "wall_plaster_straight_base", "wall_plaster_straight_l", "wall_plaster_straight_r", "wall_plaster_window_thin_round", "wall_plaster_window_wide_flat", "wall_plaster_window_wide_flat2", "wall_plaster_window_wide_round", "wall_unevenbrick_door_flat", "wall_unevenbrick_door_round", "wall_unevenbrick_window_thin_round", "wall_unevenbrick_window_wide_flat", "wall_unevenbrick_window_wide_round", "corner_exterior_brick", "corner_exterior_topdown", "corner_exterior_toponly", "corner_exterior_wood", "corner_exteriorwide_brick", "corner_exteriorwide_wood", "corner_interior_big", "corner_interior_small", "door_4_flat", "door_4_round", "door_8_flat", "door_8_round", "roof_2x4_roundtile", "roof_dormer_roundtile", "roof_front_brick2", "roof_front_brick4", "roof_front_brick4_half_l", "roof_front_brick4_half_r", "roof_front_brick6", "roof_front_brick6_half_l", "roof_front_brick6_half_r", "roof_front_brick8", "roof_front_brick8_half_l", "roof_front_brick8_half_r", "roof_frontsupports", "roof_log", "roof_modular_roundtiles", "roof_roundtile_2x1", "roof_roundtile_2x1_long", "roof_roundtiles_4x4", "roof_roundtiles_4x6", "roof_roundtiles_4x8", "roof_roundtiles_6x10", "roof_roundtiles_6x12", "roof_roundtiles_6x14", "roof_roundtiles_6x4", "roof_roundtiles_6x6", "roof_roundtiles_6x8", "roof_roundtiles_8x10", "roof_roundtiles_8x12", "roof_roundtiles_8x14", "roof_roundtiles_8x8", "roof_support2", "roof_tower_roundtiles", "roof_wooden_2x1", "roof_wooden_2x1_center", "roof_wooden_2x1_center_mirror", "roof_wooden_2x1_corner", "roof_wooden_2x1_l", "roof_wooden_2x1_middle", "roof_wooden_2x1_r", "prop_brick1", "prop_brick2", "prop_brick3", "prop_brick4", "prop_chimney", "prop_chimney2", "prop_exteriorborder_corner", "prop_exteriorborder_straight1", "prop_exteriorborder_straight2", "prop_metalfence_ornament", "prop_metalfence_simple", "prop_vine1", "prop_vine2", "prop_vine4", "prop_vine5", "prop_vine6", "prop_vine9", "prop_wagon", "prop_woodenfence_extension1", "prop_woodenfence_extension2"]

var player: Node3D
var _font: Font
var _panel_root: Control
var _page := 0
var _page_left: Button
var _page_right: Button
var _bar: PanelContainer
var _slots: Array[Control] = []
var _items: Dictionary = {} # Bought pieces, item id -> count.
var _panel_slots: Array = []
var placement # PlacementMode node, wired by Main.
var _hotbar_items: Array[String] = [] # 9 slots, item id or empty.
var _hotbar_icons: Array[TextureRect] = []
var _hotbar_badges: Array[Label] = []
var _hotbar_buttons: Array[Button] = []
var _hammer_slot: Button
var _backpack_button: Button
var _hotbar_corner_labels: Array[Label] = []
var _pending_item := "" # Backpack piece picked for a hotbar swap.

## A small filled triangle, point left or right, in the HUD's brass.
class ArrowIcon:
	extends Control
	var flip := false

	func _draw() -> void:
		var c := size * 0.5
		var half_h := size.y * 0.30
		var half_w := size.x * 0.34
		var apex := Vector2(c.x + half_w, c.y) if flip else Vector2(c.x - half_w, c.y)
		var base_x := c.x - half_w if flip else c.x + half_w
		draw_colored_polygon(PackedVector2Array([
			apex, Vector2(base_x, c.y - half_h), Vector2(base_x, c.y + half_h)]),
			Color(0.84, 0.66, 0.50))

func _ready() -> void:
	# The HUD root is sized by hand (no anchors): match its size/offset.
	var parent := get_parent()
	if parent is Control:
		set_anchors_preset(Control.PRESET_TOP_LEFT)
		size = (parent as Control).size
		position = (parent as Control).position
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = STYLE.font()
	_load_items()
	_build_hotbar()
	_layout_hotbar()
	get_viewport().size_changed.connect(_layout_hotbar)
	_build_panel()
	_refresh_items()
	_panel_root.visible = false

func toggle_panel() -> void:
	if _panel_root.visible:
		close_panel()
	else:
		open_panel()

func open_panel() -> void:
	_page = 0
	_refresh_page()
	_panel_root.visible = true
	_lift_hotbar(true)
	if player != null:
		player.set("backpack_open", true)

func close_panel() -> void:
	_panel_root.visible = false
	_pending_item = ""
	_lift_hotbar(false)
	if player != null:
		player.set("backpack_open", false)

## While the box is open the long hotbar stays sunk under the dim yet
## tappable: it floats above the dim, dimmed, with slots 1-9 awake for
## swapping while the hammer and the backpack button sleep.
func _lift_hotbar(lifted: bool) -> void:
	if _bar == null:
		return
	if lifted:
		move_child(_bar, get_child_count() - 1)
		_bar.modulate.a = 0.55
		_set_hotbar_chrome(false)
	else:
		move_child(_bar, 0)
		_bar.modulate.a = 1.0
		_set_hotbar_chrome(true)


func _set_hotbar_chrome(active: bool) -> void:
	var filter := Control.MOUSE_FILTER_STOP if active else Control.MOUSE_FILTER_IGNORE
	if _hammer_slot != null:
		_hammer_slot.mouse_filter = filter
	if _backpack_button != null:
		_backpack_button.mouse_filter = filter

func _refresh_page() -> void:
	if _page_left != null:
		_page_left.disabled = _page <= 0
		_page_left.modulate.a = 0.35 if _page_left.disabled else 1.0
	if _page_right != null:
		_page_right.disabled = _page >= PAGES - 1
		_page_right.modulate.a = 0.35 if _page_right.disabled else 1.0
	_refresh_items()

# --------------------------------------------------------------- the hotbar --
func _slot_style(bg: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = Color(0.35, 0.22, 0.14)
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	box.anti_aliasing = true
	return box

func _corner_label(parent: Control, text: String) -> Label:
	var lab := Label.new()
	lab.text = text
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lab.offset_left = 5.0
	lab.offset_right = 25.0
	lab.offset_top = 2.0
	lab.offset_bottom = 20.0
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lab.add_theme_font_override("font", _font)
	lab.add_theme_font_size_override("font_size", 12)
	lab.add_theme_color_override("font_color", Color(0.30, 0.19, 0.12))
	parent.add_child(lab)
	return lab

func _make_slot(letter: String) -> Panel:
	var slot := Panel.new()
	slot.custom_minimum_size = SLOT
	slot.add_theme_stylebox_override("panel", _slot_style(Color(0.93, 0.87, 0.72)))
	_corner_label(slot, letter)
	_slots.append(slot)
	return slot

func _make_backpack_slot() -> Button:
	var slot := Button.new()
	slot.name = "BackpackButton"
	slot.text = ""
	slot.focus_mode = Control.FOCUS_NONE
	slot.custom_minimum_size = SLOT
	var normal := _slot_style(Color(0.93, 0.87, 0.72))
	slot.add_theme_stylebox_override("normal", normal)
	slot.add_theme_stylebox_override("hover", _slot_style(Color(0.97, 0.91, 0.78)))
	slot.add_theme_stylebox_override("pressed", _slot_style(Color(0.85, 0.78, 0.64)))
	slot.add_theme_stylebox_override("focus", normal)
	var icon := TextureRect.new()
	icon.name = "BackpackIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Packed textures are loaded from raw bytes in this game (there is no
	# import remap inside the packs for ResourceLoader to resolve).
	var icon_img := Image.new()
	if icon_img.load_png_from_buffer(FileAccess.get_file_as_bytes(ICON_PATH)) == OK:
		icon.texture = ImageTexture.create_from_image(icon_img)
	# EXPAND_IGNORE_SIZE is the point: without it KEEP_ASPECT_CENTERED
	# draws the texture at its native 256px and swamps the slot.
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 7.0
	icon.offset_right = -7.0
	icon.offset_top = 5.0
	icon.offset_bottom = -5.0
	slot.add_child(icon)
	_corner_label(slot, "E")
	_slots.append(slot)
	_backpack_button = slot
	slot.pressed.connect(toggle_panel)
	return slot

func _make_hotbar_slot(index: int) -> Button:
	var slot := Button.new()
	slot.name = "HotbarSlot%d" % index
	slot.text = ""
	slot.focus_mode = Control.FOCUS_NONE
	slot.custom_minimum_size = SLOT
	var normal := _slot_style(Color(0.93, 0.87, 0.72))
	slot.add_theme_stylebox_override("normal", normal)
	slot.add_theme_stylebox_override("hover", _slot_style(Color(0.97, 0.91, 0.78)))
	slot.add_theme_stylebox_override("pressed", _slot_style(Color(0.85, 0.78, 0.64)))
	slot.add_theme_stylebox_override("focus", normal)
	var icon := TextureRect.new()
	icon.name = "HotbarIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 4.0
	icon.offset_right = -4.0
	icon.offset_top = 4.0
	icon.offset_bottom = -4.0
	slot.add_child(icon)
	var badge := Label.new()
	badge.name = "HotbarCount"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_font_override("font", _font)
	badge.add_theme_font_size_override("font_size", 13)
	badge.add_theme_color_override("font_color", Color(0.30, 0.19, 0.12))
	badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	badge.offset_left = -30.0
	badge.offset_right = -3.0
	badge.offset_top = -18.0
	badge.offset_bottom = -2.0
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slot.add_child(badge)
	_hotbar_corner_labels.append(_corner_label(slot, str(index + 1)))
	_slots.append(slot)
	_hotbar_icons.append(icon)
	_hotbar_badges.append(badge)
	_hotbar_buttons.append(slot)
	slot.pressed.connect(_on_hotbar_slot_pressed.bind(index))
	return slot


func _make_hammer_slot() -> Button:
	var slot := Button.new()
	slot.name = "HammerButton"
	slot.text = ""
	slot.focus_mode = Control.FOCUS_NONE
	slot.custom_minimum_size = SLOT
	var normal := _slot_style(Color(0.93, 0.87, 0.72))
	slot.add_theme_stylebox_override("normal", normal)
	slot.add_theme_stylebox_override("hover", _slot_style(Color(0.97, 0.91, 0.78)))
	slot.add_theme_stylebox_override("pressed", _slot_style(Color(0.85, 0.78, 0.64)))
	slot.add_theme_stylebox_override("focus", normal)
	var icon := TextureRect.new()
	icon.name = "HammerIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon_img := Image.new()
	if icon_img.load_png_from_buffer(FileAccess.get_file_as_bytes("res://game/ui/icons/icon_hammer.png")) == OK:
		icon.texture = ImageTexture.create_from_image(icon_img)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 8.0
	icon.offset_right = -8.0
	icon.offset_top = 6.0
	icon.offset_bottom = -6.0
	slot.add_child(icon)
	_corner_label(slot, "F")
	_slots.append(slot)
	_hammer_slot = slot
	slot.pressed.connect(func() -> void:
		if placement != null:
			placement.call("toggle_demolish"))
	return slot


## Called by PlacementMode on every mode change: the hammer wears red
## while demolishing, and the slot of the piece being placed wears a
## dark background so the eye finds the chosen one.
func refresh_hotbar_styles() -> void:
	var demolishing := placement != null and bool(placement.call("is_demolishing"))
	if _hammer_slot != null:
		var hammer_bg := Color(0.82, 0.36, 0.30) if demolishing else Color(0.93, 0.87, 0.72)
		_hammer_slot.add_theme_stylebox_override("normal", _slot_style(hammer_bg))
	var active_item := ""
	if placement != null and bool(placement.call("is_active")):
		active_item = str(placement.call("current_item"))
	for i in _hotbar_buttons.size():
		var selected := active_item != "" and hotbar_item(i) == active_item
		var bg := Color(0.32, 0.24, 0.17) if selected else Color(0.93, 0.87, 0.72)
		_hotbar_buttons[i].add_theme_stylebox_override("normal", _slot_style(bg))
		_hotbar_buttons[i].add_theme_stylebox_override("hover", _slot_style(bg.lightened(0.06)))
		_hotbar_buttons[i].add_theme_stylebox_override("pressed", _slot_style(bg.darkened(0.08)))
		if i < _hotbar_badges.size():
			_hotbar_badges[i].add_theme_color_override("font_color", Color(0.95, 0.88, 0.74) if selected else Color(0.30, 0.19, 0.12))
		if i < _hotbar_corner_labels.size():
			_hotbar_corner_labels[i].add_theme_color_override("font_color", Color(0.95, 0.88, 0.74) if selected else Color(0.30, 0.19, 0.12))


func refresh_hammer_slot() -> void:
	refresh_hotbar_styles()


func _is_on_hotbar(item_id: String) -> bool:
	return _hotbar_items.has(item_id)


func _build_hotbar() -> void:
	var bar := PanelContainer.new()
	bar.name = "Hotbar"
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.30, 0.19, 0.13, 0.96)
	box.border_color = Color(0.72, 0.55, 0.38)
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.content_margin_left = 6.0
	box.content_margin_right = 6.0
	box.content_margin_top = 6.0
	box.content_margin_bottom = 6.0
	box.anti_aliasing = true
	bar.add_theme_stylebox_override("panel", box)
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	_bar = bar
	bar.offset_left = -200.0
	bar.offset_right = 200.0
	bar.offset_top = -60.0
	bar.offset_bottom = -12.0
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	bar.add_child(row)
	row.add_child(_make_hammer_slot())
	row.add_child(_spacer())
	for i in 9:
		row.add_child(_make_hotbar_slot(i))
	row.add_child(_spacer())
	row.add_child(_make_backpack_slot())

## The bar stays the mockup's small size on any screen: about a third of
## the width, slots just big enough for a finger, icon inside its slot.
func _layout_hotbar() -> void:
	if _bar == null or _slots.is_empty():
		return
	var parent := get_parent()
	if parent is Control:
		size = (parent as Control).size
		position = (parent as Control).position
	var vw := size.x
	var total_w: float = clampf(vw * 0.35, 340.0, 920.0)
	# 11 slots + 10 separations of 5 + 2 spacers of 8 + margins of 6 a side.
	var slot_w: float = clampf((total_w - 78.0) / 11.0, 26.0, 56.0)
	var slot_h: float = slot_w * 0.92
	for slot in _slots:
		slot.custom_minimum_size = Vector2(slot_w, slot_h)
	_bar.offset_left = -total_w * 0.5
	_bar.offset_right = total_w * 0.5
	_bar.offset_top = -(slot_h + 12.0)
	_bar.offset_bottom = -12.0

func _spacer() -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(8, 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap

# ---------------------------------------------------------------- the panel --
func _make_arrow(flip: bool) -> Button:
	var arrow := Button.new()
	arrow.name = "PageRight" if flip else "PageLeft"
	arrow.text = ""
	arrow.focus_mode = Control.FOCUS_NONE
	arrow.custom_minimum_size = Vector2(36, 54)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		arrow.add_theme_stylebox_override(state, empty)
	var icon := ArrowIcon.new()
	icon.flip = flip
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	arrow.add_child(icon)
	arrow.pressed.connect(func() -> void:
		_page = clampi(_page + (1 if flip else -1), 0, PAGES - 1)
		_refresh_page())
	return arrow

func _build_panel() -> void:
	_panel_root = Control.new()
	_panel_root.name = "BackpackPanel"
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
	panel.custom_minimum_size = Vector2(620, 400)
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
	tab_label.text = "BACKPACK"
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
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	inset.add_child(row)
	_page_left = _make_arrow(false)
	row.add_child(_page_left)
	var grid_center := CenterContainer.new()
	grid_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(grid_center)
	var grid := GridContainer.new()
	grid.name = "SlotGrid"
	grid.columns = GRID_COLS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid_center.add_child(grid)
	for i in SLOTS_PER_PAGE:
		var slot := Panel.new()
		slot.name = "Slot%d" % i
		slot.custom_minimum_size = Vector2(54, 54)
		slot.add_theme_stylebox_override("panel", _slot_style(Color(0.38, 0.25, 0.17)))
		slot.set_meta("slot_index", i)
		slot.gui_input.connect(_on_panel_slot_input.bind(slot))
		grid.add_child(slot)
		_panel_slots.append(slot)
	_page_right = _make_arrow(true)
	row.add_child(_page_right)
	_refresh_page()

# ------------------------------------------------------------------- items --
func add_item(item_id: String) -> void:
	_items[item_id] = int(_items.get(item_id, 0)) + 1
	_save_items()
	_refresh_items()


func item_count(item_id: String) -> int:
	return int(_items.get(item_id, 0))


func _load_items() -> void:
	var cfg := ConfigFile.new()
	var loaded := cfg.load(SAVE_PATH) == OK
	if loaded and cfg.has_section("items"):
		for key in cfg.get_section_keys("items"):
			_items[key] = int(cfg.get_value("items", key, 0))
	_hotbar_items.clear()
	for i in 9:
		_hotbar_items.append(str(cfg.get_value("hotbar", "slot%d" % i, "")) if loaded else "")


func _save_items() -> void:
	var cfg := ConfigFile.new()
	for key in _items.keys():
		cfg.set_value("items", key, int(_items[key]))
	for i in _hotbar_items.size():
		cfg.set_value("hotbar", "slot%d" % i, _hotbar_items[i])
	cfg.save(SAVE_PATH)


func _refresh_items() -> void:
	for slot in _panel_slots:
		for child in slot.get_children():
			slot.remove_child(child)
			child.queue_free()
	var start := _page * SLOTS_PER_PAGE
	var on_hotbar := {}
	for held in _hotbar_items:
		if held != "":
			on_hotbar[held] = true
	for i in ITEM_ORDER.size():
		var slot_no := i - start
		if slot_no < 0 or slot_no >= _panel_slots.size():
			continue
		var count := item_count(ITEM_ORDER[i])
		if count <= 0 or on_hotbar.has(ITEM_ORDER[i]):
			continue
		var slot := _panel_slots[slot_no] as Control
		if ITEM_ORDER[i] == _pending_item:
			slot.add_theme_stylebox_override("panel", _slot_style(Color(0.16, 0.11, 0.08)))
		else:
			slot.add_theme_stylebox_override("panel", _slot_style(Color(0.38, 0.25, 0.17)))
		var icon := TextureRect.new()
		icon.texture = _png_texture("res://game/ui/icons/shop_%s.png" % ITEM_ORDER[i])
		icon.name = "ItemIcon"
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 6.0
		icon.offset_right = -6.0
		icon.offset_top = 6.0
		icon.offset_bottom = -6.0
		slot.add_child(icon)
		if count > 1:
			var badge := Label.new()
			badge.name = "ItemCount"
			badge.text = "x%d" % count
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.add_theme_font_override("font", _font)
			badge.add_theme_font_size_override("font_size", 14)
			badge.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
			badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			badge.offset_left = -34.0
			badge.offset_right = -4.0
			badge.offset_top = -22.0
			badge.offset_bottom = -3.0
			badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			slot.add_child(badge)
	_refresh_hotbar()


func _png_texture(path: String) -> Texture2D:
	# Packed textures are loaded from raw bytes in this game (there is no
	# import remap inside the packs for ResourceLoader to resolve).
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
		return ImageTexture.create_from_image(img)
	return null


func hotbar_item(index: int) -> String:
	if index < 0 or index >= _hotbar_items.size():
		return ""
	return _hotbar_items[index]


## Put a backpack piece into the long bottom hotbar: its own slot if it has
## one, else the first empty slot, else the first slot (replaced).
func assign_to_hotbar(item_id: String) -> int:
	if item_id == "" or _hotbar_items.is_empty():
		return -1
	for i in _hotbar_items.size():
		if _hotbar_items[i] == item_id:
			return i
	for i in _hotbar_items.size():
		if _hotbar_items[i] == "":
			_hotbar_items[i] = item_id
			_save_items()
			_refresh_hotbar()
			_refresh_items()
			return i
	_hotbar_items[0] = item_id
	_save_items()
	_refresh_hotbar()
	_refresh_items()
	return 0


func set_hotbar_item(index: int, item_id: String) -> void:
	if index < 0 or index >= _hotbar_items.size():
		return
	_hotbar_items[index] = item_id
	_save_items()
	_refresh_hotbar()
	_refresh_items()


## Spend one owned piece (building placement). False when none are left.
func take_item(item_id: String) -> bool:
	if item_count(item_id) <= 0:
		return false
	_items[item_id] = item_count(item_id) - 1
	if item_count(item_id) <= 0:
		for i in _hotbar_items.size():
			if _hotbar_items[i] == item_id:
				_hotbar_items[i] = ""
	_save_items()
	_refresh_items()
	refresh_hotbar_styles()
	return true


func _refresh_hotbar() -> void:
	var swept := false
	for i in _hotbar_items.size():
		var held: String = _hotbar_items[i]
		if held != "" and item_count(held) <= 0:
			_hotbar_items[i] = ""
			swept = true
	if swept:
		_save_items()
	for i in _hotbar_icons.size():
		var item_id := hotbar_item(i)
		var icon := _hotbar_icons[i]
		var badge := _hotbar_badges[i]
		if item_id == "":
			icon.texture = null
			badge.text = ""
			continue
		icon.texture = _png_texture("res://game/ui/icons/shop_%s.png" % item_id)
		var owned := item_count(item_id)
		icon.modulate.a = 1.0 if owned > 0 else 0.35
		badge.text = "x%d" % owned if owned > 1 else ""


func _on_hotbar_slot_pressed(index: int) -> void:
	if _panel_root.visible:
		_hotbar_pressed_while_panel_open(index)
		return
	if placement == null:
		return
	var item_id := hotbar_item(index)
	if item_id == "":
		return
	if bool(placement.call("is_active")) and str(placement.call("current_item")) == item_id:
		placement.call("cancel")
	else:
		placement.call("begin", item_id)


## With the box open, tapping a hotbar slot either takes the picked
## backpack piece (the old occupant returns to the box), or, with
## nothing picked, sends the slot's piece back into the box.
func _hotbar_pressed_while_panel_open(index: int) -> void:
	if index < 0 or index >= _hotbar_items.size():
		return
	if _pending_item != "":
		_hotbar_items[index] = _pending_item
		_pending_item = ""
		_save_items()
		_refresh_items()
		refresh_hotbar_styles()
	elif _hotbar_items[index] != "":
		_hotbar_items[index] = ""
		_save_items()
		_refresh_items()
		refresh_hotbar_styles()


func _on_panel_slot_input(event: InputEvent, slot: Control) -> void:
	if not (event is InputEventMouseButton):
		return
	var click := event as InputEventMouseButton
	if not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var global_no := _page * SLOTS_PER_PAGE + int(slot.get_meta("slot_index"))
	if global_no < 0 or global_no >= ITEM_ORDER.size():
		return
	var item_id: String = ITEM_ORDER[global_no]
	if item_count(item_id) <= 0 or _is_on_hotbar(item_id):
		return
	_pending_item = "" if _pending_item == item_id else item_id
	_refresh_items()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if _panel_root.visible and key_event.keycode == KEY_ESCAPE:
		close_panel()
		get_viewport().set_input_as_handled()
		return
	if not _panel_root.visible and placement != null:
		for i in 9:
			if key_event.keycode == KEY_1 + i:
				_on_hotbar_slot_pressed(i)
				get_viewport().set_input_as_handled()
				return
