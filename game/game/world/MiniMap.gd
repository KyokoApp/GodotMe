extends Control
## The ground around her in greys, north up and moving with her, in a ring on the
## HUD panel (TouchOverlay.gd draws the panel below it). A tap brings her back
## to the diamond near the house.
const CENTER := Vector2(106.0, 104.0) # Middle and radius of the ring's opening,
const RADIUS := 74.0 # in pixels of a 1920x1080 screen.
const SIGHT := 26.0 # Metres from her to the ring.
const EDGE := 64
const SEA := Color8(52, 40, 33)
# The path to the station, drawn over the picture.
const STATION_PATH: Array[Vector2] = [Vector2(40, -8.6), Vector2(40.6, -12.2), Vector2(40.2, -16.6), Vector2(39.8, -20.6), Vector2(41, -25), Vector2(43, -28.2), Vector2(43.6, -31.6)]
const STYLE := preload("res://game/characters/HudStyle.gd")

var player: Node3D
var _picture: Texture2D
var _world := Vector2.ONE # Metres shown by the picture.
var _main_world := Rect2() # Where the main island's picture lies.
var _far_picture: Texture2D
var _far_world := Rect2() # Where the far island's picture lies.
var _cliff_picture: Texture2D
var _cliff_world := Rect2() # Where the cliff island's picture lies.
var _railway: Node
var _line := PackedVector2Array()
var _tapped := 1.0
var _shown: Array = []
var _map_badge: Texture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE # Player.gd reads the touches.
	name = "MiniMap"
	add_to_group("minimap")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_picture = _load_picture("res://game/hud/island.webp")
	_far_picture = _load_picture("res://game/world/railway/map.webp")
	_cliff_picture = _load_picture("res://game/world/railway/cliff_map.webp")
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/world/island.json"))
	_world = Vector2(plan.world[0], plan.world[1])
	_main_world.size = _world
	_main_world.position = (Vector2(float(plan.at[0]), float(plan.at[1])) if plan.has("at") else Vector2.ZERO) - _world * 0.5
	var far: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/world/railway/far.json"))
	_far_world.size = Vector2(far.world[0], far.world[1])
	_far_world.position = Vector2(far.at[0], far.at[1]) - _far_world.size * 0.5
	var cliff: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/world/railway/cliff.json"))
	_cliff_world.size = Vector2(cliff.world[0], cliff.world[1])
	_cliff_world.position = Vector2(cliff.at[0], cliff.at[1]) - _cliff_world.size * 0.5
	_map_badge = _load_png("res://game/ui/icons/icon_map.png")

func _load_png(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return null
	return ImageTexture.create_from_image(img)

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

func _draw() -> void:
	if not is_instance_valid(player):
		return
	var middle := size * 0.5
	var radius := size.x * 0.5
	var unit := radius / RADIUS
	var disc := PackedVector2Array()
	var uvs := PackedVector2Array()
	# Which island's picture is under her: the containing one, else nearest.
	var rects: Array[Rect2] = [_main_world, _far_world, _cliff_world]
	var pictures: Array = [_picture, _far_picture, _cliff_picture]
	var chosen := -1
	for i in 3:
		if rects[i].has_point(_here()):
			chosen = i
			break
	if chosen < 0:
		var bd := INF
		for i in 3:
			var dc: float = rects[i].get_center().distance_to(_here())
			if dc < bd:
				bd = dc
				chosen = i
	var around: Rect2 = rects[chosen]
	var picture: Texture2D = pictures[chosen]
	for i in EDGE:
		var spoke := Vector2.from_angle(TAU * i / EDGE)
		disc.append(middle + spoke * radius)
		uvs.append((_here() + spoke * SIGHT - around.position) / around.size)
	draw_colored_polygon(disc, SEA)
	if picture != null:
		draw_colored_polygon(disc, Color.WHITE, uvs, picture)
	_trail(STATION_PATH, Color8(122, 102, 86), 5.0 * unit)
	_trail(_line, Color8(204, 186, 166), 2.5 * unit)
	# All three platforms; far is turned to the west, cliff to the south.
	for end: Array in [[Vector2(34.4, -35.95), Vector2(45.6, -35.95)], [Vector2(159.9, -432.0), Vector2(159.9, -420.8)], [Vector2(-62.0, -747.5), Vector2(-50.8, -747.5)]]:
		_trail(end, Color8(224, 206, 188), 9.0 * unit)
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
	_mark(middle, [forward * 14.0, side * 9.0 - forward * 10.0, -forward * 5.0, side * -9.0 - forward * 10.0], unit)
	draw_arc(middle, radius + 1.0 * unit, 0.0, TAU, 72, STYLE.BLACK, 6.0 * unit, true)
	draw_arc(middle, radius + 1.0 * unit, 0.0, TAU, 72, Color(STYLE.WHITE, 0.9), 2.5 * unit, true)
	# Subtle calm map emblem cue on the rim showing the minimap opens the full map.
	if _map_badge != null:
		var badge_r: float = 18.0 * unit
		var badge_pos: Vector2 = middle + Vector2.from_angle(PI * 0.24) * (radius + 1.0 * unit)
		draw_texture_rect(_map_badge, Rect2(badge_pos - Vector2.ONE * badge_r, Vector2.ONE * badge_r * 2.0), false)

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

# A white shape with a black rim, readable on every grey of the ground.
func _mark(at: Vector2, outline: Array, unit: float) -> void:
	for look: Array in [[1.45, STYLE.BLACK], [1.0, STYLE.WHITE]]:
		var shape := PackedVector2Array()
		for corner: Vector2 in outline:
			shape.append(at + corner * unit * float(look[0]))
		draw_colored_polygon(shape, look[1])
