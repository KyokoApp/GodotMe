extends Control
## Lightweight, mouse-transparent touch controls; input is handled by Player.
var player

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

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

	# Bow/arrow button is distinct from jump and camera drag.
	var shoot := Vector2(size.x - 195, size.y - 185)
	draw_circle(shoot, 39, Color(0.12, 0.16, 0.13, 0.52))
	draw_arc(shoot, 39, 0, TAU, 48, Color(0.91, 0.82, 0.58, 0.85), 3.0)
	var ink := Color(1, 0.92, 0.75)
	draw_line(shoot + Vector2(-12, 12), shoot + Vector2(12, -12), ink, 3.0, true)
	draw_line(shoot + Vector2(12, -12), shoot + Vector2(2, -11), ink, 3.0, true)
	draw_line(shoot + Vector2(12, -12), shoot + Vector2(11, -2), ink, 3.0, true)
	draw_arc(shoot + Vector2(-7, -7), 19, 0.05, PI * 0.48, 20, ink, 3.0, true)
