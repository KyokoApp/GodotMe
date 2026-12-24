extends Control
## The ground around her in greys, north up and moving with her, in a ring on the
## HUD panel (TouchOverlay.gd draws the panel below it). A tap brings her back
## to the diamond near the house.
const CENTER := Vector2(106.0, 104.0) # Middle and radius of the ring's opening,
const RADIUS := 74.0 # in pixels of a 1920x1080 screen.
const SIGHT := 26.0 # Metres from her to the ring.
const EDGE := 64
const SEA := Color8(44, 44, 44)
# The station, the path to it and its line, drawn over the picture.
const STATION := Rect2(34.4, -38.35, 11.2, 4.82)
const STATION_PATH: Array[Vector2] = [Vector2(40, -8.6), Vector2(40.6, -12.2), Vector2(40.2, -16.6), Vector2(39.8, -20.6), Vector2(41, -25), Vector2(43, -28.2), Vector2(43.6, -31.6)]
const STATION_LINE: Array[Vector2] = [Vector2(49.6, -39.32), Vector2(29.2, -39.34), Vector2(22.42, -39.76), Vector2(15.78, -41.2), Vector2(9.61, -44.02), Vector2(4.28, -48.21), Vector2(0.03, -53.51), Vector2(-3.2, -59.48), Vector2(-5.84, -65.75)]
const STYLE := preload("res://game/characters/HudStyle.gd")

var player: Node3D
var _picture: Texture2D
var _world := Vector2.ONE # Metres shown by the picture.
var _tapped := 1.0
var _shown: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE # Player.gd reads the touches.
	name = "MiniMap"
	add_to_group("minimap")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var image := Image.new()
	if image.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://game/hud/island.webp")) == OK:
		image.generate_mipmaps()
		_picture = ImageTexture.create_from_image(image)
	else:
		push_error("The island map failed to load")
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/world/island.json"))
	_world = Vector2(plan.world[0], plan.world[1])

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var unit: float = player.hud_scale((get_parent() as Control).size) / 1.5
	size = Vector2.ONE * RADIUS * 2.0 * unit
	position = CENTER * unit - size * 0.5
	_tapped = minf(1.0, _tapped + delta * 2.5)
	# Drawn again only when something on it moved.
	var dots := [size, _tapped, player.global_position, _forward()]
	for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
		if enemy is Node3D:
			dots.append(enemy.global_position)
	if dots != _shown:
		_shown = dots
		queue_redraw()

func tapped() -> void:
	_tapped = 0.0

## Whether a touch at this point of the screen is on the round map.
func contains(at: Vector2) -> bool:
	return is_visible_in_tree() and at.distance_to(get_global_rect().get_center()) <= size.x * 0.5 * 1.2

func _here() -> Vector2:
	return Vector2(player.global_position.x, player.global_position.z)

func world_to_map(point: Vector2) -> Vector2:
	return size * 0.5 + (point - _here()) * (size.x * 0.5 / SIGHT)

func _forward() -> Vector2:
	var visual := player.get_node_or_null("CharacterVisual") as Node3D
	if visual == null:
		return Vector2(0, -1)
	var dir := visual.global_transform.basis.z
	return Vector2(dir.x, dir.z).normalized()

func _draw() -> void:
	if not is_instance_valid(player):
		return
	var middle := size * 0.5
	var radius := size.x * 0.5
	var unit := radius / RADIUS
	var disc := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in EDGE:
		var spoke := Vector2.from_angle(TAU * i / EDGE)
		disc.append(middle + spoke * radius)
		uvs.append((_here() + spoke * SIGHT) / _world + Vector2.ONE * 0.5)
	draw_colored_polygon(disc, SEA)
	if _picture != null:
		draw_colored_polygon(disc, Color.WHITE, uvs, _picture)
	_trail(STATION_PATH, Color8(112, 112, 112), 5.0 * unit)
	_trail(STATION_LINE, Color8(196, 196, 196), 2.5 * unit)
	_trail([STATION.position + Vector2(0, 2.4), Vector2(STATION.end.x, STATION.position.y + 2.4)], Color8(214, 214, 214), 9.0 * unit)
	if _tapped < 1.0:
		draw_circle(middle, radius, Color(1, 1, 1, 0.45 * (1.0 - _tapped)))
	# Enemies she can meet, while they are alive: diamonds.
	for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
		if enemy is Node3D:
			var dot := world_to_map(Vector2(enemy.global_position.x, enemy.global_position.z))
			if dot.distance_to(middle) < radius - 9.0 * unit:
				_mark(dot, [Vector2(0, -7), Vector2(7, 0), Vector2(0, 7), Vector2(-7, 0)], unit)
	# Home stays on the map: at the ring, in its direction, when it is far.
	var home := world_to_map(Vector2(player.home.x, player.home.z)) - middle
	_mark(middle + home.limit_length(radius - 15.0 * unit), [Vector2(0, -9), Vector2(9, -1), Vector2(6, -1), Vector2(6, 7), Vector2(-6, 7), Vector2(-6, -1), Vector2(-9, -1)], unit)
	var forward := _forward()
	var side := Vector2(-forward.y, forward.x)
	_mark(middle, [forward * 14.0, side * 9.0 - forward * 10.0, forward * -5.0, side * -9.0 - forward * 10.0], unit)
	draw_arc(middle, radius + 1.0 * unit, 0.0, TAU, 72, STYLE.BLACK, 6.0 * unit, true)
	draw_arc(middle, radius + 1.0 * unit, 0.0, TAU, 72, Color(STYLE.WHITE, 0.9), 2.5 * unit, true)

# A line on the ground, cut off at the ring.
func _trail(points: Array, color: Color, width: float) -> void:
	var middle := size * 0.5
	for i in points.size() - 1:
		var a := world_to_map(points[i])
		var b := world_to_map(points[i + 1])
		var cut := Geometry2D.segment_intersects_circle(a, b, middle, size.x * 0.5)
		var back := Geometry2D.segment_intersects_circle(b, a, middle, size.x * 0.5)
		var inside := a.distance_to(middle) < size.x * 0.5
		if not inside and cut < 0.0:
			continue
		var from := a if inside else a.lerp(b, cut)
		var to := b if b.distance_to(middle) < size.x * 0.5 or back < 0.0 else b.lerp(a, back)
		draw_line(from, to, color, width, true)

# A white shape with a black rim, readable on every grey of the ground.
func _mark(at: Vector2, outline: Array, unit: float) -> void:
	for look: Array in [[1.45, STYLE.BLACK], [1.0, STYLE.WHITE]]:
		var shape := PackedVector2Array()
		for corner: Vector2 in outline:
			shape.append(at + corner * unit * float(look[0]))
		draw_colored_polygon(shape, look[1])
