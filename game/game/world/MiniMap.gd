extends Control
## North-up overview of the flat world. World -Z is up on the map.
var player: Node3D
var world_size := Vector2.ONE
var path_points: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "MiniMap"
	offset_left = 24.0
	offset_top = 22.0
	offset_right = 204.0
	offset_bottom = 170.0

func _process(_delta: float) -> void:
	queue_redraw()

func world_to_map(point: Vector2) -> Vector2:
	var margin := 10.0
	var inner := size - Vector2.ONE * margin * 2.0
	return Vector2(margin, margin) + (point / world_size + Vector2(0.5, 0.5)) * inner

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.12, 0.10, 0.88))
	draw_rect(Rect2(Vector2(4, 4), size - Vector2(8, 8)), Color(0.36, 0.39, 0.43, 0.95))
	draw_rect(Rect2(Vector2(4, 4), size - Vector2(8, 8)), Color(0.88, 0.79, 0.56), false, 2.0)
	for i in range(path_points.size() - 1):
		draw_line(world_to_map(path_points[i]), world_to_map(path_points[i + 1]), Color(0.77, 0.67, 0.46), 2.5, true)
	if is_instance_valid(player):
		var marker := world_to_map(Vector2(player.global_position.x, player.global_position.z))
		var visual := player.get_node_or_null("CharacterVisual") as Node3D
		var forward := Vector2(0, -1)
		if visual != null:
			var dir := visual.global_transform.basis.z
			forward = Vector2(dir.x, dir.z).normalized()
		var side := Vector2(-forward.y, forward.x)
		draw_circle(marker, 8.0, Color(0.07, 0.10, 0.09, 0.8))
		draw_colored_polygon(PackedVector2Array([marker + forward * 8, marker - forward * 5 + side * 5, marker - forward * 5 - side * 5]), Color(1.0, 0.90, 0.65))
