extends Control
## Lavender's food-and-drink counter panel: she sells what the kitchen
## behind her has, wood and stone are her coin, and everything is eaten
## or drunk on the spot, mending Zhao's health. Opened from the shop
## house door offer while she stands within word of Zhao.

const STYLE = preload("res://game/characters/HudStyle.gd")
const ITEM_ART := preload("res://game/characters/ItemArt.gd")
const WORLD_ART := preload("res://game/world/WorldArt.gd")

# Icons: the kawaii cafe pack (ui/food, itch.io) carries nine of the
# eleven dishes (candy, donut, bread, cupcake, berry drink, warm spiced
# cup, macaron, sushi, travel pastry); the drawn ItemArt apple and soup
# bowl cover the two the pack has no match for. Listed by mending power,
# cheapest first. The row list scrolls inside the panel (LavenderScroll)
# so every Beli button stays reachable without growing the panel.
const MENU: Array = [
	{"name": "Permen Warna-warni", "note": "Manis kecil penutup mulut", "heal": 40, "wood": 2, "stone": 0, "icon_png": "candy"},
	{"name": "Apel Segar", "note": "Petik dari kebun belakang", "heal": 80, "wood": 4, "stone": 0, "icon": "food_apple"},
	{"name": "Donat Gula Hangat", "note": "Empuk, tabur gula", "heal": 110, "wood": 5, "stone": 0, "icon_png": "donut"},
	{"name": "Roti Panggang", "note": "Hangat dari tungku", "heal": 150, "wood": 6, "stone": 0, "icon_png": "bread_loaf"},
	{"name": "Cupcake Krim Beri", "note": "Lembut dengan ceri di atasnya", "heal": 185, "wood": 7, "stone": 1, "icon_png": "cupcake"},
	{"name": "Jus Beri Hutan", "note": "Manis, dingin, berkilau", "heal": 210, "wood": 9, "stone": 2, "icon_png": "bubble_tea"},
	{"name": "Susu Hangat Berempah", "note": "Untuk malam dingin", "heal": 260, "wood": 2, "stone": 8, "icon_png": "coffee_cup"},
	{"name": "Makaron Warna-warni", "note": "Renyah kecil isi krim", "heal": 330, "wood": 3, "stone": 7, "icon_png": "macaron"},
	{"name": "Sushi Pantai Barat", "note": "Ikan segar, nasi hangat", "heal": 370, "wood": 10, "stone": 3, "icon_png": "sushi"},
	{"name": "Sup Jamur Lavender", "note": "Resep andalan rumah ini", "heal": 420, "wood": 12, "stone": 6, "icon": "food_soup"},
	{"name": "Paket Perjalanan Penuh", "note": "Roti, sup dan jus sekaligus", "heal": 9999, "wood": 18, "stone": 12, "icon_png": "croissant"},
]

# Selling gathered stock back: coins are a separate purse (the HUD coin
# chip); food still trades in wood/stone, so no buy/sell loop can profit.
const WOOD_SELL := 2 # Coins per wood.
const STONE_SELL := 4 # Coins per stone.

var shop: Node3D = null
var is_open := false

var _font: Font = null
var _root: Control = null
var _farm: Node = null
var _player: Node3D = null
var _counts_label: Label = null
var _status_label: Label = null
var _buy_buttons: Array[Button] = []
var _panel: Panel = null

# Lavender's voice (ShopHouse owns the node; lines are 1..8, see
# LavenderVoice.gd): greeting and suggestion on open, thanks on a buy,
# how-to-pay when short, goodbye on close, night line after dark, and
# the food/drink lines while Zhao browses.
var _voice: Node = null
var _line_queue: Array[int] = []
var _idle_stage := 0
var _idle_left := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = STYLE.font()
	_build()
	_root.visible = false


func _resolve_voice() -> void:
	if _voice == null and shop != null and shop.has_method("voice"):
		_voice = shop.call("voice") as Node
	if _voice != null and not _voice.is_connected("finished_line", _on_line_done):
		_voice.connect("finished_line", _on_line_done)


func _say(line: int) -> void:
	if _voice != null:
		_voice.call("say", line)


func _say_next() -> void:
	if _line_queue.is_empty():
		return
	_say(_line_queue.pop_front())


func _on_line_done() -> void:
	if not is_open:
		return
	if not _line_queue.is_empty():
		_say_next()
	elif _idle_stage < 2:
		_idle_left = 3.5


func _process(delta: float) -> void:
	if not is_open or _voice == null or _idle_left <= 0.0:
		return
	if bool(_voice.call("is_speaking")) or not _line_queue.is_empty():
		return
	_idle_left -= delta
	if _idle_left > 0.0:
		return
	if _idle_stage == 0:
		_idle_stage = 1
		_say(3) # Lapar nggak? Makanan pemulihnya, sementara Zhao membaca menu.
	elif _idle_stage == 1:
		_idle_stage = 2
		_say(4) # Haus nggak? Minumannya.


func _resolve() -> void:
	if _player == null and shop != null:
		var world: Node = shop.get_parent()
		if world != null:
			_player = world.get("player") as Node3D
	if _farm == null and shop != null:
		var world: Node = shop.get_parent()
		if world != null:
			_farm = world.find_child("Farming", true, false)
	if _farm != null and not _farm.counts_changed.is_connected(_on_counts):
		_farm.counts_changed.connect(_on_counts)


func _fit_panel() -> void:
	# Docked left with a margin, a touch below centre. Sized from the
	# actual viewport at open time: the layout roots above this panel do
	# not track window resizes in every shell, so anchor math against the
	# parent would strand the panel off-screen.
	if _panel == null:
		return
	var vp := get_viewport_rect().size
	var ph: float = minf(540.0, vp.y - 16.0)
	var pw: float = minf(600.0, vp.x - 72.0)
	_panel.anchor_left = 0.0
	_panel.anchor_right = 0.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 0.0
	_panel.offset_left = clampf(vp.x * 0.5 - pw * 0.5 + pw * 0.18, 16.0, maxf(16.0, vp.x - pw - 16.0))
	_panel.offset_right = _panel.offset_left + pw
	var top: float = clampf((vp.y - ph) * 0.5 + 44.0, 8.0, maxf(8.0, vp.y - ph - 8.0))
	_panel.offset_top = top
	_panel.offset_bottom = top + ph


func open_panel() -> void:
	_resolve()
	_resolve_voice()
	_fit_panel()
	is_open = true
	_root.visible = true
	_set_flag(true)
	if _player != null and _player.has_method("set_shop_framing"):
		_player.call("set_shop_framing", true)
	_sync("")
	_idle_stage = 0
	_idle_left = 0.0
	var night := false
	if shop != null and shop.has_method("is_night"):
		night = bool(shop.call("is_night"))
	_line_queue.clear()
	_line_queue.append(8 if night else 1)
	_line_queue.append(2)
	_say_next()


func close_panel() -> void:
	if not is_open:
		if _root != null:
			_root.visible = false
		return
	is_open = false
	_line_queue.clear()
	_idle_left = 0.0
	if _root != null:
		_root.visible = false
	_set_flag(false)
	if _player != null and _player.has_method("set_shop_framing"):
		_player.call("set_shop_framing", false)
	_say(7) # Sampai jumpa, hati-hati di jalan.


func _set_flag(open: bool) -> void:
	_resolve()
	if _player != null:
		_player.set("shop_open", open)


func _counts() -> Vector2i:
	if _farm == null:
		return Vector2i.ZERO
	return Vector2i(int(_farm.get("wood")), int(_farm.get("stone")))


func _on_counts(_w: int, _s: int, _kind: String) -> void:
	if is_open:
		_sync("")


func _coins() -> int:
	return int(_farm.get("coins")) if _farm != null else 0


func _sell(w: int, s: int) -> void:
	_resolve()
	if _farm == null:
		return
	if not bool(_farm.call("spend", w, s)):
		_sync("Kayu/batu tidak cukup untuk dijual.")
		return
	var gain := w * WOOD_SELL + s * STONE_SELL
	_farm.call("add_coins", gain)
	_sync("Terjual! Masuk %d coin." % gain)


func _sync(status: String) -> void:
	var c := _counts()
	_counts_label.text = "Kayu %d    Batu %d    Coin %d" % [c.x, c.y, _coins()]
	_status_label.text = status
	var full := _player != null and float(_player.get("health")) >= float(_player.get("max_health"))
	for i in MENU.size():
		var item: Dictionary = MENU[i]
		var afford: bool = c.x >= int(item.wood) and c.y >= int(item.stone)
		_buy_buttons[i].disabled = not afford or full


func _buy(index: int) -> void:
	_resolve()
	if _player == null or _farm == null:
		return
	var item: Dictionary = MENU[index]
	var heal: int = int(item.heal)
	if float(_player.get("health")) >= float(_player.get("max_health")):
		_sync("Perut Zhao sudah penuh.")
		return
	if not bool(_farm.call("spend", int(item.wood), int(item.stone))):
		_sync("Kayu/batu tidak cukup; tebang dan tambang dulu ya.")
		_say(5) # Bayarnya pakai kayu atau batu saja, boleh kok!
		return
	var before := float(_player.get("health"))
	var cap := float(_player.get("max_health"))
	_player.set("health", minf(cap, before + float(heal)))
	_sync("Nyam! %s memulihkan %d HP." % [String(item.name), int(float(_player.get("health")) - before)])
	_say(6) # Makasih! Nih, silakan! Selamat makan!


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _build() -> void:
	_root = Control.new()
	_root.name = "LavenderPanelRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.10, 0.07, 0.05, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			close_panel())
	_root.add_child(dim)
	# Docked left with a margin from the edge and lowered a touch, so
	# Zhao stays framed beside it (her camera glides left on open).
	var panel := Panel.new()
	panel.name = "LavenderPanel"
	panel.anchor_left = 0.0
	panel.anchor_top = 0.5
	panel.anchor_right = 0.0
	panel.anchor_bottom = 0.5
	panel.offset_left = 56.0
	panel.offset_right = 656.0
	panel.offset_top = -214.0
	panel.offset_bottom = 326.0
	panel.custom_minimum_size = Vector2(600, 540)
	_panel = panel
	var outer := StyleBoxFlat.new()
	outer.bg_color = Color(0.32, 0.20, 0.13, 0.98)
	outer.border_color = Color(0.78, 0.61, 0.42)
	outer.set_border_width_all(3)
	outer.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", outer)
	_root.add_child(panel)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)
	var title_row := HBoxContainer.new()
	vbox.add_child(title_row)
	var hat := TextureRect.new()
	hat.name = "LavChefHat"
	hat.texture = WORLD_ART.tex("res://game/ui/food/chef_hat.png")
	hat.custom_minimum_size = Vector2(36, 36)
	hat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hat.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(hat)
	title_row.add_child(_label("Kafe Lavender", 26, Color(0.98, 0.90, 0.76)))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(spacer)
	var close_btn := Button.new()
	close_btn.text = "Tutup"
	close_btn.pressed.connect(close_panel)
	STYLE.dress_rpg(close_btn, _font, 17)
	title_row.add_child(close_btn)
	vbox.add_child(_label("Makanan dan minuman hangat, langsung habis di tempat.", 16, Color(0.88, 0.80, 0.66)))
	_counts_label = _label("", 17, Color(0.95, 0.87, 0.70))
	vbox.add_child(_counts_label)
	var sell_row := HBoxContainer.new()
	sell_row.name = "SellRow"
	sell_row.add_theme_constant_override("separation", 8)
	vbox.add_child(sell_row)
	sell_row.add_child(_label("Jual:", 16, Color(0.95, 0.88, 0.72)))
	var sell_specs := [["LavSellWood", "Kayu +%d" % WOOD_SELL, 1, 0], ["LavSellWood5", "5 Kayu +%d" % (5 * WOOD_SELL), 5, 0], ["LavSellStone", "Batu +%d" % STONE_SELL, 0, 1], ["LavSellStone5", "5 Batu +%d" % (5 * STONE_SELL), 0, 5]]
	for spec_v in sell_specs:
		var spec: Array = spec_v
		var btn := Button.new()
		btn.name = String(spec[0])
		btn.text = String(spec[1])
		var bw := int(spec[2])
		var bs := int(spec[3])
		btn.pressed.connect(func() -> void: _sell(bw, bs))
		STYLE.dress_rpg(btn, _font, 16)
		sell_row.add_child(btn)
	var scroll := ScrollContainer.new()
	scroll.name = "LavenderScroll"
	scroll.custom_minimum_size = Vector2(0, 288)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.name = "LavenderRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 8)
	scroll.add_child(rows)
	for i in MENU.size():
		var item: Dictionary = MENU[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		rows.add_child(row)
		var png := String(item.get("icon_png", ""))
		if png != "":
			var tex := TextureRect.new()
			tex.name = "LavIcon%d" % i
			tex.texture = WORLD_ART.tex("res://game/ui/food/" + png + ".png")
			tex.custom_minimum_size = Vector2(54, 54)
			tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tex.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(tex)
		else:
			var icon = ITEM_ART.new()
			icon.set("item_id", String(item.get("icon", "")))
			icon.name = "LavIcon%d" % i
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.custom_minimum_size = Vector2(54, 54)
			icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(icon)
		var texts := VBoxContainer.new()
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(texts)
		var price := "%d kayu" % int(item.wood)
		if int(item.stone) > 0:
			price += " + %d batu" % int(item.stone)
		texts.add_child(_label("%s  (+%s HP)" % [String(item.name), "penuh" if int(item.heal) > 9000 else str(int(item.heal))], 18, Color(0.97, 0.92, 0.82)))
		texts.add_child(_label("%s — %s" % [String(item.note), price], 14, Color(0.82, 0.74, 0.62)))
		var buy := Button.new()
		buy.name = "LavBuy%d" % i
		buy.text = "Beli"
		buy.pressed.connect(_buy.bind(i))
		STYLE.dress_rpg(buy, _font, 17)
		row.add_child(buy)
		_buy_buttons.append(buy)
	_status_label = _label("", 16, Color(0.95, 0.88, 0.72))
	vbox.add_child(_status_label)
