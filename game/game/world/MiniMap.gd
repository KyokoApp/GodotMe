extends Control
## The whole island at a glance, north up. A tap brings her back to the diamond.
var player: Node3D
var _picture: Texture2D
var _world := Vector2.ONE # Metres shown.
var _font: Font
var _tapped := 1.0
var _board: Control # Picture, frame and caption; see HudLayer.gd.
var _frame: StyleBoxFlat
var _shown: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE # Player.gd reads the touches.
	name = "MiniMap"
	add_to_group("minimap")
	offset_left = 24.0
	offset_top = 190.0
	offset_right = 220.0
	offset_bottom = 310.0
	_picture = load("res://game/world/WorldArt.gd").tex("res://game/world/textures/map.png")
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/world/island.json"))
	_world = Vector2(plan.world[0], plan.world[1])
	var font := FontFile.new()
	font.data = FileAccess.get_file_as_bytes("res://game/characters/ui/hud_bold.ttf")
	_font = font
	_frame = StyleBoxFlat.new()
	_frame.draw_center = false
	_frame.set_border_width_all(2)
	_frame.set_corner_radius_all(12)
	_board = preload("res://game/characters/HudLayer.gd").new(_draw_board)
	_board.name = "Board"
	_board.show_behind_parent = true
	add_child(_board)

func _process(delta: float) -> void:
	_tapped = minf(1.0, _tapped + delta * 2.5)
	_board.update(Rect2(Vector2(-6.0, -6.0), size + Vector2(12.0, 32.0)), [size, _tapped])
	# The dots are drawn again only when one of them moved.
	var dots := [size]
	if is_instance_valid(player):
		dots.append_array([player.global_position, _forward()])
	for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
		if enemy is Node3D:
			dots.append(enemy.global_position)
	if dots != _shown:
		_shown = dots
		queue_redraw()

func tapped() -> void:
	_tapped = 0.0

func world_to_map(point: Vector2) -> Vector2:
	return (point / _world + Vector2.ONE * 0.5) * size

func _forward() -> Vector2:
	var visual := player.get_node_or_null("CharacterVisual") as Node3D
	if visual == null:
		return Vector2(0, -1)
	var dir := visual.global_transform.basis.z
	return Vector2(dir.x, dir.z).normalized()

func _draw_board(canvas: CanvasItem) -> void:
	canvas.draw_texture_rect(_picture, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, 0.92))
	_frame.border_color = Color(0.92, 0.96, 1.0, 0.8).lerp(Color(0.3, 0.75, 1.0), 1.0 - _tapped)
	canvas.draw_style_box(_frame, Rect2(Vector2.ZERO, size))
	var caption := "TAP: BACK TO HOUSE"
	canvas.draw_string_outline(_font, Vector2(8, size.y + 15), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0.02, 0.03, 0.06, 0.7))
	canvas.draw_string(_font, Vector2(8, size.y + 15), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.92, 0.96, 1.0, 0.95))

func _draw() -> void:
	if not is_instance_valid(player):
		return
	# Enemies she can meet, while they are alive.
	for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
		if enemy is Node3D:
			draw_circle(world_to_map(Vector2(enemy.global_position.x, enemy.global_position.z)), 2.6, Color(0.45, 0.08, 0.06), true, -1.0, true)
	var marker := world_to_map(Vector2(player.global_position.x, player.global_position.z))
	var forward := _forward()
	var side := Vector2(-forward.y, forward.x)
	draw_circle(marker, 7.0, Color(0.05, 0.07, 0.12, 0.85), true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([marker + forward * 7, marker - forward * 4 + side * 4, marker - forward * 4 - side * 4]), Color(0.97, 0.97, 0.87))
