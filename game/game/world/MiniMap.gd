extends Control
## The ground around her in greys, north up and moving with her, in a ring on the
## HUD panel (TouchOverlay.gd draws the panel below it). A tap brings her back
## to the diamond near the house.
const CENTER := Vector2(182.0, 116.0) # Middle and radius of the ring's opening,
const RADIUS := 111.0 # in pixels of a 1920x1080 screen (the mockup's round map, top left).
const SIGHT := 26.0 # Metres from her to the ring.
const EDGE := 64
const SEA := Color(0.20, 0.42, 0.46) # The water beyond the painted island.
# The ramp the grey relief is dyed with: soft teal water, olive meadow, sandy
# shore, pale rock and a cream summit. Readable at a glance under any weather.
const RAMP := [
	[0.00, Color(0.20, 0.42, 0.46)],
	[0.16, Color(0.29, 0.50, 0.51)],
	[0.30, Color(0.53, 0.53, 0.35)],
	[0.46, Color(0.42, 0.48, 0.27)],
	[0.62, Color(0.47, 0.55, 0.31)],
	[0.78, Color(0.62, 0.66, 0.47)],
	[0.90, Color(0.76, 0.77, 0.66)],
	[1.00, Color(0.89, 0.89, 0.83)],
]
# The path to the station, drawn over the picture.
const STATION_PATH: Array[Vector2] = [Vector2(40, -8.6), Vector2(40.6, -12.2), Vector2(40.2, -16.6), Vector2(39.8, -20.6), Vector2(41, -25), Vector2(43, -28.2), Vector2(43.6, -31.6)]
const STYLE := preload("res://game/characters/HudStyle.gd")

var player: Node3D
var _picture: Texture2D
var _world := Vector2.ONE # Metres shown by the picture.
var _far_picture: Texture2D
var _far_world := Rect2() # Where the far island's picture lies.
var _railway: Node
var _line := PackedVector2Array()
var _tapped := 1.0
var _shown: Array = []
var _picture_layer: Node2D
var _sea_layer: Node2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE # Player.gd reads the touches.
	name = "MiniMap"
	add_to_group("minimap")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_picture = _load_picture("res://game/hud/island.webp")
	_far_picture = _load_picture("res://game/world/railway/map.webp")
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/world/island.json"))
	_world = Vector2(plan.world[0], plan.world[1])
	var far: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/world/railway/far.json"))
	_far_world.size = Vector2(far.world[0], far.world[1])
	_far_world.position = Vector2(far.at[0], far.at[1]) - _far_world.size * 0.5
	_build_picture_layer()

# The map picture is dyed with hud_map_color.gdshader; it lives in a child drawn
# behind this one, so the roads, platforms and markers stay crisp on top.
func _build_picture_layer() -> void:
	var ramp := Gradient.new()
	var offsets := PackedFloat32Array()
	var colors := PackedColorArray()
	for stop: Array in RAMP:
		offsets.append(float(stop[0]))
		colors.append(stop[1])
	ramp.offsets = offsets
	ramp.colors = colors
	var texture := GradientTexture1D.new()
	texture.gradient = ramp
	texture.width = 256
	var paint := ShaderMaterial.new()
	paint.shader = load("res://game/characters/hud_map_color.gdshader")
	paint.set_shader_parameter("ramp", texture)
	# The water of the ring is its own layer, under the dyed picture, so the
	# colour ramp only ever recolours the island's own painted relief.
	_sea_layer = Node2D.new()
	_sea_layer.name = "SeaRing"
	_sea_layer.z_index = -2
	_sea_layer.draw.connect(_draw_sea)
	add_child(_sea_layer)
	_picture_layer = Node2D.new()
	_picture_layer.name = "DyePicture"
	_picture_layer.z_index = -1
	_picture_layer.material = paint
	_picture_layer.draw.connect(_draw_picture)
	add_child(_picture_layer)

func _load_picture(path: String) -> Texture2D:
	var image := Image.new()
	if image.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		push_error("The island map failed to load: " + path)
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

# The line comes from the railway once the world stands.
func _find_railway() -> void:
	_railway = player.get_parent().get_node_or_null("Railway")
	if _railway == null or _railway.get("train") == null:
		_railway = null
		return
	var s := 0.0
	while s < _railway.line.length:
		_line.append(_railway.line.at(s))
		s += 5.0
	_line.append(_line[0])

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var unit: float = player.hud_scale((get_parent() as Control).size) / 1.5
	size = Vector2.ONE * RADIUS * 2.0 * unit
	position = CENTER * unit - size * 0.5
	_tapped = minf(1.0, _tapped + delta * 2.5)
	visible = not bool(player.get("full_map_open"))
	# Drawn again only when something on it moved.
	if _railway == null:
		_find_railway()
	var in_house: bool = bool(player.get("inside_house"))
	var dots: Array = [size, _tapped, player.global_position, _forward(), _railway.train.s if _railway != null else 0.0, in_house]
	if not in_house:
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
	return is_visible_in_tree() and at.distance_to(get_global_rect().get_center()) <= size.x * 0.5 * 1.25

func _here() -> Vector2:
	if player != null and bool(player.get("inside_house")):
		var w := player.get_parent()
		if w != null and w.get("_house_pos") is Vector2:
			return w.get("_house_pos")
		return Vector2(-57.6, 25.4)
	return Vector2(player.global_position.x, player.global_position.z)

func world_to_map(point: Vector2) -> Vector2:
	return size * 0.5 + (point - _here()) * (size.x * 0.5 / SIGHT)

func _forward() -> Vector2:
	var visual := player.get_node_or_null("CharacterVisual") as Node3D
	if visual == null:
		return Vector2(0, -1)
	var dir := visual.global_transform.basis.z
	return Vector2(dir.x, dir.z).normalized()

# The round picture itself, dyed by the ramp shader, in the child behind.
func _draw_picture() -> void:
	if not is_instance_valid(player) or size.x <= 0.0:
		return
	var middle := size * 0.5
	var radius := size.x * 0.5
	var disc := PackedVector2Array()
	var uvs := PackedVector2Array()
	var north := _here().y < -88.0 # Which island's picture is under her.
	var around := _far_world if north else Rect2(-_world * 0.5, _world)
	var picture := _far_picture if north else _picture
	for i in EDGE:
		var spoke := Vector2.from_angle(TAU * i / EDGE)
		disc.append(middle + spoke * radius)
		uvs.append((_here() + spoke * SIGHT - around.position) / around.size)
	if picture != null:
		_picture_layer.draw_colored_polygon(disc, Color.WHITE, uvs, picture)

# The water under the picture: the map is an island ringed by the sea.
func _draw_sea() -> void:
	if not is_instance_valid(player) or size.x <= 0.0:
		return
	var disc := PackedVector2Array()
	for i in EDGE:
		disc.append(size * 0.5 + Vector2.from_angle(TAU * i / EDGE) * size.x * 0.5)
	_sea_layer.draw_colored_polygon(disc, SEA)

func _draw() -> void:
	if not is_instance_valid(player):
		return
	if _picture_layer != null:
		_picture_layer.queue_redraw()
	if _sea_layer != null:
		_sea_layer.queue_redraw()
	var middle := size * 0.5
	var radius := size.x * 0.5
	var unit := radius / RADIUS
	_trail(STATION_PATH, Color(0.88, 0.85, 0.74, 0.85), 4.5 * unit)
	_trail(_line, Color(0.74, 0.72, 0.66, 0.75), 2.2 * unit)
	# Both platforms; the far one is the same, turned to the west (FarIsland.gd).
	for end: Array in [[Vector2(34.4, -35.95), Vector2(45.6, -35.95)], [Vector2(-22.5, -184.4), Vector2(-22.5, -195.6)]]:
		_trail(end, Color(0.95, 0.93, 0.86, 0.9), 8.0 * unit)
	if _railway != null and player.get("ride") == null:
		var train: float = _railway.train.s
		_trail([_railway.line.at(train - 12.0), _railway.line.at(train - 4.0), _railway.line.at(train + 4.0), _railway.line.at(train + 11.0), _railway.line.at(train + 17.0)], STYLE.WHITE, 6.0 * unit)
	if _tapped < 1.0:
		draw_circle(middle, radius, Color(1, 1, 1, 0.45 * (1.0 - _tapped)))
	# Enemies she can meet, while they are alive: diamonds.
	if not bool(player.get("inside_house")):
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
	_hero(middle, [forward * 14.0, side * 9.0 - forward * 10.0, -forward * 5.0, side * -9.0 - forward * 10.0], unit)
	# A soft cream rim, the way the picture's edge is finished in the final HUD.
	draw_arc(middle, radius - 0.5 * unit, 0.0, TAU, 96, Color(0.09, 0.13, 0.14, 0.55), 5.0 * unit, true)
	draw_arc(middle, radius - 1.0 * unit, 0.0, TAU, 96, Color(0.97, 0.95, 0.88, 0.92), 2.4 * unit, true)

# A line on the ground, cut off at the ring.
func _trail(points: Variant, color: Color, width: float) -> void:
	var middle := size * 0.5
	for i in points.size() - 1:
		if absf(points[i].x - _here().x) > SIGHT + 40.0 or absf(points[i].y - _here().y) > SIGHT + 40.0:
			continue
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

# Where she stands: a soft cyan spur that reads on every colour of the map.
func _hero(at: Vector2, outline: Array, unit: float) -> void:
	draw_circle(at, 7.0 * unit, Color(0.10, 0.20, 0.22, 0.55), true, -1.0, true)
	for look: Array in [[1.5, Color(0.06, 0.12, 0.14, 0.75)], [1.0, Color(0.36, 0.88, 0.98, 1.0)]]:
		var shape := PackedVector2Array()
		for corner: Vector2 in outline:
			shape.append(at + corner * unit * float(look[0]))
		draw_colored_polygon(shape, look[1])

# A white shape with a dark rim, readable on every colour of the map.
func _mark(at: Vector2, outline: Array, unit: float) -> void:
	for look: Array in [[1.45, Color(0.05, 0.10, 0.12, 0.8)], [1.0, Color(0.97, 0.96, 0.92)]]:
		var shape := PackedVector2Array()
		for corner: Vector2 in outline:
			shape.append(at + corner * unit * float(look[0]))
		draw_colored_polygon(shape, look[1])
