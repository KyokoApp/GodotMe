extends Control
## Circular, north-up overview; world -Z is up on the map.
var player: Node3D
var world_radius := 1.0
var coastline := PackedVector2Array()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "MiniMap"
	offset_left = 24.0
	offset_top = 105.0
	offset_right = 188.0
	offset_bottom = 269.0

func _process(_delta: float) -> void:
	queue_redraw()

func world_to_map(point: Vector2) -> Vector2:
	return size * 0.5 + point / world_radius * (minf(size.x, size.y) * 0.5 - 14.0)

func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	# Subdued circular navigation disc and compass, as in the mobile references.
	draw_circle(center + Vector2(0, 2), radius, Color(0.01, 0.02, 0.03, 0.28), true, -1.0, true)
	draw_circle(center, radius - 3, Color(0.10, 0.15, 0.18, 0.78), true, -1.0, true)
	draw_circle(center, radius - 10, Color(0.06, 0.22, 0.30, 0.90), true, -1.0, true)
	if coastline.size() >= 3:
		var island := PackedVector2Array()
		for point in coastline:
			island.append(world_to_map(point))
		draw_colored_polygon(island, Color(0.36, 0.50, 0.37, 0.95))
		island.append(island[0])
		draw_polyline(island, Color(0.83, 0.78, 0.59, 0.9), 1.5, true)
	draw_arc(center, radius - 3, 0, TAU, 96, Color(0.90, 0.94, 0.95, 0.70), 2.0, true)
	draw_arc(center, radius - 8, 0, TAU, 96, Color(0.90, 0.94, 0.95, 0.22), 1.0, true)
	draw_line(center + Vector2(0, -radius + 5), center + Vector2(0, -radius + 16), Color(0.96, 0.98, 1.0, 0.9), 2.0, true)
	if is_instance_valid(player):
		var marker := world_to_map(Vector2(player.global_position.x, player.global_position.z))
		var visual := player.get_node_or_null("CharacterVisual") as Node3D
		var forward := Vector2(0, -1)
		if visual != null:
			var dir := visual.global_transform.basis.z
			forward = Vector2(dir.x, dir.z).normalized()
		var side := Vector2(-forward.y, forward.x)
		draw_circle(marker, 7.0, Color(0.05, 0.07, 0.12, 0.85), true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([marker + forward * 7, marker - forward * 4 + side * 4, marker - forward * 4 - side * 4]), Color(0.97, 0.97, 0.87))
