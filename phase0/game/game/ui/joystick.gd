extends Control

const DEADZONE := 0.12
var finger := -1
var direction := Vector2.ZERO
var knob := Vector2.ZERO

func _ready() -> void:
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and finger == -1:
			var point := _local_point(event.position)
			if Rect2(Vector2.ZERO, size).has_point(point):
				finger = event.index
				_update_direction(point)
		elif not event.pressed and event.index == finger:
			_reset()
	elif event is InputEventScreenDrag and event.index == finger:
		_update_direction(_local_point(event.position))

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_reset()

func _local_point(point: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * point

func _update_direction(point: Vector2) -> void:
	var radius := minf(size.x, size.y) * 0.36
	if radius <= 0.0:
		_reset()
		return
	knob = (point - size * 0.5).limit_length(radius)
	var raw := knob / radius
	var strength := raw.length()
	direction = raw.normalized() * ((strength - DEADZONE) / (1.0 - DEADZONE)) if strength > DEADZONE else Vector2.ZERO
	queue_redraw()

func _reset() -> void:
	finger = -1
	direction = Vector2.ZERO
	knob = Vector2.ZERO
	queue_redraw()

func get_direction() -> Vector2:
	return direction

func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.36
	draw_circle(center, radius, Color(0.08, 0.15, 0.16, 0.55))
	draw_arc(center, radius, 0.0, TAU, 48, Color(0.55, 0.8, 0.74, 0.7), 3.0, true)
	draw_circle(center + knob, radius * 0.38, Color(0.65, 0.85, 0.81, 0.65))
