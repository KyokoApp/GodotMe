extends Control
class_name RpgFullMap
## Calm RPG world map showing both islands and tappable teleport medallions.
## Opened by tapping the minimap. Tapping a teleport icon warps Zhao there
## while briefly showing the RPG loading screen to prepare/load the world.

signal teleport_requested(dest_id: String, world_pos: Vector2, label: String, icon_key: String)
signal closed

const STYLE := preload("res://game/characters/HudStyle.gd")
const FONT_PATH := "res://game/hud/hud_label.ttf"
const ISLAND_PIC_PATH := "res://game/hud/island.webp"
const FAR_PIC_PATH := "res://game/world/railway/map.webp"
const ISLAND_JSON_PATH := "res://game/world/island.json"
const FAR_JSON_PATH := "res://game/world/railway/far.json"
const CLIFF_PIC_PATH := "res://game/world/railway/cliff_map.webp"
const CLIFF_JSON_PATH := "res://game/world/railway/cliff.json"

const DESTINATIONS: Array[Dictionary] = [
	{
		"id": "home",
		"name": "Rumah",
		"note": "Titik pulang di dekat rumah",
		"pos": Vector2(-40.4, 16.8),
		"icon": "house",
		"island": "Pulau Awal",
		"lbl_side": "br",
	},
	{
		"id": "house_front",
		"name": "Teras Rumah",
		"note": "Di depan pintu kayu rumah",
		"pos": Vector2(-56.8, 31.4),
		"icon": "door",
		"island": "Pulau Awal",
		"lbl_side": "bl",
	},
	{
		"id": "station",
		"name": "Stasiun Pantai",
		"note": "Peron kereta pesisir utara",
		"pos": Vector2(43.6, -35.6),
		"icon": "station",
		"island": "Pulau Awal",
		"lbl_side": "br",
	},
	{
		"id": "lake",
		"name": "Tepi Danau",
		"note": "Pesisir danau yang tenang",
		"pos": Vector2(3.4, -9.2),
		"icon": "lake",
		"island": "Pulau Awal",
		"lbl_side": "br",
	},
	{
		"id": "forest",
		"name": "Hutan Barat",
		"note": "Pelataran teduh di tengah hutan",
		"pos": Vector2(-43.6, -6.2),
		"icon": "waypoint",
		"island": "Pulau Awal",
		"lbl_side": "tr",
	},
	{
		"id": "arena",
		"name": "Arena",
		"note": "Pelataran tenggara",
		"pos": Vector2(52.8, 28.5),
		"icon": "arena",
		"island": "Pulau Awal",
		"lbl_side": "br",
	},
	{
		"id": "shop",
		"name": "Toko Lavender",
		"note": "Rumah toko di padang barat; makanan dan minuman",
		"pos": Vector2(-102.0, 28.8),
		"icon": "house",
		"island": "Pulau Awal",
		"lbl_side": "br",
	},
	{
		"id": "far_station",
		"name": "Stasiun Jauh",
		"note": "Peron kereta di Pulau Jauh",
		"pos": Vector2(159.0, -430.0),
		"icon": "station",
		"island": "Pulau Jauh",
		"lbl_side": "tr",
	},
	{
		"id": "far_valley",
		"name": "Lembah Jauh",
		"note": "Padang tenang di kaki gunung Pulau Jauh",
		"pos": Vector2(210.0, -425.0),
		"icon": "island",
		"island": "Pulau Jauh",
		"lbl_side": "br",
	},
	{
		"id": "cliff_station",
		"name": "Stasiun Tebing",
		"note": "Peron kereta di Pulau Tebing",
		"pos": Vector2(-56.0, -747.0),
		"icon": "station",
		"island": "Pulau Tebing",
		"lbl_side": "br",
	},
	{
		"id": "cliff_peaks",
		"name": "Kaki Puncak Tebing",
		"note": "Di bawah dua gunung salju Pulau Tebing",
		"pos": Vector2(-180.0, -820.0),
		"icon": "waypoint",
		"island": "Pulau Tebing",
		"lbl_side": "bl",
	},
	{
		"id": "cliff_lake",
		"name": "Danau Tebing",
		"note": "Tepi danau di Pulau Tebing",
		"pos": Vector2(-92.0, -812.0),
		"icon": "lake",
		"island": "Pulau Tebing",
		"lbl_side": "br",
	},
]

var is_open: bool = false
var player: Node3D = null

var _font: Font = null
var _island_tex: Texture2D = null
var _far_tex: Texture2D = null
var _cliff_tex: Texture2D = null
var _island_rect := Rect2(-172.8, -52.8, 259.2, 105.6)
var _far_rect := Rect2(145.0, -494.0, 210.0, 136.0)
var _cliff_rect := Rect2(-330.0, -945.0, 340.0, 230.0)
var _world_bounds := Rect2(-96.0, -262.0, 268.0, 324.0)
var _route := PackedVector2Array()
var _icons: Dictionary = {}

var _hovered_id: String = ""
var _selected_id: String = "home"
var _close_rect := Rect2()
const CLOCK_PRESETS := [["Fajar", 6.0], ["Siang", 12.0], ["Senja", 18.0], ["Malam", 0.0]]
var _clock_chips: Array = [] # Each: {rect, hour}, the time-of-day buttons.
var _list_rects: Array[Dictionary] = []
var _map_rect := Rect2()
var _icon_screen_pos: Dictionary = {}
var _cached_lines := PackedVector2Array()
var _lines_ready := false
var _active_wash: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	visible = false
	name = "FullMap"
	_load_assets()


func _load_assets() -> void:
	if _font == null:
		_font = STYLE.font()
		if _font == null:
			_font = ThemeDB.fallback_font
	if _island_tex == null:
		_island_tex = _load_webp(ISLAND_PIC_PATH)
	if _far_tex == null:
		_far_tex = _load_webp(FAR_PIC_PATH)
	if _cliff_tex == null:
		_cliff_tex = _load_webp(CLIFF_PIC_PATH)
	if FileAccess.file_exists(ISLAND_JSON_PATH):
		var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ISLAND_JSON_PATH))
		var w := Vector2(float(plan.world[0]), float(plan.world[1]))
		var iat := Vector2(float(plan.at[0]), float(plan.at[1])) if plan.has("at") else Vector2.ZERO
		_island_rect = Rect2(iat - w * 0.5, w)
	if FileAccess.file_exists(FAR_JSON_PATH):
		var far: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FAR_JSON_PATH))
		var fw := Vector2(float(far.world[0]), float(far.world[1]))
		var at := Vector2(float(far.at[0]), float(far.at[1]))
		_far_rect = Rect2(at - fw * 0.5, fw)
	if FileAccess.file_exists(CLIFF_JSON_PATH):
		var cliff: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CLIFF_JSON_PATH))
		var cw := Vector2(float(cliff.world[0]), float(cliff.world[1]))
		var cat := Vector2(float(cliff.at[0]), float(cliff.at[1]))
		_cliff_rect = Rect2(cat - cw * 0.5, cw)
	# Compute clean combined world bounds with balanced padding
	var combined := _island_rect.merge(_far_rect).merge(_cliff_rect)
	_world_bounds = combined.grow(12.0)
	for d in DESTINATIONS:
		var key: String = d.icon
		if not _icons.has(key):
			var p := "res://game/ui/icons/icon_%s.png" % key
			_icons[key] = _load_png(p)
	if not _icons.has("close"):
		_icons["close"] = _load_png("res://game/ui/icons/icon_close.png")
	if not _icons.has("map"):
		_icons["map"] = _load_png("res://game/ui/icons/icon_map.png")
	if not _icons.has("waypoint"):
		_icons["waypoint"] = _load_png("res://game/ui/icons/icon_waypoint.png")


func _load_png(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return null
	return ImageTexture.create_from_image(img)


func _load_webp(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var img := Image.new()
	if img.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func open_map() -> void:
	_load_assets()
	_lines_ready = false
	_refresh_rail_route()
	_hovered_id = ""
	_selected_id = "home"
	_active_wash = 0.0
	is_open = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func close_map() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	closed.emit()


func get_destinations() -> Array[Dictionary]:
	return DESTINATIONS


func teleport_to_id(dest_id: String) -> bool:
	for d in DESTINATIONS:
		if d.id == dest_id:
			var pos: Vector2 = d.pos
			if dest_id == "home" and player != null and is_instance_valid(player):
				var hp: Vector3 = player.get("home")
				if hp != Vector3.ZERO:
					pos = Vector2(hp.x, hp.z)
			var label: String = d.name
			var icon_key: String = d.icon
			close_map()
			teleport_requested.emit(dest_id, pos, label, icon_key)
			return true
	return false


func _process(delta: float) -> void:
	if not is_open:
		return
	_active_wash = minf(1.0, _active_wash + delta * 6.0)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_ESCAPE or ke.keycode == KEY_M:
			close_map()
			accept_event()
			return
		if ke.keycode >= KEY_1 and ke.keycode <= KEY_8:
			var idx := int(ke.keycode - KEY_1)
			if idx >= 0 and idx < DESTINATIONS.size():
				teleport_to_id(DESTINATIONS[idx].id)
				accept_event()
				return
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_hovered_id = _hit_test_dest(mm.position)
		if _hovered_id != "":
			_selected_id = _hovered_id
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_tap((event as InputEventMouseButton).position)
		accept_event()
	elif event is InputEventScreenTouch and event.pressed:
		_handle_tap((event as InputEventScreenTouch).position)
		accept_event()


func _handle_tap(pt: Vector2) -> void:
	if _close_rect.has_point(pt):
		close_map()
		return
	for chip: Dictionary in _clock_chips:
		if (chip.rect as Rect2).has_point(pt):
			var weather := get_tree().get_first_node_in_group("weather")
			if weather != null:
				weather.call("set_hour", float(chip.hour))
			return
	var hit_id := _hit_test_dest(pt)
	if hit_id != "":
		teleport_to_id(hit_id)
		return
	# Tapping the dark outer backdrop outside the calm board closes the map
	var vw := size.x
	var vh := size.y
	var scale_f := _ui_scale(vw, vh)
	var board := _board_rect(vw, vh, scale_f)
	if not board.has_point(pt):
		close_map()


func _hit_test_dest(pt: Vector2) -> String:
	# Check map teleport medallions first (generous touch target!)
	var icon_r := clampf(minf(_map_rect.size.x, _map_rect.size.y) * 0.068, 18.0, 30.0)
	for id in _icon_screen_pos.keys():
		var center: Vector2 = _icon_screen_pos[id]
		if center.distance_to(pt) <= icon_r:
			return id
	# Also allow tapping a destination row in the calm side list
	for item in _list_rects:
		var r: Rect2 = item.rect
		if r.has_point(pt):
			return String(item.id)
	return ""


func _ui_scale(vw: float, vh: float) -> float:
	return clampf(minf(vw / 1280.0, vh / 720.0), 0.52, 1.30)


func _board_rect(vw: float, vh: float, s: float) -> Rect2:
	var bw := minf(vw * 0.90, 1120.0 * s)
	var bh := minf(vh * 0.90, 640.0 * s)
	return Rect2(roundf((vw - bw) * 0.5), roundf((vh - bh) * 0.5), roundf(bw), roundf(bh))


func _world_to_map(wp: Vector2) -> Vector2:
	var u := (wp.x - _world_bounds.position.x) / maxf(1.0, _world_bounds.size.x)
	var v := (wp.y - _world_bounds.position.y) / maxf(1.0, _world_bounds.size.y)
	return _map_rect.position + Vector2(u * _map_rect.size.x, v * _map_rect.size.y)


func _world_rect_to_map(wr: Rect2) -> Rect2:
	var p0 := _world_to_map(wr.position)
	var p1 := _world_to_map(wr.end)
	return Rect2(p0, p1 - p0)


func _refresh_rail_route() -> void:
	if _lines_ready:
		return
	_lines_ready = true
	_cached_lines.clear()
	if player != null and is_instance_valid(player):
		var w := player.get_parent()
		if w != null:
			var rw := w.get_node_or_null("Railway")
			if rw != null and rw.get("line") != null:
				var line_obj: RefCounted = rw.get("line")
				var n := 160
				for i in range(n + 1):
					var s: float = float(line_obj.get("length")) * float(i) / float(n)
					_cached_lines.append(line_obj.call("at", s))
				return
	if FileAccess.file_exists("res://game/world/railway/route.json"):
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/world/railway/route.json"))
		var pts: Array = data.get("route", [])
		for p in pts:
			_cached_lines.append(Vector2(float(p[0]), float(p[1])))


func _draw() -> void:
	if not is_open:
		return
	var vw := size.x
	var vh := size.y
	if vw < 10.0 or vh < 10.0:
		return
	var s := _ui_scale(vw, vh)
	var a := clampf(_active_wash, 0.05, 1.0)
	var board := _board_rect(vw, vh, s)

	# Calm darkened atmospheric backdrop
	draw_rect(Rect2(Vector2.ZERO, Vector2(vw, vh)), Color(0.06, 0.09, 0.08, 0.80 * a))

	# Calm RPG slate-parchment board
	draw_rect(board.grow(3.0 * s), Color(0.04, 0.06, 0.05, 0.72 * a))
	draw_rect(board, Color(0.11, 0.15, 0.14, 0.97 * a))
	draw_rect(board, Color(0.68, 0.61, 0.49, 0.88 * a), false, maxf(1.5, 2.0 * s))
	draw_rect(board.grow(-6.0 * s), Color(0.68, 0.61, 0.49, 0.30 * a), false, 1.0)

	var pad := roundf(22.0 * s)
	var header_h := roundf(56.0 * s)
	var inner := Rect2(board.position + Vector2(pad, pad), board.size - Vector2(pad * 2.0, pad * 2.0))

	# Header bar: Map emblem + "PETA DUNIA" + calm "Tutup" button
	var icon_hdr := roundf(36.0 * s)
	if _icons.has("map"):
		draw_texture_rect(_icons["map"], Rect2(Vector2(inner.position.x, inner.position.y + roundf(2.0 * s)), Vector2(icon_hdr, icon_hdr)), false, Color(1, 1, 1, a))
	var title_sz := maxi(18, roundi(26.0 * s))
	draw_string(_font, Vector2(inner.position.x + icon_hdr + roundf(12.0 * s), inner.position.y + roundf(28.0 * s)),
		"PETA DUNIA", HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz, Color(0.93, 0.90, 0.83, a))

	var sub_hdr := "Ketuk ikon tujuan untuk teleport"
	var sub_sz := maxi(11, roundi(15.0 * s))
	draw_string(_font, Vector2(inner.position.x + icon_hdr + roundf(22.0 * s) + _font.get_string_size("PETA DUNIA", HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz).x, inner.position.y + roundf(27.0 * s)),
		sub_hdr, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_sz, Color(0.74, 0.72, 0.65, 0.88 * a))

	# Calm "Tutup" button top-right
	var close_w := roundf(106.0 * s)
	var close_h := roundf(38.0 * s)
	_close_rect = Rect2(Vector2(inner.end.x - close_w, inner.position.y + roundf(2.0 * s)), Vector2(close_w, close_h))
	draw_rect(_close_rect, Color(0.18, 0.24, 0.22, 0.95 * a))
	draw_rect(_close_rect, Color(0.72, 0.65, 0.53, 0.80 * a), false, maxf(1.0, 1.5 * s))
	var c_icon := roundf(22.0 * s)
	if _icons.has("close"):
		draw_texture_rect(_icons["close"], Rect2(_close_rect.position + Vector2(8.0 * s, (close_h - c_icon) * 0.5), Vector2(c_icon, c_icon)), false, Color(1, 1, 1, a))
	draw_string(_font, Vector2(_close_rect.position.x + c_icon + 12.0 * s, _close_rect.position.y + close_h * 0.68),
		"Tutup", HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(13, roundi(18.0 * s)), Color(0.92, 0.89, 0.82, a))

	# Subtle antique-bronze divider below header
	var div_y := roundf(inner.position.y + header_h - roundf(6.0 * s))
	draw_line(Vector2(inner.position.x, div_y), Vector2(inner.end.x, div_y), Color(0.68, 0.61, 0.49, 0.42 * a), maxf(1.0, 1.2 * s))

	# Split body into calm Map Canvas (left/center) and calm Destination Panel (right)
	# The clock row: the time of day, and buttons that jump the day to dawn, noon, dusk or midnight.
	var row := Rect2(Vector2(inner.position.x, div_y + roundf(10.0 * s)), Vector2(inner.size.x, roundf(34.0 * s)))
	_draw_clock_row(row, s, a)
	var top := row.end.y + roundf(12.0 * s)
	var body := Rect2(Vector2(inner.position.x, top), Vector2(inner.size.x, inner.end.y - top))
	var list_w := roundf(clampf(body.size.x * 0.30, 185.0 * s, 290.0 * s))
	var gap := roundf(18.0 * s)
	var map_box := Rect2(body.position, Vector2(maxf(120.0, body.size.x - list_w - gap), body.size.y))

	_draw_map_canvas(map_box, s, a)
	_draw_destination_list(Rect2(Vector2(map_box.end.x + gap, body.position.y), Vector2(list_w, body.size.y)), s, a)


func _draw_clock_row(row: Rect2, s: float, a: float) -> void:
	_clock_chips.clear()
	var weather := get_tree().get_first_node_in_group("weather")
	var hour := float(weather.call("hour")) if weather != null else 9.0
	var font_sz := maxi(12, roundi(16.0 * s))
	draw_string(_font, Vector2(row.position.x, row.position.y + row.size.y * 0.70), "Waktu %02d.%02d" % [int(hour), int(fmod(hour * 60.0, 60.0))], HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, Color(0.93, 0.90, 0.83, a))
	var x := row.position.x + roundf(170.0 * s)
	for preset in CLOCK_PRESETS:
		var chip_w := roundf(128.0 * s)
		var chip := Rect2(Vector2(x, row.position.y), Vector2(chip_w, row.size.y))
		draw_rect(chip, Color(0.18, 0.24, 0.22, 0.95 * a))
		draw_rect(chip, Color(0.72, 0.65, 0.53, 0.80 * a), false, maxf(1.0, 1.5 * s))
		var text := "%s %02d.00" % [preset[0], int(preset[1])]
		draw_string(_font, Vector2(chip.position.x + roundf(10.0 * s), chip.position.y + row.size.y * 0.68), text, HORIZONTAL_ALIGNMENT_LEFT, chip_w - roundf(14.0 * s), maxi(11, roundi(14.0 * s)), Color(0.92, 0.89, 0.82, a))
		_clock_chips.append({"rect": chip, "hour": float(preset[1])})
		x += chip_w + roundf(8.0 * s)

func _draw_map_canvas(box: Rect2, s: float, a: float) -> void:
	draw_rect(box, Color(0.13, 0.18, 0.18, 0.98 * a))
	draw_rect(box, Color(0.62, 0.56, 0.45, 0.65 * a), false, maxf(1.0, 1.5 * s))

	# Fit combined world bounds cleanly centered inside map_box preserving 1:1 aspect
	var aspect := _world_bounds.size.x / maxf(1.0, _world_bounds.size.y)
	var margin := roundf(16.0 * s)
	var avail := box.grow(-margin)
	var mw := avail.size.x
	var mh := mw / aspect
	if mh > avail.size.y:
		mh = avail.size.y
		mw = mh * aspect
	_map_rect = Rect2(
		roundf(avail.position.x + (avail.size.x - mw) * 0.5),
		roundf(avail.position.y + (avail.size.y - mh) * 0.5),
		roundf(mw),
		roundf(mh)
	)

	# Subtle cartographic sea grid lines
	var grid_col := Color(0.72, 0.76, 0.72, 0.08 * a)
	for i in range(1, 6):
		var gx := _map_rect.position.x + _map_rect.size.x * float(i) / 6.0
		var gy := _map_rect.position.y + _map_rect.size.y * float(i) / 6.0
		draw_line(Vector2(gx, _map_rect.position.y), Vector2(gx, _map_rect.end.y), grid_col, 1.0)
		draw_line(Vector2(_map_rect.position.x, gy), Vector2(_map_rect.end.x, gy), grid_col, 1.0)

	# Draw BOTH islands softly muted in calm RPG cartographic tones
	if _far_tex != null:
		var fr := _world_rect_to_map(_far_rect)
		draw_texture_rect(_far_tex, fr, false, Color(0.84, 0.87, 0.84, 0.92 * a))
	if _cliff_tex != null:
		var cr := _world_rect_to_map(_cliff_rect)
		draw_texture_rect(_cliff_tex, cr, false, Color(0.84, 0.87, 0.84, 0.92 * a))
	if _island_tex != null:
		var ir := _world_rect_to_map(_island_rect)
		draw_texture_rect(_island_tex, ir, false, Color(0.84, 0.87, 0.84, 0.92 * a))

	# Gentle muted parchment veil over sea for cohesive calm RPG palette
	draw_rect(_map_rect, Color(0.11, 0.16, 0.16, 0.24 * a))

	# Draw railway loop connecting both islands
	if _cached_lines.size() >= 2:
		var poly := PackedVector2Array()
		for pt in _cached_lines:
			poly.append(_world_to_map(pt))
		draw_polyline(poly, Color(0.14, 0.12, 0.10, 0.65 * a), maxf(2.2, 3.0 * s), true)
		draw_polyline(poly, Color(0.86, 0.78, 0.62, 0.72 * a), maxf(1.2, 1.6 * s), true)

	# Live train position dot if available
	var train_pos := _train_world_pos()
	if train_pos != Vector2.INF:
		var tp := _world_to_map(train_pos)
		draw_circle(tp, maxf(3.0, 4.5 * s), Color(0.92, 0.88, 0.78, 0.95 * a))
		draw_arc(tp, maxf(5.5, 8.0 * s), 0.0, TAU, 20, Color(0.75, 0.68, 0.54, 0.80 * a), 1.5)

	# Calm island titles
	var lbl_sz := maxi(11, roundi(15.0 * s))
	var first_label_pos := _world_to_map(Vector2(-2.0, 45.0))
	var far_label_pos := _world_to_map(Vector2(250.0, -372.0))
	var cliff_label_pos := _world_to_map(Vector2(-160.0, -758.0))
	_draw_centered_shadowed("Pulau Awal", first_label_pos, lbl_sz, Color(0.91, 0.88, 0.80, 0.86 * a))
	_draw_centered_shadowed("Pulau Jauh", far_label_pos, lbl_sz, Color(0.91, 0.88, 0.80, 0.86 * a))
	_draw_centered_shadowed("Pulau Tebing", cliff_label_pos, lbl_sz, Color(0.91, 0.88, 0.80, 0.86 * a))

	# Zhao's current position marker
	var zhao_wp := _player_world_pos()
	if zhao_wp != Vector2.INF:
		var zp := _world_to_map(zhao_wp)
		var zr := maxf(4.5, 7.0 * s)
		draw_circle(zp, zr * 2.1, Color(0.85, 0.90, 0.82, 0.22 * a))
		draw_circle(zp, zr * 1.2, Color(0.10, 0.15, 0.14, 0.95 * a))
		draw_colored_polygon(PackedVector2Array([
			Vector2(zp.x, zp.y - zr),
			Vector2(zp.x + zr * 0.8, zp.y),
			Vector2(zp.x, zp.y + zr),
			Vector2(zp.x - zr * 0.8, zp.y),
		]), Color(0.94, 0.92, 0.84, 0.98 * a))

	# Tappable Teleport Medallions across both islands
	_icon_screen_pos.clear()
	var icon_sz := clampf(minf(_map_rect.size.x, _map_rect.size.y) * 0.138, 24.0, 42.0 * s)
	var dest_lbl_sz := maxi(9, roundi(11.8 * s))

	for d in DESTINATIONS:
		var id: String = d.id
		var wp: Vector2 = d.pos
		var pt := _world_to_map(wp)
		_icon_screen_pos[id] = pt
		var is_hi := (id == _hovered_id or id == _selected_id)
		var cur_sz := icon_sz * (1.16 if is_hi else 1.0)

		# Soft calm selection halo
		if is_hi:
			draw_circle(pt, cur_sz * 0.62, Color(0.84, 0.80, 0.68, 0.25 * a))
			draw_arc(pt, cur_sz * 0.58, 0.0, TAU, 28, Color(0.90, 0.85, 0.72, 0.92 * a), maxf(1.5, 2.2 * s))

		var r := Rect2(roundf(pt.x - cur_sz * 0.5), roundf(pt.y - cur_sz * 0.5), roundf(cur_sz), roundf(cur_sz))
		var icon_key: String = d.icon
		if _icons.has(icon_key):
			draw_texture_rect(_icons[icon_key], r, false, Color(1.0, 1.0, 1.0, a))
		elif _icons.has("waypoint"):
			draw_texture_rect(_icons["waypoint"], r, false, Color(1.0, 1.0, 1.0, a))

		# Crisp readable destination tag placed cleanly without collisions
		var side: String = String(d.get("lbl_side", "b"))
		var txt: String = d.name
		var tsz := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, dest_lbl_sz)
		var pill_pad_x := maxf(4.0, 6.0 * s)
		var pill_pad_y := maxf(2.0, 2.5 * s)
		var half_w := tsz.x * 0.5 + pill_pad_x
		var half_h := tsz.y * 0.5 + pill_pad_y
		var lx := pt.x
		var ly := pt.y + cur_sz * 0.66
		if side == "tl":
			lx = pt.x - half_w - cur_sz * 0.42
			ly = pt.y - cur_sz * 0.58
		elif side == "tr":
			lx = pt.x + half_w + cur_sz * 0.42
			ly = pt.y - cur_sz * 0.58
		elif side == "bl":
			lx = pt.x - half_w - cur_sz * 0.34
			ly = pt.y + cur_sz * 0.64
		elif side == "br":
			lx = pt.x + half_w + cur_sz * 0.30
			ly = pt.y + cur_sz * 0.64
		elif side == "t":
			ly = pt.y - cur_sz * 0.68
		# Keep label inside map frame
		lx = clampf(lx, _map_rect.position.x + half_w + 2.0, _map_rect.end.x - half_w - 2.0)
		ly = clampf(ly, _map_rect.position.y + half_h + 2.0, _map_rect.end.y - half_h - 2.0)
		var pill := Rect2(roundf(lx - half_w), roundf(ly - half_h), roundf(half_w * 2.0), roundf(half_h * 2.0))
		draw_rect(pill, Color(0.07, 0.10, 0.09, (0.86 if is_hi else 0.72) * a))
		draw_rect(pill, Color(0.82, 0.76, 0.62, (0.75 if is_hi else 0.22) * a), false, 1.0)
		_draw_centered_shadowed(txt, Vector2(roundf(lx), roundf(ly)), dest_lbl_sz, Color(0.98, 0.96, 0.90, a) if is_hi else Color(0.88, 0.86, 0.80, 0.94 * a))


func _draw_destination_list(box: Rect2, s: float, a: float) -> void:
	draw_rect(box, Color(0.09, 0.13, 0.12, 0.94 * a))
	draw_rect(box, Color(0.62, 0.56, 0.45, 0.52 * a), false, maxf(1.0, 1.2 * s))

	var pad := roundf(12.0 * s)
	var title_sz := maxi(13, roundi(17.0 * s))
	draw_string(_font, Vector2(box.position.x + pad, box.position.y + pad + title_sz),
		"Titik Teleport", HORIZONTAL_ALIGNMENT_LEFT, -1, title_sz, Color(0.90, 0.87, 0.80, a))

	var hint_sz := maxi(10, roundi(13.0 * s))
	draw_string(_font, Vector2(box.position.x + pad, box.position.y + pad + title_sz + hint_sz + roundf(4.0 * s)),
		"Ketuk ikon di peta atau daftar", HORIZONTAL_ALIGNMENT_LEFT, -1, hint_sz, Color(0.71, 0.69, 0.62, 0.88 * a))

	var y := roundf(box.position.y + pad + title_sz + hint_sz + roundf(16.0 * s))
	var avail_h := box.end.y - y - pad
	var row_gap := roundf(6.0 * s)
	var row_h := clampf((avail_h - row_gap * (DESTINATIONS.size() - 1)) / float(DESTINATIONS.size()), 26.0 * s, 54.0 * s)
	var icon_sz := minf(roundf(32.0 * s), row_h - roundf(6.0 * s))
	var name_sz := maxi(11, roundi(15.5 * s))

	_list_rects.clear()
	for i in range(DESTINATIONS.size()):
		var d: Dictionary = DESTINATIONS[i]
		var id: String = d.id
		var rr := Rect2(Vector2(box.position.x + pad, y), Vector2(box.size.x - pad * 2.0, row_h))
		_list_rects.append({"id": id, "rect": rr})

		var is_hi := (id == _hovered_id or id == _selected_id)
		var bg := Color(0.24, 0.31, 0.28, 0.95 * a) if is_hi else Color(0.15, 0.20, 0.18, 0.85 * a)
		var border := Color(0.82, 0.76, 0.63, 0.90 * a) if is_hi else Color(0.55, 0.50, 0.42, 0.35 * a)
		draw_rect(rr, bg)
		draw_rect(rr, border, false, maxf(1.0, 1.4 * s) if is_hi else 1.0)

		if _icons.has(d.icon):
			var ip := Vector2(rr.position.x + roundf(6.0 * s), roundf(rr.position.y + (row_h - icon_sz) * 0.5))
			draw_texture_rect(_icons[d.icon], Rect2(ip, Vector2(icon_sz, icon_sz)), false, Color(1, 1, 1, a))

		var tx := rr.position.x + icon_sz + roundf(12.0 * s)
		var ty := roundf(rr.position.y + row_h * 0.65)
		var tcol := Color(0.96, 0.94, 0.87, a) if is_hi else Color(0.84, 0.82, 0.75, 0.92 * a)
		draw_string(_font, Vector2(tx, ty), d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, name_sz, tcol)

		# Tiny index badge on right edge (1-8) for keyboard convenience without clutter
		var key_txt := str(i + 1)
		var kw := _font.get_string_size(key_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_sz).x
		draw_string(_font, Vector2(rr.end.x - kw - roundf(8.0 * s), ty),
			key_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_sz, Color(0.66, 0.63, 0.56, 0.75 * a))

		y += row_h + row_gap


func _draw_centered_shadowed(text: String, center_pos: Vector2, font_size: int, col: Color) -> void:
	var sz := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var p := Vector2(roundf(center_pos.x - sz.x * 0.5), roundf(center_pos.y + sz.y * 0.32))
	draw_string(_font, p + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.05, 0.07, 0.07, col.a * 0.92))
	draw_string(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)


func _player_world_pos() -> Vector2:
	if player == null or not is_instance_valid(player):
		return Vector2.INF
	if player.get("inside_house") == true:
		var w := player.get_parent()
		if w != null and w.get("_house_pos") is Vector2:
			return w.get("_house_pos")
		return Vector2(-57.6, 25.4)
	var g: Vector3 = player.global_position
	return Vector2(g.x, g.z)


func _train_world_pos() -> Vector2:
	if player == null or not is_instance_valid(player):
		return Vector2.INF
	var w := player.get_parent()
	if w == null:
		return Vector2.INF
	var rw := w.get_node_or_null("Railway")
	if rw != null and rw.get("train") != null:
		var tr: Node3D = rw.get("train")
		var g := tr.global_position
		return Vector2(g.x, g.z)
	return Vector2.INF
