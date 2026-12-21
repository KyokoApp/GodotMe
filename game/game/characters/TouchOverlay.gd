extends Control
## Lightweight, mouse-transparent touch controls; input is handled by Player.
var player

func _ready() -> void:
	name = "TouchOverlay"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if player == null or not is_instance_valid(player):
		return
	var center := Vector2(110, size.y - 105)
	if player.stick_touch != -1:
		center = player.stick_center
	draw_circle(center, 61, Color(0.08, 0.12, 0.11, 0.38))
	draw_arc(center, 61, 0, TAU, 48, Color(0.91, 0.82, 0.58, 0.75), 3.0)
	var knob: Vector2 = player.stick_knob if player.stick_touch != -1 else center
	draw_circle(knob, 25, Color(0.90, 0.80, 0.58, 0.7))
	var jump := Vector2(size.x - 100, size.y - 100)
	draw_circle(jump, 48, Color(0.12, 0.16, 0.13, 0.52))
	draw_arc(jump, 48, 0, TAU, 48, Color(0.91, 0.82, 0.58, 0.85), 3.0)
	draw_line(jump + Vector2(-13, 5), jump + Vector2(0, -9), Color(1, 0.92, 0.75), 4.0)
	draw_line(jump + Vector2(0, -9), jump + Vector2(13, 5), Color(1, 0.92, 0.75), 4.0)

	# Bottom bar selects the active spell; the existing button casts it.
	var skills := Vector2(size.x * 0.5, size.y - 52.0)
	for i in range(2):
		var skill_pos := skills + Vector2(-35.0 + 70.0 * i, 0)
		var active: bool = player.selected_skill == i
		draw_circle(skill_pos, 27, Color(0.12, 0.10, 0.18, 0.86))
		draw_arc(skill_pos, 27, 0, TAU, 40, Color(1.0, 0.84, 0.43) if active else Color(0.48, 0.48, 0.52), 3.0)
		draw_circle(skill_pos, 11, Color(1.0, 0.44, 0.08) if i == 0 else Color(1.0, 0.74, 0.25))
		if i == 1:
			draw_line(skill_pos + Vector2(-15, 8), skill_pos + Vector2(13, -8), Color(1.0, 0.92, 0.70), 3.0)

	# Magic button above the jump button.
	var shoot := Vector2(size.x - 195, size.y - 185)
	draw_circle(shoot, 42, Color(0.10, 0.13, 0.25, 0.80))
	draw_arc(shoot, 42, 0, TAU, 48, Color(0.91, 0.82, 0.58, 0.95), 3.0)
	var ink := Color(0.78, 0.91, 1.0)
	draw_circle(shoot, 13, Color(0.42, 0.73, 1.0, 0.75))
	draw_arc(shoot, 18, 0, TAU, 32, ink, 2.0)
	for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(shoot + dir * 22, shoot + dir * 28, ink, 3.0, true)
