extends Control
## Gameplay HUD inspired by the mobile gameplay references documented in
## docs/REFERENSI_UI.md. Icons are Lucide, not artwork from either game.
var player
var _icons := {}
var _retry: Button
var _interact: Button
var _portrait: Texture2D
const ICON_DIR := "res://game/characters/ui/"
const INK := Color(0.94, 0.97, 0.98, 0.96)

func _ready() -> void:
	name = "TouchOverlay"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_retry = Button.new()
	_retry.name = "RetryButton"
	_retry.text = "ULANGI"
	_retry.custom_minimum_size = Vector2(150, 46)
	_retry.visible = false
	_retry.pressed.connect(_restart)
	add_child(_retry)
	_interact = Button.new()
	_interact.name = "InteractButton"
	_interact.custom_minimum_size = Vector2(170, 48)
	_interact.visible = false
	_interact.pressed.connect(_interact_with_fire)
	add_child(_interact)
	var portrait_image := Image.new()
	if portrait_image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://game/characters/lpc/walk.png")) == OK:
		var portrait := portrait_image.get_region(Rect2i(16, 128 + 8, 32, 40))
		_portrait = ImageTexture.create_from_image(portrait)
	for icon in ["swords", "arrow-up", "sparkles", "flame"]:
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(ICON_DIR + icon + ".png")) == OK:
			_icons[icon] = ImageTexture.create_from_image(image)

func _process(_delta: float) -> void:
	if is_instance_valid(player):
		var arena: Node = player.get_parent().get_node_or_null("ArenaDirector")
		_retry.visible = arena != null and arena.get("state") in ["victory", "defeat"]
		_retry.position = size * Vector2(0.5, 0.61) - Vector2(75, 23)
		var exploration: Node = player.get_parent().get_node_or_null("Exploration")
		_interact.visible = exploration != null and bool(exploration.call("can_interact"))
		_interact.position = Vector2(size.x * 0.5 - 85, size.y * 0.70)
		if exploration != null:
			_interact.text = "ISTIRAHAT" if exploration.get("lit") else "NYALAKAN"
	queue_redraw()

func _interact_with_fire() -> void:
	if is_instance_valid(player):
		var exploration: Node = player.get_parent().get_node_or_null("Exploration")
		if exploration != null:
			exploration.call("interact")

func _restart() -> void:
	if not is_instance_valid(player):
		return
	var arena: Node = player.get_parent().get_node_or_null("ArenaDirector")
	if arena != null:
		arena.call("start_run")

func _action(center: Vector2, radius: float, icon: String, icon_size: float) -> void:
	# Transparent charcoal disc, soft inner outline, and white icon hierarchy.
	draw_circle(center + Vector2(0, 2), radius + 1, Color(0.0, 0.0, 0.0, 0.20), true, -1.0, true)
	draw_circle(center, radius, Color(0.035, 0.055, 0.072, 0.48), true, -1.0, true)
	draw_arc(center, radius - 1.0, 0, TAU, 64, Color(0.86, 0.92, 0.94, 0.53), 1.5, true)
	draw_arc(center, radius - 5.0, 0.22 * PI, 0.78 * PI, 20, Color(0.9, 0.95, 1.0, 0.22), 1.0, true)
	if _icons.has(icon):
		draw_texture_rect(_icons[icon], Rect2(center - Vector2.ONE * icon_size * 0.5, Vector2.ONE * icon_size), false, INK)

func _draw() -> void:
	if player == null or not is_instance_valid(player):
		return
	var scale: float = player.hud_scale(size)
	var arena: Node = player.get_parent().get_node_or_null("ArenaDirector")
	var font := ThemeDB.fallback_font
	var label := maxi(11, int(15 * scale))
	if _portrait != null:
		draw_texture_rect(_portrait, Rect2(Vector2(16, 12) * scale, Vector2(46, 58) * scale), false)
	var bar_origin := Vector2(70, 22) * scale
	var bar_width := 170.0 * scale
	for data in [[float(player.hp) / player.max_hp, Color(0.72, 0.18, 0.18), "HP"], [float(player.stamina) / player.max_stamina, Color(0.27, 0.68, 0.49), "ST"]]:
		draw_rect(Rect2(bar_origin, Vector2(bar_width, 12 * scale)), Color(0.02, 0.02, 0.03, 0.8))
		draw_rect(Rect2(bar_origin + Vector2.ONE * 2 * scale, Vector2((bar_width - 4 * scale) * clampf(data[0], 0.0, 1.0), 8 * scale)), data[1])
		draw_string(font, bar_origin + Vector2(bar_width + 6 * scale, 10 * scale), data[2], HORIZONTAL_ALIGNMENT_LEFT, -1, label, INK)
		bar_origin.y += 18 * scale
	var exploration: Node = player.get_parent().get_node_or_null("Exploration")
	if exploration != null and float(exploration.get("message_time")) > 0.0:
		draw_string(font, Vector2(size.x * 0.5 - 200 * scale, 36 * scale), str(exploration.get("message")), HORIZONTAL_ALIGNMENT_CENTER, 400 * scale, label, INK)
	if arena != null:
		var state: String = arena.get("state")
		var boss: Node3D = arena.get("boss")
		if is_instance_valid(boss) and state == "fighting":
			var rect := Rect2(Vector2(size.x * 0.5 - 150 * scale, 25 * scale), Vector2(300 * scale, 12 * scale))
			draw_rect(rect, Color(0.03, 0.02, 0.025, 0.85))
			draw_rect(Rect2(rect.position + Vector2.ONE * 2 * scale, Vector2((rect.size.x - 4 * scale) * clampf(float(boss.get("hp")) / float(boss.get("max_hp")), 0.0, 1.0), 8 * scale)), Color(0.67, 0.16, 0.14))
			draw_string(font, rect.position + Vector2(0, -4 * scale), "PENJAGA RERUNTUHAN", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, label, INK)
		elif state in ["waiting", "fighting"]:
			var message := "BERSIAP" if state == "waiting" and int(arena.get("wave")) == 0 else ("GELOMBANG %d" % mini(int(arena.get("wave")), 2))
			draw_string(font, Vector2(size.x * 0.5 - 100 * scale, 34 * scale), message, HORIZONTAL_ALIGNMENT_CENTER, 200 * scale, label, INK)
		if state in ["victory", "defeat"]:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.025, 0.72))
			var outcome := "MENANG" if state == "victory" else "KALAH"
			draw_string(font, Vector2(size.x * 0.5 - 130, size.y * 0.48), outcome, HORIZONTAL_ALIGNMENT_CENTER, 260, 36, INK)
	# Floating left joystick, matching the input's movable touch origin.
	var center := Vector2(110, size.y - 105)
	if player.stick_touch != -1:
		center = player.stick_center
	draw_circle(center, 58 * scale, Color(0.035, 0.05, 0.07, 0.22), true, -1.0, true)
	draw_arc(center, 58 * scale, 0, TAU, 64, Color(0.9, 0.95, 0.98, 0.30), 1.5, true)
	var knob: Vector2 = player.stick_knob if player.stick_touch != -1 else center
	draw_circle(knob, 22 * scale, Color(0.9, 0.96, 1.0, 0.34), true, -1.0, true)
	draw_arc(knob, 22 * scale, 0, TAU, 48, Color(0.96, 0.98, 1.0, 0.52), 1.0, true)

	var attack: Vector2 = player.attack_button_center(size)
	var jump: Vector2 = player.jump_button_center(size)
	_action(attack, 46 * scale, "swords", 40 * scale)
	_action(jump, 32 * scale, "arrow-up", 27 * scale)
	var slot: Rect2 = player.skill_button_rect(size)
	var skill_pos := slot.get_center()
	_action(skill_pos, 31 * scale, "sparkles", 27 * scale)
	var skill_label: String = player.skill_name(player.selected_skill)
	var label_font := ThemeDB.fallback_font
	var label_size := maxi(10, int(13 * scale))
	var label_width := label_font.get_string_size(skill_label, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size).x
	draw_string(label_font, skill_pos + Vector2(-label_width * 0.5, 53 * scale), skill_label, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, INK)

	if player.skill_menu_open:
		var panel: Rect2 = player.skill_menu_rect(size)
		draw_rect(panel, Color(0.045, 0.065, 0.09, 0.95))
		draw_rect(panel, Color(0.83, 0.9, 0.93, 0.60), false, 1.0)
		draw_string(label_font, panel.position + Vector2(14, 29) * scale, "PILIH SKILL", HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, int(17 * scale)), INK)
		var colors := [Color(1.0, 0.44, 0.08), Color(1.0, 0.74, 0.25), Color(0.65, 0.9, 1.0), Color(0.98, 0.87, 0.30), Color(0.2, 0.65, 1.0)]
		for i in range(player.skill_count()):
			var row: Rect2 = player.skill_option_rect(size, i)
			var active: bool = player.selected_skill == i
			draw_rect(row, Color(0.30, 0.39, 0.43, 0.85) if active else Color(0.13, 0.17, 0.21, 0.88))
			draw_circle(row.position + Vector2(23 * scale, row.size.y * 0.5), 9 * scale, colors[i], true, -1.0, true)
			draw_string(label_font, row.position + Vector2(43 * scale, row.size.y * 0.5 + 6 * scale), player.skill_name(i), HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 50 * scale, maxi(11, int(17 * scale)), Color.WHITE)
