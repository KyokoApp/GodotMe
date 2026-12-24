extends Control
## The ground around her, north up and moving with her, inside the round ring of
## the HUD frame (TouchOverlay.gd draws the frame over it). A tap brings her back
## to the diamond near the house.
const CENTER := Vector2(181.6, 170.9) # Middle and radius of the ring's opening,
const RADIUS := 117.0 # in pixels of a 1920x1080 screen.
const SIGHT := 26.0 # Metres from her to the ring.
const EDGE := 64
const SEA := Color8(114, 189, 183)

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
	return is_visible_in_tree() and at.distance_to(get_global_rect().get_center()) <= size.x * 0.5 * 1.15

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
	# A little under the ring, so no gap can show.
	for i in EDGE:
		var spoke := Vector2.from_angle(TAU * i / EDGE) * 1.03
		disc.append(middle + spoke * radius)
		uvs.append((_here() + spoke * SIGHT) / _world + Vector2.ONE * 0.5)
	draw_colored_polygon(disc, SEA)
	if _picture != null:
		draw_colored_polygon(disc, Color.WHITE, uvs, _picture)
	if _tapped < 1.0:
		draw_circle(middle, radius, Color(1, 1, 1, 0.45 * (1.0 - _tapped)))
	# Enemies she can meet, while they are alive.
	for enemy in get_tree().get_nodes_in_group("targetable_enemies"):
		if enemy is Node3D:
			var dot := world_to_map(Vector2(enemy.global_position.x, enemy.global_position.z))
			if dot.distance_to(middle) < radius - 6.0 * unit:
				draw_circle(dot, 7.0 * unit, Color.WHITE, true, -1.0, true)
				draw_circle(dot, 5.0 * unit, Color(0.86, 0.20, 0.16), true, -1.0, true)
	# Home stays on the map: at the ring, in its direction, when it is far.
	var home := world_to_map(Vector2(player.home.x, player.home.z)) - middle
	_pin(middle + home.limit_length(radius - 24.0 * unit), unit)
	var forward := _forward()
	var side := Vector2(-forward.y, forward.x)
	for look: Array in [[1.62, Color(0.16, 0.14, 0.10, 0.75)], [1.42, Color.WHITE], [1.0, Color(0.96, 0.42, 0.13)]]:
		var s: float = look[0] * unit
		draw_colored_polygon(PackedVector2Array([middle + forward * 17.0 * s, middle + (side * 12.0 - forward * 12.0) * s, middle - forward * 6.5 * s, middle - (side * 12.0 + forward * 12.0) * s]), look[1])

func _pin(tip: Vector2, unit: float) -> void:
	for look: Array in [[2.5, Color(0.16, 0.24, 0.13, 0.6)], [0.0, Color.WHITE]]:
		var r: float = (10.5 + look[0]) * unit
		var head := tip - Vector2(0, 11.0 * unit)
		draw_circle(head, r, look[1], true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([head + Vector2(-r * 0.86, r * 0.5), head + Vector2(r * 0.86, r * 0.5), tip + Vector2(0, (8.0 + look[0] * 1.6) * unit)]), look[1])
	draw_circle(tip - Vector2(0, 11.0 * unit), 4.8 * unit, Color(0.33, 0.62, 0.25), true, -1.0, true)
