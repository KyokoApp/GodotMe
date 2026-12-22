extends Control
## Gameplay HUD inspired by the mobile gameplay references documented in
## docs/REFERENSI_UI.md. Icons are Lucide, not artwork from either game.
var player
var _icons := {}
var _fight: Button
var _auto: Button
const ICON_DIR := "res://game/characters/ui/"
const INK := Color(0.94, 0.97, 0.98, 0.96)

func _ready() -> void:
	name = "TouchOverlay"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fight = Button.new()
	_fight.name = "FightButton"
	_fight.text = "FIGHT"
	_fight.custom_minimum_size = Vector2(150, 46)
	_fight.visible = false
	_fight.pressed.connect(_start_fight)
	add_child(_fight)
	_auto = Button.new()
	_auto.name = "AutoAimButton"
	_auto.custom_minimum_size = Vector2(160, 42)
	_auto.pressed.connect(_toggle_aim)
	add_child(_auto)
	for icon in ["swords", "arrow-up", "sparkles", "flame", "zhao_portrait"]:
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(ICON_DIR + icon + ".png")) == OK:
			_icons[icon] = ImageTexture.create_from_image(image)

func _process(_delta: float) -> void:
	if is_instance_valid(player):
		var artifact: Node = player.get_parent().get_node_or_null("HologramArtifact")
		_fight.visible = artifact != null and bool(artifact.call("can_start")) and not player.get("wardrobe_open")
		_fight.position = Vector2(size.x * 0.5 - 75, size.y * 0.67)
		_auto.position = Vector2(size.x * 0.5 - 80, 18)
		_auto.text = "AUTO AIM: ON" if player.get("auto_aim_enabled") else "AUTO AIM: OFF"
		_auto.visible = not player.get("wardrobe_open")
	queue_redraw()

func _start_fight() -> void:
	if is_instance_valid(player):
		var artifact: Node = player.get_parent().get_node_or_null("HologramArtifact")
		if artifact != null:
			artifact.call("start_fight")

func _toggle_aim() -> void:
	if is_instance_valid(player):
		player.call("toggle_auto_aim")

func _action(center: Vector2, radius: float, icon: String, icon_size: float) -> void:
	# Transparent charcoal disc, soft inner outline, and white icon hierarchy.
	draw_circle(center + Vector2(0, 2), radius + 1, Color(0.0, 0.0, 0.0, 0.20), true, -1.0, true)
	draw_circle(center, radius, Color(0.035, 0.045, 0.025, 0.84), true, -1.0, true)
	draw_arc(center, radius - 1.0, 0, TAU, 64, Color(0.78, 0.92, 0.14, 0.90), 1.5, true)
	draw_arc(center, radius - 5.0, 0.22 * PI, 0.78 * PI, 20, Color(0.9, 0.95, 1.0, 0.22), 1.0, true)
	if _icons.has(icon):
		draw_texture_rect(_icons[icon], Rect2(center - Vector2.ONE * icon_size * 0.5, Vector2.ONE * icon_size), false, INK)

func _draw() -> void:
	if player == null or not is_instance_valid(player):
		return
	var scale: float = player.hud_scale(size)
	var hp_width := 190.0 * scale
	var hp_pos := Vector2(85, 34) * scale
	draw_circle(Vector2(46, 47) * scale, 31 * scale, Color(0.04, 0.05, 0.03, 0.95), true, -1.0, true)
	if _icons.has("zhao_portrait"):
		draw_texture_rect(_icons["zhao_portrait"], Rect2(Vector2(20, 21) * scale, Vector2(52, 52) * scale), false)
	draw_arc(Vector2(46, 47) * scale, 29 * scale, 0, TAU, 48, Color(0.85, 0.97, 0.16), 3 * scale, true)
	draw_rect(Rect2(hp_pos, Vector2(hp_width, 16 * scale)), Color(0.03, 0.04, 0.02, 0.9))
	draw_rect(Rect2(hp_pos + Vector2.ONE * 2 * scale, Vector2((hp_width - 4 * scale) * clampf(float(player.health) / float(player.max_health), 0.0, 1.0), 12 * scale)), Color(0.65, 0.86, 0.12))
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
	_action(attack, 36 * scale, "flame", 32 * scale)
	if player.get("_charging"):
		var power := clampf(float(player.get("_charge_time")) / player.CHARGE_MAX_TIME, 0.0, 1.0)
		draw_arc(attack, 60 * scale, -PI * 0.5, -PI * 0.5 + TAU * power, 48, Color(1.0, 0.78, 0.3, 0.95), 5 * scale, true)
	_action(jump, 38 * scale, "arrow-up", 33 * scale)
	_action(player.sword_button_center(size), 54 * scale, "swords", 50 * scale)
	_action(player.evade_button_center(size), 36 * scale, "sparkles", 28 * scale)
	var slot: Rect2 = player.skill_button_rect(size)
	var skill_pos := slot.get_center()
	_action(skill_pos, 36 * scale, "sparkles", 32 * scale)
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
		var colors := [Color(1.0, 0.44, 0.08), Color(0.98, 0.87, 0.30)]
		for i in range(player.skill_count()):
			var row: Rect2 = player.skill_option_rect(size, i)
			var active: bool = player.selected_skill == i
			draw_rect(row, Color(0.30, 0.39, 0.43, 0.85) if active else Color(0.13, 0.17, 0.21, 0.88))
			draw_circle(row.position + Vector2(23 * scale, row.size.y * 0.5), 9 * scale, colors[i], true, -1.0, true)
			draw_string(label_font, row.position + Vector2(43 * scale, row.size.y * 0.5 + 6 * scale), player.skill_name(i), HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 50 * scale, maxi(11, int(17 * scale)), Color.WHITE)
