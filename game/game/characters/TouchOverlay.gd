extends Control
## Gameplay HUD. The pictures in game/hud come from the owner's mockups by way of
## tools/build_hud.py. Every number below is a pixel position on a 1920x1080
## screen; `_u` scales it to the current one. Left parts stick to the left edge,
## buttons to the right.
var player
var _icons := {}
var _fight: Button
var _bold: Font
var _regular: Font
var _u := 1.0 / 1.5
var _shown_health := -1.0
var _shown_ult := 1.0
var _damage: Array[Dictionary] = []
var _damage_lane := 0
var _warm_scale := 0.0
var _on: CanvasItem = self # What the helpers below draw on.
var _parts := {} # Resting parts by name; see HudLayer.gd.
var _pills := {}
var _had_marks := true
var _frost: ColorRect # Ice on the edges of the screen after a perfect dodge.
var _frost_warm := 3
const HUD_LAYER := preload("res://game/characters/HudLayer.gd")
const ICON_DIR := "res://game/characters/ui/"
const ART_DIR := "res://game/hud/"
# The frame joins minimap, portrait and bars; the two fillings are below it in the
# same picture. All in its own pixels.
const FRAME_AT := Vector2(28.0, 10.0)
const FRAME_SCALE := 0.72
const FRAME_SIZE := Vector2(1523.0, 425.0)
const HP_FILL := Rect2(2, 427, 752, 58)
const HP_AT := Vector2(724.2, 51.9)
const ULT_FILL := Rect2(2, 488, 653, 37)
const ULT_AT := Vector2(720.0, 148.8)
const HP_TEXT := Vector2(728.0, 226.0) # Left end, middle of the digits.
const LEAF := Color(0.13, 0.36, 0.16)
const GREEN := Color(0.549, 0.863, 0.157)
const YELLOW := Color(1.0, 0.824, 0.157)
const RED := Color(0.902, 0.235, 0.235)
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
	_regular = _font("hud_regular.ttf")
	_frost = ColorRect.new()
	_frost.name = "Frost"
	_frost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frost.z_index = -1 # Under every number and button, and under the map.
	var ice := ShaderMaterial.new()
	ice.shader = load("res://game/characters/frost_edge.gdshader")
	_frost.material = ice
	add_child(_frost)
	_part("status", _draw_status)
	_part("goals", _draw_objectives)
	_part("stick", _draw_stick)
	for button: String in ["ult", "evade", "skill", "atk"]:
		_part(button, _draw_button.bind(button))
	_part("live", _draw_live)
	_fight = Button.new()
	_fight.name = "FightButton"
	_fight.text = "FIGHT"
	_fight.custom_minimum_size = Vector2(150, 46)
	_fight.visible = false
	_fight.pressed.connect(_start_fight)
	add_child(_fight)
	for picture: String in ["frame", "btn_atk", "btn_ult", "btn_evade", "btn_skill"]:
		var image := Image.new()
		if image.load_webp_from_buffer(FileAccess.get_file_as_bytes(ART_DIR + picture + ".webp")) == OK:
			image.generate_mipmaps()
			_icons[picture] = ImageTexture.create_from_image(image)
		else:
			push_error("HUD picture failed to load: " + picture)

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
	if is_instance_valid(player):
		var artifact := _artifact()
		_fight.visible = artifact != null and bool(artifact.call("can_start")) and not player.get("wardrobe_open")
		_fight.position = Vector2(size.x * 0.5 - 75, size.y * 0.67)
		_shown_health = player.health if _shown_health < 0.0 else move_toward(_shown_health, player.health, player.max_health * delta * 1.6)
		_shown_ult = move_toward(_shown_ult, player.ult_ready(), delta * 5.0)
	for number in _damage:
		number.age += delta
	for i in range(_damage.size() - 1, -1, -1):
		if _damage[i].age >= _damage[i].life:
			_damage.remove_at(i)
	if is_instance_valid(player):
		_refresh(_artifact())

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
	_parts.status.update(Rect2(_u * FRAME_AT, _u * FRAME_SCALE * FRAME_SIZE), [_shown_health, player.health, player.max_health, _shown_ult, _u])
	_parts.goals.update(Rect2(_left(20.0, 326.0), _left(620.0, 150.0)), [artifact.call("objectives") if artifact != null else [], _u])
	var center := _stick_center()
	_parts.stick.update(Rect2(center, Vector2.ZERO).grow(156.0 * _u), [center, _u])
	for button: String in ["ult", "evade", "skill", "atk"]:
		var place := _button_place(button)
		_parts[button].update(Rect2(place[0], Vector2.ZERO).grow((place[1] + 46.0) * _u), [place[0], _heat(button), _u])
	_parts.live.update_live([center, player.stick_knob if player.stick_touch != -1 else center, _u])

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
	return [player.call(("sword" if button == "atk" else button) + "_button_center", size), player.ATK_RADIUS if button == "atk" else player.SMALL_RADIUS]

# 1 right after a press, 0 again after 160 ms.
func _heat(button: String) -> float:
	var pressed_at: int = player.hud_pressed.get(button, 0)
	return clampf(1.0 - float(Time.get_ticks_msec() - pressed_at) / 160.0, 0.0, 1.0) if pressed_at > 0 else 0.0

func _draw_button(button: String) -> void:
	var place := _button_place(button)
	var center: Vector2 = place[0]
	var heat := _heat(button)
	# A press sinks in and lights up.
	var radius: float = place[1] * _u * (1.0 - 0.06 * heat)
	if _icons.has("btn_" + button):
		_on.draw_texture_rect(_icons["btn_" + button], Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false)
	if heat > 0.0:
		_on.draw_circle(center, radius * 0.98, Color(1.0, 1.0, 1.0, 0.30 * heat), true, -1.0, true)
	_text(_bold, center + Vector2(0.0, (place[1] + 21.0) * _u), button.to_upper(), 27.0, WHITE, 6.0)

func _draw_status() -> void:
	if not _icons.has("frame"):
		return
	var sheet: Texture2D = _icons["frame"]
	var zoom := FRAME_SCALE * _u
	var from := FRAME_AT * _u
	_on.draw_texture_rect_region(sheet, Rect2(from, FRAME_SIZE * zoom), Rect2(Vector2.ZERO, FRAME_SIZE), WHITE, false, true)
	for bar: Array in [[HP_FILL, HP_AT, clampf(_shown_health / player.max_health, 0.0, 1.0)], [ULT_FILL, ULT_AT, clampf(_shown_ult, 0.0, 1.0)]]:
		var part: Rect2 = bar[0]
		part.size.x *= bar[2]
		if part.size.x >= 4.0:
			_on.draw_texture_rect_region(sheet, Rect2(from + bar[1] * zoom, part.size * zoom), part, WHITE, false, true)
	var font_size := roundi(25.0 * _u)
	var at := from + HP_TEXT * zoom + Vector2(0.0, font_size * 0.3645)
	var text := "HP %d / %d" % [ceili(player.health), roundi(player.max_health)]
	_on.draw_string_outline(_bold, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, maxi(1, roundi(7.0 * _u)), WHITE)
	_on.draw_string(_bold, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, LEAF)

func _draw_objectives() -> void:
	var artifact := _artifact()
	if artifact == null:
		return
	var row := 0
	for goal in artifact.call("objectives"):
		var y := 350.0 + 44.0 * row
		var failed: bool = goal.state == "failed"
		var color := Color(1, 1, 1, 0.45) if failed else WHITE
		if goal.state == "done":
			color = Color(0.80, 0.98, 0.55)
			_on.draw_polyline(PackedVector2Array([_left(34, y), _left(40, y + 7), _left(51, y - 8)]), GREEN, 4.0 * _u, true)
		else:
			_on.draw_circle(_left(41.5, y), 7.8 * _u, Color(0.5, 0.5, 0.5, 0.7) if failed else GREEN, true, -1.0, true)
		_on.draw_string(_regular, _left(60.0, y + 12.0), goal.text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(27.0 * _u), color)
		row += 1

# Rests at the mockup position; a touch moves it under the thumb.
func _stick_center() -> Vector2:
	return player.stick_center if player.stick_touch != -1 else player.stick_rest(size)

func _draw_stick() -> void:
	var center := _stick_center()
	_on.draw_circle(center, 149.0 * _u, Color(0.114, 0.110, 0.125, 0.55), true, -1.0, true)
	_on.draw_arc(center, 149.0 * _u, 0.0, TAU, 96, Color(0.863, 0.863, 0.863, 0.72), 3.0 * _u, true)
	for side in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_on.draw_circle(center + side * 122.0 * _u, 9.7 * _u, Color(0.863, 0.871, 0.871, 0.79), true, -1.0, true)

# The knob under the thumb.
func _draw_live() -> void:
	var knob: Vector2 = player.stick_knob if player.stick_touch != -1 else _stick_center()
	_on.draw_circle(knob, 54.5 * _u, Color(0.235, 0.235, 0.275, 0.80), true, -1.0, true)
	_on.draw_arc(knob, 54.5 * _u, 0.0, TAU, 72, Color(0.90, 0.90, 0.91, 0.86), 3.0 * _u, true)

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
		_pill(center, Vector2(221.0, 21.5), WHITE)
		_pill(center, Vector2(216.5, 17.0), Color(0.169, 0.200, 0.184))
		var share := clampf(float(enemy.hp) / float(enemy.max_hp), 0.0, 1.0)
		var full := 216.5
		var width := maxf(full * share, 17.0)
		_pill(center + Vector2((width - full) * 0.5 * _u, 0.0), Vector2(width, 17.0), RED)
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

func _pill(center: Vector2, extent: Vector2, color: Color) -> void:
	var radius := roundi(extent.y * 0.5 * _u)
	var key := [color, radius]
	if not _pills.has(key):
		var shape := StyleBoxFlat.new()
		shape.bg_color = color
		shape.set_corner_radius_all(radius)
		shape.anti_aliasing = true
		_pills[key] = shape
	var box: StyleBoxFlat = _pills[key]
	_on.draw_style_box(box, Rect2(center - extent * 0.5 * _u, extent * _u))

func _draw() -> void:
	if player == null or not is_instance_valid(player):
		return
	_u = player.hud_scale(size) / 1.5
	_warm_digits()
	_draw_counter()
	_draw_enemies()
