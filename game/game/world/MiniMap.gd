extends Control
## Circular, north-up overview; world -Z is up on the map.
var player: Node3D
var world_radius := 1.0
var path_points: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "MiniMap"
	offset_left = 24.0
	offset_top = 22.0
	offset_right = 188.0
	offset_bottom = 186.0

func _process(_delta: float) -> void:
	queue_redraw()

func world_to_map(point: Vector2) -> Vector2:
	return size * 0.5 + point / world_radius * (minf(size.x, size.y) * 0.5 - 14.0)

func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	# Dark moonlit slate and antique-gold rings echo the parchment launcher UI.
	draw_circle(center + Vector2(0, 3), radius, Color(0.02, 0.03, 0.07, 0.5), true, -1.0, true)
	draw_circle(center, radius - 2, Color(0.10, 0.13, 0.21, 0.96), true, -1.0, true)
	draw_circle(center, radius - 9, Color(0.20, 0.25, 0.35, 0.98), true, -1.0, true)
	draw_arc(center, radius - 3, 0, TAU, 96, Color(0.88, 0.76, 0.51), 3.0, true)
	draw_arc(center, radius - 9, 0, TAU, 96, Color(0.63, 0.56, 0.43), 1.0, true)
	# Small north tick, no title overlay.
	draw_line(center + Vector2(0, -radius + 4), center + Vector2(0, -radius + 13), Color(1.0, 0.88, 0.63), 2.0, true)
	for i in range(path_points.size() - 1):
		draw_line(world_to_map(path_points[i]), world_to_map(path_points[i + 1]), Color(0.68, 0.64, 0.56, 0.65), 2.0, true)
	if is_instance_valid(player):
		var marker := world_to_map(Vector2(player.global_position.x, player.global_position.z))
		var visual := player.get_node_or_null("CharacterVisual") as Node3D
		var forward := Vector2(0, -1)
		if visual != null:
			var dir := visual.global_transform.basis.z
			forward = Vector2(dir.x, dir.z).normalized()
		var side := Vector2(-forward.y, forward.x)
		draw_circle(marker, 7.0, Color(0.05, 0.07, 0.12, 0.85), true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([marker + forward * 7, marker - forward * 4 + side * 4, marker - forward * 4 - side * 4]), Color(1.0, 0.90, 0.68))
