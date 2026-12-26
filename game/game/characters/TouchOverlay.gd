extends Control
## Gameplay HUD, after the owner's black and white mockup: drawn as flat shapes
## and lines (HudStyle.gd); only the portrait is a picture. Every number below is
## a pixel position on a 1920x1080 screen; `_u` scales it to the current one. Left
## parts stick to the left edge, buttons to the right.
var player
var _icons := {}
var _fight: Button
var _train: Array[Button] = [] # Board, get off, ride on.
var _offers: Array = []
var _bold: Font
var _label: Font
var _strokes := {}
var _u := 1.0 / 1.5
var _shown_health := -1.0
var _shown_ult := 1.0
var _damage: Array[Dictionary] = []
var _damage_lane := 0
var _warm_scale := 0.0
var _on: CanvasItem = self # What the helpers below draw on.
var _parts := {} # Resting parts by name; see HudLayer.gd.
var _had_marks := true
var _frost: ColorRect # Ice on the edges of the screen after a perfect dodge.
var _frost_warm := 3
var _ink: ColorRect # Black and white, just before ULT lands.
var _ult_full := 0.0 # Grows to 1 once it can be used.
const HUD_LAYER := preload("res://game/characters/HudLayer.gd")
const ICON_DIR := "res://game/characters/ui/"
const STYLE := preload("res://game/characters/HudStyle.gd")
const PORTRAIT := "res://game/hud/portrait.webp"
# One panel: round map on the left (MiniMap.gd draws it on top), portrait, bars.
const PANEL := [Vector2(42, 24), Vector2(56, 18), Vector2(588, 18), Vector2(602, 24), Vector2(616, 38), Vector2(622, 52), Vector2(622, 54), Vector2(616, 68), Vector2(564, 120), Vector2(550, 126), Vector2(254, 126), Vector2(240, 132), Vector2(184, 188), Vector2(170, 194), Vector2(30, 194), Vector2(22, 186), Vector2(22, 52), Vector2(28, 38)]
const FACE_AT := Rect2(202, 32, 80, 80)
const FACE_CUT := 22.0
const HP_BAR := Rect2(298, 59, 290, 21) # Lower left corner, before the lean.
const ULT_BAR := Rect2(338, 93, 206, 11)
const HP_COLOR := Color(0.94, 0.70, 0.48)
const ULT_COLORS := [Color(0.94, 0.77, 0.55), Color(0.88, 0.60, 0.40), Color(0.76, 0.45, 0.33)]
const YELLOW := Color(1.0, 0.824, 0.157)
const WHITE := Color.WHITE
const DAMAGE_LIFE := 0.9
const HEAVY_LIFE := 1.25
const DAMAGE_MAX := 12
const DAMAGE_PIXELS := 45.0
const HEAVY_PIXELS := 82.0
# Hits show large anime-style numbers. One full 8-point sword hit reads 4310.
const DAMAGE_DISPLAY := 538.75
const BAR_RANGE := 30.0
const ICE := Color(0.62, 0.92, 1.0)
const COUNTER_PIXELS := 54.0

func _ready() -> void:
	name = "TouchOverlay"
	add_to_group("combat_hud")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bold = _font("hud_bold.ttf")
	_label = STYLE.font()
	for icon: String in STYLE.ICONS:
		_strokes[icon] = STYLE.strokes(icon)
	_frost = ColorRect.new()
	_frost.name = "Frost"
	_frost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frost.z_index = -1 # Under every number and button, and under the map.
	var ice := ShaderMaterial.new()
	ice.shader = load("res://game/characters/frost_edge.gdshader")
	_frost.material = ice
	add_child(_frost)
	_ink = ColorRect.new()
	_ink.name = "ImpactFrame"
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink.z_index = -1
	var paper := ShaderMaterial.new()
	paper.shader = load("res://game/characters/impact_frame.gdshader")
	_ink.material = paper
	add_child(_ink)
	_part("status", _draw_status)
	_part("goals", _draw_objectives)
	_part("stick", _draw_stick)
	for button: String in ["ult", "evade", "skill", "atk"]:
		_part(button, _draw_button.bind(button))
	_part("live", _draw_live)
	_part("full", _draw_full)
	_fight = Button.new()
	_fight.name = "FightButton"
	_fight.text = "Mulai Tanding"
	_fight.custom_minimum_size = Vector2(164, 44)
	_fight.visible = false
	STYLE.dress_rpg(_fight, _label, 18)
	_fight.pressed.connect(_start_fight)
	add_child(_fight)
	for i in 3:
		var ticket := Button.new()
		ticket.name = "TrainButton%d" % i
		ticket.custom_minimum_size = Vector2(152, 44)
		ticket.visible = false
		ticket.mouse_filter = Control.MOUSE_FILTER_STOP
		ticket.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		STYLE.dress_rpg(ticket, _label, 18)
		ticket.pressed.connect(_press_offer.bind(i))
		add_child(ticket)
		_train.append(ticket)
	var image := Image.new()
	if image.load_webp_from_buffer(FileAccess.get_file_as_bytes(PORTRAIT)) == OK:
		image.generate_mipmaps()
		_icons["portrait"] = ImageTexture.create_from_image(image)
	else:
		push_error("The portrait failed to load")

func _font(file: String) -> Font:
	var font := FontFile.new()
	font.data = FileAccess.get_file_as_bytes(ICON_DIR + file)
	if font.data.is_empty():
		return ThemeDB.fallback_font
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return font

func _process(delta: float) -> void:
	delta /= Engine.time_scale # The HUD does not take part in her slow motion.
	_update_frost()
	_update_ink()
	if is_instance_valid(player):
		var artifact := _artifact()
		_fight.visible = artifact != null and bool(artifact.call("can_start")) and not player.get("wardrobe_open")
		_fight.position = Vector2(size.x * 0.5 - 75, size.y * 0.67)
		_update_train()
		_shown_health = player.health if _shown_health < 0.0 else move_toward(_shown_health, player.health, player.max_health * delta * 1.6)
		_shown_ult = move_toward(_shown_ult, player.ult_ready(), delta * 5.0)
	for number in _damage:
		number.age += delta
	for i in range(_damage.size() - 1, -1, -1):
		if _damage[i].age >= _damage[i].life:
			_damage.remove_at(i)
	if is_instance_valid(player):
		_refresh(_artifact())

func _update_ink() -> void:
	var share: float = player.impact_share() if is_instance_valid(player) else 1.0
	_ink.visible = share < 1.0 or _frost_warm > 0
	if not _ink.visible:
		return
	_ink.size = size
	var ink := _ink.material as ShaderMaterial
	ink.set_shader_parameter("progress", share)
	ink.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	var camera := get_viewport().get_camera_3d()
	if camera != null and share < 1.0:
		ink.set_shader_parameter("focus", camera.unproject_position(player.global_position + Vector3.UP * 0.9) / size)

func _update_frost() -> void:
	var left: float = player.slow_left() if is_instance_valid(player) else 0.0
	_frost_warm = maxi(0, _frost_warm - 1) # Drawn empty at first: compiles its shader.
	_frost.visible = left > 0.0 or _frost_warm > 0
	if not _frost.visible:
		return
	var since: float = player.SLOW_TIME - left if left > 0.0 else 9.0
	_frost.size = size
	var ice := _frost.material as ShaderMaterial
	ice.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	ice.set_shader_parameter("strength", smoothstep(0.0, 0.45, left) * lerpf(0.55, 1.0, smoothstep(0.0, 0.12, since)))
	ice.set_shader_parameter("flash", clampf(1.0 - since / 0.18, 0.0, 1.0))

func _part(part: String, paint: Callable) -> void:
	var layer: Control = HUD_LAYER.new(func(canvas: CanvasItem) -> void:
		_on = canvas
		if is_instance_valid(player):
			paint.call()
		_on = self)
	layer.name = part.capitalize() + "Part"
	add_child(layer)
	_parts[part] = layer

# Only what changed is drawn again. HP bars and damage numbers follow the camera.
func _refresh(artifact: Node) -> void:
	_u = player.hud_scale(size) / 1.5
	var marks: bool = not _damage.is_empty() or _warm_scale != _u or player.counter_share() > 0.0
	for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
		marks = marks or (enemy.get("max_hp") != null and enemy.global_position.distance_to(player.global_position) < BAR_RANGE + 12.0)
	if marks or _had_marks:
		queue_redraw()
	_had_marks = marks
	_parts.status.update(Rect2(_left(16.0, 12.0), _left(612.0, 190.0)), [_shown_health, player.health, player.max_health, _shown_ult, _u])
	_parts.goals.update(Rect2(_left(14.0, 208.0), _left(380.0, 112.0)), [artifact.call("objectives") if artifact != null else [], _u])
	var center := _stick_center()
	_parts.stick.update(Rect2(center, Vector2.ZERO).grow(118.0 * _u), [center, _u])
	for button: String in ["ult", "evade", "skill", "atk"]:
		var place := _button_place(button)
		_parts[button].update(Rect2(place[0], Vector2.ZERO).grow((place[1] + 14.0) * _u), [place[0], _heat(button), _shown_ult if button == "ult" else 1.0, _u])
	var full: bool = player.ult_ready() >= 1.0 and _shown_ult >= 1.0
	_ult_full = minf(1.0, _ult_full + get_process_delta_time() / Engine.time_scale * 2.5) if full else 0.0
	_parts.full.update_live([_ult_full, _pulse() if full else 0.0, _u, _button_place("ult")[0]])
	_parts.live.update_live([center, player.stick_knob if player.stick_touch != -1 else center, _u])

# Two steady beats a second, in steps small enough not to show.
func _pulse() -> float:
	return snappedf(0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.0095), 0.05)

# ULT is full: its button burns in the colours of its bar and the bar blinks. The
# first moment sends one ring outward. Open at the bottom, where its name stands.
func _draw_full() -> void:
	if _ult_full <= 0.0:
		return
	var beat := _pulse()
	var place := _button_place("ult")
	var radius: float = place[1] * _u
	var glow: Color = ULT_COLORS[1].lerp(ULT_COLORS[0], beat)
	for i in 4:
		_on.draw_arc(place[0], radius + (3.0 + i * 4.0) * _u, PI * 0.72, PI * 2.28, 72, Color(glow, (0.42 + 0.30 * beat) * (1.0 - i * 0.24)), 5.0 * _u, true)
	_on.draw_arc(place[0], radius - 1.5 * _u, PI * 0.72, PI * 2.28, 72, glow, 4.5 * _u, true)
	if _ult_full < 1.0:
		_on.draw_arc(place[0], radius * (1.0 + 0.8 * _ult_full), 0.0, TAU, 72, Color(ULT_COLORS[0], 1.0 - _ult_full), 6.0 * _u, true)
	_on.draw_colored_polygon(_soft_leaning(ULT_BAR.position * _u, ULT_BAR.size * _u), Color(1.0, 0.93, 0.82, 0.55 * beat))

# Contextual RPG action buttons:
# - Outside near open train door: ONLY "Masuk Kereta" (never "Jalan" from outside).
# - Inside train: "Jalan", "Duduk"/"Berdiri", "Keluar".
# - The house front door is walked through (no offer): it swings open.
# - Inside house: "Berbaring" near bed, "Bangun" while lying on bed.
func _update_train() -> void:
	var full_map: bool = bool(player.get("full_map_open"))
	var wardrobe: bool = bool(player.get("wardrobe_open"))
	var riding: bool = player.get("ride") != null
	var in_house: bool = bool(player.get("inside_house"))
	var resting_bed: bool = bool(player.get("resting_on_bed"))
	var artifact := _artifact()
	var artifact_busy: bool = artifact != null and artifact.get("state") != "idle"
	_fight.visible = (not full_map and not wardrobe and not riding and not in_house) and artifact != null and bool(artifact.call("can_start"))

	_offers = []
	if not full_map and not wardrobe and not _fight.visible and not artifact_busy:
		if riding:
			_offers = player.ride.call("offers")
		elif in_house:
			_offers = player.call("house_offers")
		else:
			var world_offers: Array = player.call("world_offers") if player.has_method("world_offers") else []
			if not world_offers.is_empty():
				_offers = world_offers
			else:
				var railway: Node = player.get_parent().get_node_or_null("Railway")
				var train: Node = railway.get("train") if railway != null else null
				if train != null:
					_offers = train.call("offers")

	_u = player.hud_scale(size) / 1.5
	var btn_w := roundf(clampf(164.0 * _u, 112.0, 176.0))
	var btn_h := roundf(clampf(44.0 * _u, 34.0, 48.0))
	var gap := roundf(clampf(16.0 * _u, 10.0, 22.0))
	var count := mini(_offers.size(), _train.size())
	var wide := btn_w * count + gap * maxi(0, count - 1)
	var btn_y := roundf(size.y * (0.78 if in_house and not resting_bed else 0.74))
	for i in _train.size():
		var b: Button = _train[i]
		b.visible = i < count
		if b.visible:
			b.text = _offers[i][0]
			b.add_theme_font_size_override("font_size", maxi(13, roundi(19.0 * _u)))
			b.size = Vector2(btn_w, btn_h)
			b.custom_minimum_size = Vector2(btn_w, btn_h)
			b.position = Vector2(roundf(size.x * 0.5 - wide * 0.5 + (btn_w + gap) * i), btn_y)

	var walking: bool = not riding and not resting_bed and not full_map and not wardrobe
	var combat_ok: bool = not riding and not in_house and not full_map and not wardrobe
	for part: String in ["stick", "live"]:
		_parts[part].visible = walking
	for part: String in ["ult", "evade", "skill", "atk", "full", "goals"]:
		_parts[part].visible = combat_ok
	_parts.status.visible = not full_map

func _artifact() -> Node:
	return player.get_parent().get_node_or_null("HologramArtifact")

# One offer button, by the index bound when it was created: the tap on
# "Masuk Kereta" must reach that offer itself, never a neighbour.
func _press_offer(index: int) -> void:
	if index >= 0 and index < _offers.size():
		(_offers[index][1] as Callable).call()

## A real touch landing on a visible offer button. Player.gd reads touches
## for the stick and the look before the GUI sees them, so it spends a tap
## here first; true when the tap belonged to an offer button.
func offer_at(point: Vector2) -> bool:
	if _offers.is_empty():
		return false
	for i in mini(_offers.size(), _train.size()):
		var b: Button = _train[i]
		if b.visible and b.get_global_rect().has_point(point):
			_press_offer(i)
			return true
	return false

func _start_fight() -> void:
	if is_instance_valid(player) and _artifact() != null:
		_artifact().call("start_fight")

## Called on the "combat_hud" group by anything that really lost health.
func show_damage(enemy: Node3D, amount: float) -> void:
	if _damage.size() >= DAMAGE_MAX:
		_damage.pop_front()
	# The closing combo attack, SKILL and ULT mark their hits as heavy.
	var heavy: bool = is_instance_valid(player) and player.get("heavy_hit") == true
	_damage_lane = (_damage_lane + 1) % 3
	# A lone heavy number is centred; quick followers step aside.
	var crowd := 0
	for number in _damage:
		crowd += int(heavy and number.heavy and number.place.distance_squared_to(_bar_anchor(enemy)) < 4.0)
	_damage.append({"place": _bar_anchor(enemy), "text": str(roundi(amount * DAMAGE_DISPLAY)), "age": 0.0,
		"life": HEAVY_LIFE if heavy else DAMAGE_LIFE, "heavy": heavy, "side": [0.0, 165.0, -165.0][crowd % 3] if heavy else [-84.0, 0.0, 84.0][_damage_lane]})

func _bar_anchor(enemy: Node3D) -> Vector3:
	var height: Variant = enemy.get("bar_height") # Only tall enemies set it.
	return enemy.global_position + Vector3.UP * (1.8 if height == null else float(height))

# ---------------------------------------------------------------- drawing ----
func _left(x: float, y: float) -> Vector2:
	return Vector2(x, y) * _u

func _text(font: Font, center: Vector2, text: String, pixels: float, color: Color, outline := 0.0) -> void:
	var font_size := maxi(8, roundi(pixels * _u))
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	# Capital height of this typeface is 0.729 em.
	var at := center + Vector2(-width * 0.5, font_size * 0.3645)
	if outline > 0.0:
		_on.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, maxi(1, roundi(outline * _u)), Color(0.09, 0.05, 0.04, color.a * 0.75))
	_on.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _button_place(button: String) -> Array:
	return [player.call(("sword" if button == "atk" else button) + "_button_center", size), player.ATK_RADIUS if button == "atk" else player.SMALL_RADIUS]

# 1 right after a press, 0 again after 160 ms.
func _heat(button: String) -> float:
	var pressed_at: int = player.hud_pressed.get(button, 0)
	return clampf(1.0 - float(Time.get_ticks_msec() - pressed_at) / 160.0, 0.0, 1.0) if pressed_at > 0 else 0.0

func _shape(points: PackedVector2Array, fill: Color, edge: Color, width := 1.5) -> void:
	_on.draw_colored_polygon(points, fill)
	points.append(points[0])
	_on.draw_polyline(points, edge, width * _u, true)

func _scaled(points: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point: Vector2 in points:
		out.append(point * _u)
	return out

# The same leaning plate, with its four corners cut a little: the restored
# HUD's sides stay slanted as drawn, but no corner ends in a sharp point.
func _soft_leaning(at: Vector2, extent: Vector2) -> PackedVector2Array:
	var base := STYLE.leaning(at, extent)
	var cut := minf(extent.y * 0.45, extent.x * 0.3)
	var out := PackedVector2Array()
	for i in base.size():
		var cur: Vector2 = base[i]
		var prev: Vector2 = base[(i + base.size() - 1) % base.size()]
		var next: Vector2 = base[(i + 1) % base.size()]
		out.append(cur + (prev - cur).normalized() * cut)
		out.append(cur + (next - cur).normalized() * cut)
	return out

func _write(at: Vector2, text: String, pixels: float, color: Color, from_right := false) -> void:
	var font_size := maxi(8, roundi(pixels * _u))
	var place := at * _u
	if from_right:
		place.x -= _label.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_on.draw_string(_label, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _draw_button(button: String) -> void:
	var place := _button_place(button)
	var center: Vector2 = place[0]
	var heat := _heat(button)
	# A press sinks in and lights up.
	var radius: float = place[1] * _u * (1.0 - 0.06 * heat)
	var charge := _shown_ult if button == "ult" else 1.0
	_on.draw_circle(center, radius, Color(STYLE.BLACK.lerp(Color(0.50, 0.35, 0.25), heat), 0.80), true, -1.0, true)
	_on.draw_arc(center, radius - 9.0 * _u, 0.0, TAU, 64, Color(STYLE.GREY, 0.45), 1.5 * _u, true)
	# The ring of ULT fills up while it recovers.
	_on.draw_arc(center, radius - 1.5 * _u, 0.0, TAU, 72, STYLE.GREY if charge < 1.0 else STYLE.WHITE, 3.0 * _u, true)
	if charge < 1.0 and charge > 0.01:
		_on.draw_arc(center, radius - 2.0 * _u, -PI * 0.5, -PI * 0.5 + TAU * charge, 72, STYLE.WHITE, 5.0 * _u, true)
	var ink: Color = Color(STYLE.WHITE, 1.0 if charge >= 1.0 else 0.5)
	var middle := center - Vector2(0.0, radius * 0.09)
	var thick := maxf(radius * 0.052, 1.5)
	for stroke: PackedVector2Array in _strokes[button]:
		var line := Transform2D(0.0, Vector2.ONE * radius * 0.92, 0.0, middle) * stroke
		_on.draw_polyline(line, ink, thick, true)
	# Its name on a slanted plate that cuts into the ring.
	var pixels := 21.0 if button == "atk" else 18.0
	var words := _label.get_string_size(button.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, roundi(pixels * _u))).x
	var plate := Vector2(words + 22.0 * _u, (pixels + 6.0) * _u)
	var spot := center + Vector2(0.0, radius * 0.86)
	_shape(_soft_leaning(spot - plate * 0.5 - Vector2(plate.y * STYLE.SLANT * 0.5, 0.0), plate), STYLE.BLACK, STYLE.BLACK)
	_write((spot + Vector2(-words * 0.5, roundi(pixels * _u) * 0.35)) / _u, button.to_upper(), pixels, STYLE.WHITE)

# A leaning bar, coloured from left to right by `colors` over its whole length.
func _bar(box: Rect2, share: float, colors: Array) -> void:
	_shape(STYLE.leaning(box.position * _u, box.size * _u), STYLE.TROUGH, STYLE.TROUGH, 1.0)
	var parts := maxi(1, colors.size() - 1)
	for i in parts:
		var from := float(i) / parts
		var to := minf(share, float(i + 1) / parts)
		if to <= from + 0.002:
			return
		var first: Color = colors[i]
		var last: Color = first.lerp(colors[mini(i + 1, colors.size() - 1)], (to - from) * parts)
		_on.draw_polygon(STYLE.leaning((box.position + Vector2(box.size.x * from, 0.0)) * _u, Vector2(box.size.x * (to - from), box.size.y) * _u), PackedColorArray([first, last, last, first]))

func _draw_status() -> void:
	_shape(_scaled(PANEL), Color(STYLE.BLACK, 0.88), Color(STYLE.GREY, 0.7))
	# Two white edges, no more: the slanted ends of the panel.
	_on.draw_polyline(_scaled([Vector2(562, 124), Vector2(624, 62), Vector2(624, 44)]), STYLE.WHITE, 2.5 * _u, true)
	_on.draw_polyline(_scaled([Vector2(142, 197), Vector2(182, 197), Vector2(248, 131)]), STYLE.WHITE, 2.5 * _u, true)
	var face := PackedVector2Array()
	var uvs := PackedVector2Array()
	var slot := FACE_AT
	for corner: Vector2 in [Vector2(0, 0), Vector2(slot.size.x, 0), Vector2(slot.size.x, slot.size.y - FACE_CUT), Vector2(slot.size.x - FACE_CUT, slot.size.y), Vector2(0, slot.size.y)]:
		face.append((slot.position + corner) * _u)
		uvs.append(corner / slot.size)
	if _icons.has("portrait"):
		_on.draw_colored_polygon(face, Color.WHITE, uvs, _icons.portrait)
	face.append(face[0])
	_on.draw_polyline(face, Color(STYLE.WHITE, 0.9), 2.0 * _u, true)
	_write(Vector2(302, 50), "ZHAO", 23.0, STYLE.WHITE)
	_write(Vector2(598, 50), "%d / %d" % [ceili(player.health), roundi(player.max_health)], 22.0, STYLE.WHITE, true)
	_bar(HP_BAR, clampf(_shown_health / player.max_health, 0.0, 1.0), [HP_COLOR])
	_write(Vector2(300, 105), "ULT", 17.0, Color(0.82, 0.71, 0.60))
	_bar(ULT_BAR, clampf(_shown_ult, 0.0, 1.0), ULT_COLORS)

func _draw_objectives() -> void:
	var artifact := _artifact()
	if artifact == null:
		return
	var y := 230.0
	for goal in artifact.call("objectives"):
		var color := STYLE.WHITE
		# A thin dark plate, so it reads against the bright sky too.
		var words := _label.get_string_size(goal.text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, roundi(21.0 * _u))).x
		_on.draw_colored_polygon(_soft_leaning(Vector2(16, y - 14) * _u, Vector2(words + 46.0 * _u, 28.0 * _u)), Color(STYLE.BLACK, 0.55))
		if goal.state == "done":
			color = Color(0.78, 0.70, 0.62)
			_on.draw_polyline(_scaled([Vector2(28, y), Vector2(33, y + 5), Vector2(42, y - 6)]), STYLE.WHITE, 2.5 * _u, true)
		else:
			if goal.state == "failed":
				color.a = 0.5
			_on.draw_colored_polygon(STYLE.leaning(Vector2(27, y - 5) * _u, Vector2(10, 10) * _u), color)
		_write(Vector2(52, y + 7.3), goal.text, 21.0, color)
		y += 32.0

# Rests at the mockup position; a touch moves it under the thumb.
func _stick_center() -> Vector2:
	return player.stick_center if player.stick_touch != -1 else player.stick_rest(size)

func _draw_stick() -> void:
	if player.stick_touch == -1:
		return # The stick only exists while a thumb holds it, at the touch point.
	var center := _stick_center()
	_on.draw_circle(center, 112.0 * _u, Color(STYLE.BLACK, 0.45), true, -1.0, true)
	_on.draw_arc(center, 111.0 * _u, 0.0, TAU, 96, Color(STYLE.WHITE, 0.60), 2.0 * _u, true)
	_on.draw_arc(center, 90.0 * _u, 0.0, TAU, 72, Color(STYLE.GREY, 0.40), 1.5 * _u, true)
	for side in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_on.draw_line(center + side * 98.0 * _u, center + side * 111.0 * _u, Color(STYLE.WHITE, 0.75), 3.0 * _u, true)

# The knob under the thumb.
func _draw_live() -> void:
	if player.stick_touch == -1:
		return
	var knob: Vector2 = player.stick_knob
	_on.draw_circle(knob, 43.0 * _u, Color(0.23, 0.15, 0.11, 0.88), true, -1.0, true)
	_on.draw_arc(knob, 42.0 * _u, 0.0, TAU, 72, Color(STYLE.WHITE, 0.80), 2.0 * _u, true)

func _draw_enemies() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
		if not is_instance_valid(enemy) or enemy.get("max_hp") == null:
			continue
		var place := _bar_anchor(enemy)
		if camera.is_position_behind(place) or camera.global_position.distance_to(place) > BAR_RANGE:
			continue
		var center := camera.unproject_position(place)
		var bar := Vector2(168.0, 10.0) * _u
		var corner := center - bar * 0.5 - Vector2(bar.y * STYLE.SLANT * 0.5, 0.0)
		draw_colored_polygon(_soft_leaning(corner - Vector2(4.0, 3.0) * _u, bar + Vector2(8.0, 6.0) * _u), Color(STYLE.BLACK, 0.85))
		var share := clampf(float(enemy.hp) / float(enemy.max_hp), 0.0, 1.0)
		if share > 0.0:
			draw_colored_polygon(_soft_leaning(corner, Vector2(maxf(bar.x * share, 2.0), bar.y)), STYLE.WHITE)
	# Heavy numbers go last, on top of the small ones.
	for heavy in [false, true]:
		for number in _damage:
			if number.heavy == heavy and not camera.is_position_behind(number.place):
				_draw_damage(number, camera.unproject_position(number.place))

# Rises from the body to just below the HP bar, then fades. The pop scales the
# canvas, not the font: a new font size each frame would rasterize new glyphs.
func _draw_damage(number: Dictionary, anchor: Vector2) -> void:
	var t: float = number.age / number.life
	var heavy: bool = number.heavy
	var rise := 1.0 - pow(1.0 - t, 2.0)
	var shift := Vector2(number.side, lerpf(215.0, 82.0, rise) if heavy else lerpf(180.0, 44.0, rise))
	var pop := 1.0 + (0.8 if heavy else 0.45) * pow(1.0 - minf(number.age / 0.16, 1.0), 2.0)
	var flash := 1.0 - minf(number.age / 0.22, 1.0) if heavy else 0.0
	var color := Color(YELLOW.lerp(Color(1.0, 0.98, 0.78), flash), 1.0 - smoothstep(0.6, 1.0, t))
	_on.draw_set_transform(anchor + shift * _u, 0.0, Vector2.ONE * pop)
	_text(_bold, Vector2.ZERO, number.text, HEAVY_PIXELS if heavy else DAMAGE_PIXELS, color, 11.0 if heavy else 5.0)
	_on.draw_set_transform(Vector2.ZERO)

# Build the digits once per screen size, so the first hit does not hitch.
func _warm_digits() -> void:
	if _warm_scale == _u:
		return
	_warm_scale = _u
	_text(_bold, size * 0.5, "COUNTER!", COUNTER_PIXELS, Color(ICE, 0.0), 9.0)
	for look: Array in [[DAMAGE_PIXELS, 5.0], [HEAVY_PIXELS, 11.0]]:
		_text(_bold, size * 0.5, "0123456789", look[0], Color(YELLOW, 0.0), look[1])

# ATK answers with a counter now: a ring of ice around the button runs out with
# the time that is left, and the word stands beside her.
func _draw_counter() -> void:
	var share: float = player.counter_share()
	if share <= 0.0:
		return
	var place := _button_place("atk")
	var radius: float = (place[1] + 14.0) * _u
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.018)
	draw_circle(place[0], radius + 8.0 * _u, Color(0.45, 0.85, 1.0, 0.22 + 0.16 * beat), true, -1.0, true)
	draw_arc(place[0], radius, 0.0, TAU, 64, Color(0.10, 0.32, 0.55, 0.55), 13.0 * _u, true)
	draw_arc(place[0], radius, -PI * 0.5, -PI * 0.5 + TAU * share, 64, ICE.lerp(WHITE, beat * 0.6), 11.0 * _u, true)
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(player.global_position):
		return
	var since: float = (1.0 - share) * player._counter_full
	var pop := 1.0 + 0.7 * pow(1.0 - minf(since / 0.14, 1.0), 2.0)
	var at := camera.unproject_position(player.global_position + Vector3.UP * 1.0) + Vector2(-265.0, 0.0) * _u
	draw_set_transform(at, -0.07, Vector2.ONE * pop)
	_text(_bold, Vector2.ZERO, "COUNTER!", COUNTER_PIXELS, Color(ICE.lerp(WHITE, 0.35 + 0.35 * beat), smoothstep(0.0, 0.12, share)), 9.0)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if player == null or not is_instance_valid(player):
		return
	_u = player.hud_scale(size) / 1.5
	_warm_digits()
	_draw_counter()
	_draw_enemies()
