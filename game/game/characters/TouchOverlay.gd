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
# The mockup's rounded panel beside the minimap: portrait in a ring, name, HP and ULT bars.
const PANEL_BOX := Rect2(300, 50, 468, 124)
const PANEL_RADIUS := 62.0
const FACE_CENTER := Vector2(358, 108)
const FACE_RADIUS := 34.0
const HP_BAR := Rect2(427, 98, 308, 26)
const ULT_BAR := Rect2(427, 137, 308, 24)
const MAP_CENTER := Vector2(154, 147) # The minimap (MiniMap.gd draws the map itself).
const MAP_RADIUS := 120.0
const GOAL_DX := 30.0 # The goals sit right of the minimap, under the title \"Tujuan\".
const GOAL_TOP := 392.0
const GOLD := Color(0.96, 0.80, 0.36)
const HP_COLOR := Color(0.55, 0.82, 0.56)
const ULT_COLORS := [Color(0.93, 0.78, 0.32), Color(0.90, 0.53, 0.21), Color(0.78, 0.25, 0.21)]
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
	for button: String in ["ult", "evade", "skill", "atk", "interact"]:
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
		STYLE.dress_rpg(ticket, _label, 18)
		ticket.pressed.connect(func() -> void:
			if i < _offers.size():
				(_offers[i][1] as Callable).call())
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
	_parts.status.update(Rect2(_left(14.0, 12.0), _left(780.0, 190.0)), [_shown_health, player.health, player.max_health, _shown_ult, _u])
	_parts.goals.update(Rect2(_left(14.0, 320.0), _left(440.0, 180.0)), [artifact.call("objectives") if artifact != null else [], _u])
	var center := _stick_center()
	_parts.stick.update(Rect2(center, Vector2.ZERO).grow(118.0 * _u), [center, _u])
	for button: String in ["ult", "evade", "skill", "atk", "interact"]:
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
	_on.draw_colored_polygon(STYLE.leaning(ULT_BAR.position * _u, ULT_BAR.size * _u), Color(1.0, 1.0, 0.92, 0.55 * beat))

# Contextual RPG action buttons:
# - Outside near open train door: ONLY "Masuk Kereta" (never "Jalan" from outside).
# - Inside train: "Jalan", "Duduk"/"Berdiri", "Turun".
# - Outside near house door: "Masuk Rumah".
# - Inside house: "Berbaring" near bed, "Bangun" while lying on bed, "Keluar Rumah".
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
	# Under the thumb on the mockup's left of the cluster, the offers stay clear of ATK.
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
	_parts.interact.visible = not full_map and not wardrobe and not riding and not in_house
	_parts.status.visible = not full_map

func _artifact() -> Node:
	return player.get_parent().get_node_or_null("HologramArtifact")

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
		_on.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, maxi(1, roundi(outline * _u)), Color(0.02, 0.03, 0.06, color.a * 0.75))
	_on.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func _button_place(button: String) -> Array:
	var radius: float = player.ATK_RADIUS if button == "atk" else (player.INTERACT_RADIUS if button == "interact" else player.SMALL_RADIUS)
	return [player.call(("sword" if button == "atk" else button) + "_button_center", size), radius]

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
	# Icon only. A press sinks in and lights up. Soft shadow under a translucent disc,
	# a faint highlight on top, a thin gold rim, and a white line icon.
	var radius: float = place[1] * _u * (1.0 - 0.06 * heat)
	var charge := _shown_ult if button == "ult" else 1.0
	_on.draw_circle(center + Vector2(0.0, 4.0 * _u), radius, Color(0.0, 0.0, 0.05, 0.22), true, -1.0, true)
	_on.draw_circle(center, radius, Color(0.10, 0.13, 0.16, 0.36 + 0.30 * heat), true, -1.0, true)
	_on.draw_arc(center, radius - 5.0 * _u, PI * 1.15, PI * 1.85, 40, Color(1.0, 1.0, 1.0, 0.22), 2.0 * _u, true)
	_on.draw_arc(center, radius - 1.5 * _u, 0.0, TAU, 72, Color(GOLD, 0.70) if charge >= 1.0 else Color(GOLD, 0.26), 1.6 * _u, true)
	if charge < 1.0 and charge > 0.01:
		_on.draw_arc(center, radius - 2.0 * _u, -PI * 0.5, -PI * 0.5 + TAU * charge, 72, GOLD, 3.5 * _u, true)
	var ink: Color = Color(STYLE.WHITE, 0.95 if charge >= 1.0 else 0.5)
	var middle := center - Vector2(0.0, radius * 0.04)
	var thick := maxf(radius * 0.045, 1.5)
	for stroke: PackedVector2Array in _strokes[button]:
		var line := Transform2D(0.0, Vector2.ONE * radius * 0.92, 0.0, middle) * stroke
		_on.draw_polyline(line, ink, thick, true)

# A rounded box as points (the mockup's panels, bars and discs are round).
func _rounded(box: Rect2, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var r := minf(radius, minf(box.size.x, box.size.y) * 0.5)
	var centres := [Vector2(box.end.x - r, box.position.y + r), Vector2(box.end.x - r, box.end.y - r), Vector2(box.position.x + r, box.end.y - r), Vector2(box.position.x + r, box.position.y + r)]
	var starts := [-PI * 0.5, 0.0, PI * 0.5, PI]
	for k in 4:
		for i in 9:
			var angle: float = starts[k] + PI * 0.5 * float(i) / 8.0
			out.append((centres[k] + Vector2.from_angle(angle) * r) * _u)
	return out

# A rounded bar: dark trough, and a fill coloured from first to last of `colors` by its share.
func _round_bar(box: Rect2, share: float, colors: Array) -> void:
	_on.draw_colored_polygon(_rounded(box, box.size.y * 0.5), Color(0.06, 0.06, 0.08, 0.72))
	share = clampf(share, 0.0, 1.0)
	if share <= 0.005:
		return
	var fill := box
	fill.size.x = maxf(box.size.y, box.size.x * share)
	var tint: Color = (colors[0] as Color).lerp(colors[colors.size() - 1], share)
	_on.draw_colored_polygon(_rounded(fill, box.size.y * 0.5), tint)

# The portrait in a round frame: the picture is cut to a circle.
func _portrait() -> void:
	if not _icons.has("portrait"):
		return
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 48:
		var direction := Vector2.from_angle(TAU * float(i) / 48.0)
		points.append((FACE_CENTER + direction * FACE_RADIUS) * _u)
		uvs.append(direction * 0.5 + Vector2(0.5, 0.5))
	_on.draw_colored_polygon(points, Color.WHITE, uvs, _icons.portrait)
	points.append(points[0])
	_on.draw_polyline(points, Color(GOLD, 0.9), 2.5 * _u, true)

func _draw_status() -> void:
	# The map sits in a soft dark disc with a thin gold arc; the status is a slim, translucent strip.
	_on.draw_circle(MAP_CENTER * _u, (MAP_RADIUS + 6.0) * _u, Color(0.04, 0.05, 0.07, 0.30), true, -1.0, true)
	_on.draw_arc(MAP_CENTER * _u, (MAP_RADIUS + 10.0) * _u, -PI * 0.42, PI * 0.9, 96, Color(GOLD, 0.60), 2.0 * _u, true)
	_shape(_rounded(PANEL_BOX, PANEL_RADIUS), Color(0.05, 0.06, 0.08, 0.30), Color(1.0, 1.0, 1.0, 0.10), 1.0)
	_on.draw_arc(FACE_CENTER * _u, (FACE_RADIUS + 3.0) * _u, 0.0, TAU, 64, Color(GOLD, 0.75), 1.5 * _u, true)
	_portrait()
	_write(Vector2(427, 62), "ZHAO", 21.0, Color(STYLE.WHITE, 0.95))
	_write(Vector2(735, 63), "%d / %d" % [ceili(player.health), roundi(player.max_health)], 18.0, Color(STYLE.WHITE, 0.85), true)
	_round_bar(HP_BAR, _shown_health / player.max_health, [HP_COLOR, HP_COLOR])
	_round_bar(ULT_BAR, _shown_ult, ULT_COLORS)

func _draw_objectives() -> void:
	var artifact := _artifact()
	if artifact == null:
		return
	var goals: Array = artifact.call("objectives")
	if goals.is_empty():
		return
	# The title, then the goals in plain white on a soft plate.
	_on.draw_colored_polygon(_scaled([Vector2(44, 344), Vector2(53, 352), Vector2(44, 360), Vector2(35, 352)]), GOLD)
	_write(Vector2(66, 336), "Tujuan", 25.0, STYLE.WHITE)
	var y := GOAL_TOP
	for goal in goals:
		var color := STYLE.WHITE
		var words := _label.get_string_size(goal.text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, roundi(21.0 * _u))).x
		_on.draw_colored_polygon(_rounded(Rect2(Vector2(16.0 + GOAL_DX, y - 15.0), Vector2(words + 46.0, 30.0)), 15.0), Color(0.06, 0.06, 0.08, 0.42))
		if goal.state == "done":
			color = Color(0.74, 0.74, 0.76)
			_on.draw_polyline(_scaled([Vector2(28 + GOAL_DX, y), Vector2(33 + GOAL_DX, y + 5), Vector2(42 + GOAL_DX, y - 6)]), STYLE.WHITE, 2.5 * _u, true)
		else:
			if goal.state == "failed":
				color.a = 0.5
			_on.draw_arc(Vector2((34.0 + GOAL_DX) * _u, y * _u), 5.0 * _u, 0.0, TAU, 24, GOLD, 2.0 * _u, true)
		_write(Vector2(52.0 + GOAL_DX, y - 10.0), goal.text, 21.0, color)
		y += 32.0

# Rests at the mockup position; a touch moves it under the thumb.
func _stick_center() -> Vector2:
	return player.stick_center if player.stick_touch != -1 else player.stick_rest(size)

func _draw_stick() -> void:
	var center := _stick_center()
	_on.draw_circle(center, 112.0 * _u, Color(STYLE.BLACK, 0.45), true, -1.0, true)
	_on.draw_arc(center, 111.0 * _u, 0.0, TAU, 96, Color(STYLE.WHITE, 0.60), 2.0 * _u, true)
	_on.draw_arc(center, 90.0 * _u, 0.0, TAU, 72, Color(STYLE.GREY, 0.40), 1.5 * _u, true)
	for side in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_on.draw_line(center + side * 98.0 * _u, center + side * 111.0 * _u, Color(STYLE.WHITE, 0.75), 3.0 * _u, true)

# The knob under the thumb.
func _draw_live() -> void:
	var knob: Vector2 = player.stick_knob if player.stick_touch != -1 else _stick_center()
	_on.draw_circle(knob, 43.0 * _u, Color(0.16, 0.16, 0.175, 0.88), true, -1.0, true)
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
		draw_colored_polygon(STYLE.leaning(corner - Vector2(4.0, 3.0) * _u, bar + Vector2(8.0, 6.0) * _u), Color(STYLE.BLACK, 0.85))
		var share := clampf(float(enemy.hp) / float(enemy.max_hp), 0.0, 1.0)
		if share > 0.0:
			draw_colored_polygon(STYLE.leaning(corner, Vector2(maxf(bar.x * share, 2.0), bar.y)), STYLE.WHITE)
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
