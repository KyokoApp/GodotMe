extends Node3D
## The train on the loop (Railway.gd): it waits at a platform with open doors.
## Zhao must board/enter the train first; only while inside the carriage are the
## "Jalan" (drive/run) and "Duduk" (sit) actions offered. No drive button from outside.

const SOUND_DIR := "res://game/world/railway/sound/"
const RAIL := 0.435 # Top of the rails above the ground (added to lowered track_y_at(s)).
const WHEELS_APART := {"Loco": 1.7, "Tender": 1.7, "Coach": 1.75} # Half the distance of the points held to the line.
const AHEAD := {"Loco": 10.8, "Tender": 5.4, "Coach": 0.0, "Coach2": -5.4} # Middle of each from the first wagon's.
const NOSE := 13.0 # The front of the engine from there,
const TAIL := 40.0 # and the length of the water behind it that is stirred up.
const DOOR_SHUT := 0.31 # Middle of a leaf from the middle of the doorway, shut
const DOOR_WIDE := 1.10 # and slid open.
const LEAF_X := 0.93
# The red and white city electric train of the asset pack: one cab, one car with
# the pantograph, and the carriages. They are authored in metres from the rail bed
# and about 1.5 m tall, so they are enlarged to the size of the platform.
const CAR_DIR := "res://game/world/railway/train/"
const CAR_MODEL := {"Loco": "train-electric-city-a", "Tender": "train-electric-city-b", "Coach": "train-electric-city-c"}
const CAR_SCALE := 1.8
const CAR_HALF := 2.43 # Half the length of a carriage, in metres.
const CAR_WIDE := 0.99 # Half its width.
# Metres a second, and seconds to reach that and to stop from it. The way home
# around the island is longer and a little faster.
const OUT := {"speed": 9.0, "start": 10.0, "stop": 9.0}
const HOME := {"speed": 12.5, "start": 12.0, "stop": 10.0}
const FETCH := 120.0 # Metres before the platform where an empty train appears.
const UNSEEN := 105.0 # Metres from her at which it may leave one place for another.
const SHUTTING := 3.3 # Doors, then the whistle or bell,
const CALL := 1.9 # then the wheels.
const OPENING := 2.5
const REACH := 2.7 # Metres from the door at which she can board.

# Carriage interior, built in Godot around the imported shell: cream walls, brown
# floor, long dark green benches, hanging handles, and big windows onto the sea.
const COACH_FLOOR_Y := 0.66
const COACH_BENCH_Y := 1.08
const COACH_WIDE := 0.86 # Half the width of the room inside the walls.
const STANDING_SPOT := Vector3(0.02, COACH_FLOOR_Y, 0.62)
const SEATED_SPOT := Vector3(-0.46, COACH_FLOOR_Y, 0.60)
const EYE_STANDING := Vector3(0.44, 1.90, 1.72)
const EYE_SEATED := Vector3(0.16, 1.72, 1.62)
const WINDOW_LOW := 1.42
const WINDOW_HIGH := 2.14

enum {OPEN, SHUT, CALLING, RUNNING, ARRIVED}

var state := OPEN
var s := 0.0 # Metres along the line of the first wagon's middle.
var speed := 0.0
var rider: Node3D
var seated := false # True only when Zhao chooses "Duduk" inside the train.
var at_far := false # The platform it stands at, or heads for while running.
var eye: Camera3D
var door := 1.0 # 1 is open.
var ride_time := 0.0 # Seconds of the last run, for tests.
var _world: Node3D
var _line: RefCounted
var _railway: Node3D
var _clock := 0.0
var _run := {}
var _cars := {}
var _wheels: Array[Array] = [] # Node, radius, its own scaled basis.
var _leaves: Array[Array] = [] # Node, side, direction it slides.
var _look := Vector2.ZERO
var _eye_base := EYE_STANDING
var _curtain: ColorRect
var _busy := false # The screen is dark for a moment.
var _wake: MeshInstance3D
var _ribbon := ImmediateMesh.new()
var _sounds := {}
var _paint: StandardMaterial3D

func build(world: Node3D, line: RefCounted, _model: Node3D, railway: Node3D = null) -> void:
	name = "Train"
	_world = world
	_line = line
	_railway = railway
	_paint = _car_paint(world)
	for car: String in AHEAD:
		var kind := car.trim_suffix("2")
		var node := Node3D.new()
		node.name = car
		add_child(node)
		_cars[car] = node
		_car_into(node, kind)
		if kind == "Coach":
			_build_interior(node)
	eye = Camera3D.new()
	eye.name = "WindowSeat"
	eye.near = 0.05
	eye.far = 460.0
	eye.fov = 62.0
	eye.position = EYE_STANDING
	(_cars.Coach as Node3D).add_child(eye)
	_build_wake(world)
	_build_curtain()
	for file: String in ["rails", "wind", "brakes", "whistle", "bell", "door_open", "door_close"]:
		var bytes := FileAccess.get_file_as_bytes(SOUND_DIR + file + ".ogg")
		if bytes.is_empty():
			push_error("Missing train sound: " + file)
			continue
		var player := AudioStreamPlayer.new()
		player.name = "Sound_" + file
		player.stream = AudioStreamOggVorbis.load_from_buffer(bytes)
		(player.stream as AudioStreamOggVorbis).loop = file in ["rails", "wind"]
		add_child(player)
		_sounds[file] = player
	_place()

# The pack's livery is a painted palette: one nearest-filtered map for the lot.
func _car_paint(world: Node3D) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(1, 1, 1)
	paint.roughness = 0.72
	paint.metallic_specular = 0.35
	var image := Image.new()
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(CAR_DIR + "Textures/colormap.png")) == OK:
		image.generate_mipmaps()
		var texture := ImageTexture.create_from_image(image)
		texture.set_meta("filter", true)
		paint.albedo_texture = texture
		paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	paint.resource_name = "colormap"
	world.set_meta("car_paint", paint)
	return paint

# One carriage of the pack, laid out along the line from its own middle.
func _car_into(node: Node3D, kind: String) -> void:
	var source := _load_car(CAR_MODEL[kind])
	if source == null:
		return
	_car_tree(node, source, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * CAR_SCALE), Vector3.ZERO))
	source.free()

# The carriage, its bogies and the pantograph of the middle car, all in one walk.
func _car_tree(node: Node3D, source: Node3D, at: Transform3D) -> void:
	var here := at * source.transform
	if source is MeshInstance3D:
		_put(node, source as MeshInstance3D, here)
	for child in source.get_children():
		if child is Node3D:
			_car_tree(node, child as Node3D, here)

func _load_car(name: String) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var bytes := FileAccess.get_file_as_bytes(CAR_DIR + name + ".glb")
	if bytes.is_empty():
		push_error("Missing train model: " + name)
		return null
	if document.append_from_buffer(_untextured(bytes), CAR_DIR, state) != OK:
		push_error("Train model failed to read: " + name)
		return null
	return document.generate_scene(state) as Node3D

# The pack's livery is one palette PNG, and _car_paint lays it over every surface
# by hand. The copy named inside the model file is dropped here instead, so the
# engine never creates a second texture and nothing is left behind at exit.
func _untextured(bytes: PackedByteArray) -> PackedByteArray:
	if bytes.size() < 20:
		return bytes
	var chunks: Array[Array] = []
	var at := 12
	while at + 8 <= bytes.size():
		var size := bytes.decode_u32(at)
		if size < 0 or at + 8 + size > bytes.size():
			return bytes
		chunks.append([bytes.slice(at + 4, at + 8), bytes.slice(at + 8, at + 8 + size)])
		at += 8 + size
	if chunks.is_empty() or chunks[0][0].get_string_from_ascii() != "JSON":
		return bytes
	var parsed: Variant = JSON.parse_string(chunks[0][1].get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return bytes
	var gltf: Dictionary = parsed
	for key in ["images", "textures", "samplers", "extensionsUsed", "extensionsRequired"]:
		gltf.erase(key)
	for material: Dictionary in gltf.get("materials", []):
		var pbr: Dictionary = material.get("pbrMetallicRoughness", {})
		pbr.erase("baseColorTexture")
	var text := JSON.stringify(gltf).to_utf8_buffer()
	var padding := (4 - text.size() % 4) % 4
	if padding > 0:
		var before := text.size()
		text.resize(before + padding)
		for i in padding:
			text[before + i] = 0x20
	chunks[0][1] = text
	var total := 12
	for chunk in chunks:
		total += 8 + (chunk[1] as PackedByteArray).size()
	var out := PackedByteArray()
	out.resize(total)
	out.encode_u32(0, 0x46546C67) # "glTF"
	out.encode_u32(4, 2)
	out.encode_u32(8, total)
	var write := 12
	for chunk in chunks:
		var body: PackedByteArray = chunk[1]
		out.encode_u32(write, body.size())
		out[write + 4] = chunk[0][0]
		out[write + 5] = chunk[0][1]
		out[write + 6] = chunk[0][2]
		out[write + 7] = chunk[0][3]
		for i in body.size():
			out[write + 8 + i] = body[i]
		write += 8 + body.size()
	return out

func _put(parent: Node3D, part: MeshInstance3D, at: Transform3D) -> void:
	if part == null or part.mesh == null:
		return
	var copy := MeshInstance3D.new()
	copy.name = part.name
	var body := not String(part.name).to_lower().contains("wheel")
	copy.mesh = part.mesh
	copy.transform = at
	for i in copy.mesh.get_surface_count():
		copy.mesh.surface_set_material(i, _paint)
	copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if body else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not body:
		copy.visibility_range_end = 90.0
	parent.add_child(copy)
	if not body:
		_wheels.append([copy, maxf(0.1, _wheel_radius(part) * CAR_SCALE), at.basis])

# The pack models both its bogies flat on the ground: the radius is the height of
# the wheel mesh above its own base.
func _wheel_radius(part: MeshInstance3D) -> float:
	var box: AABB = part.mesh.get_aabb()
	return maxf(0.08, box.size.y * 0.5)

# ------------------------------------------------------------- inside the coach --
## The imported shell is the outside of the train; the room she rides in is built
## here: cream panels, a brown floor, long dark green benches under big windows
## with rounded corners, handles hanging from the rails overhead, and doors that
## slide into the walls. The sea shows through the windows.
func _build_interior(coach: Node3D) -> void:
	var cream := _flat(Color(0.925, 0.895, 0.812), 0.86)
	var wall := _flat(Color(0.878, 0.845, 0.760), 0.9)
	var green := _flat(Color(0.132, 0.302, 0.224), 0.58)
	var green_dark := _flat(Color(0.098, 0.235, 0.175), 0.6)
	var wood := _flat(Color(0.372, 0.252, 0.176), 0.72)
	var metal := _flat(Color(0.784, 0.800, 0.806), 0.34)
	var dark := _flat(Color(0.196, 0.204, 0.212), 0.8)
	var red := _flat(Color(0.694, 0.145, 0.156), 0.6)
	var light := _flat(Color(0.980, 0.965, 0.905), 0.5)
	light.emission_enabled = true
	light.emission = Color(1.0, 0.955, 0.850)
	light.emission_energy_multiplier = 1.35
	var glass := _glass()
	var room := Node3D.new()
	room.name = "Interior"
	coach.add_child(room)
	# A floor of brown boards and a cream ceiling.
	_box(room, Vector3(COACH_WIDE * 2.0 + 0.10, 0.06, CAR_HALF * 2.0), Vector3(0, COACH_FLOOR_Y - 0.03, 0), wood)
	_box(room, Vector3(COACH_WIDE * 2.0 + 0.10, 0.06, CAR_HALF * 2.0), Vector3(0, 2.47, 0), cream)
	for side: float in [-1.0, 1.0]:
		_wall_side(room, side, cream, wall, glass, red)
		_bench_row(room, side, green, green_dark, metal)
	# The ends, with the gangway door painted on them.
	for end: float in [-1.0, 1.0]:
		_box(room, Vector3(COACH_WIDE * 2.0 + 0.10, 1.84, 0.06), Vector3(0, COACH_FLOOR_Y + 0.92, end * CAR_HALF), cream)
		_box(room, Vector3(0.74, 1.66, 0.04), Vector3(0, COACH_FLOOR_Y + 0.83, end * (CAR_HALF - 0.02)), wall)
		_box(room, Vector3(0.30, 0.50, 0.03), Vector3(0, COACH_FLOOR_Y + 1.28, end * (CAR_HALF - 0.04)), dark)
	# Handles: a rail down each side of the aisle, with a ring hung under it.
	for side: float in [-0.34, 0.34]:
		_rod(room, Vector3(side, 2.28, 0), 4.30, metal)
		var z := -2.0
		while z <= 2.01:
			_box(room, Vector3(0.022, 0.16, 0.022), Vector3(side, 2.19, z), metal)
			var ring := MeshInstance3D.new()
			var torus := TorusMesh.new()
			torus.inner_radius = 0.038
			torus.outer_radius = 0.058
			torus.rings = 10
			torus.ring_segments = 8
			ring.mesh = torus
			ring.material_override = metal
			ring.position = Vector3(side, 2.10, z)
			ring.rotation = Vector3(0, 0, 0)
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			room.add_child(ring)
			z += 0.62
	# Strip lights along the ceiling, and a soft light so the room is never black.
	for side: float in [-0.36, 0.36]:
		_box(room, Vector3(0.16, 0.02, 3.9), Vector3(side, 2.43, 0), light)
	var lamp := OmniLight3D.new()
	lamp.name = "CabinLight"
	lamp.position = Vector3(0, 2.26, 0)
	lamp.light_color = Color(1.0, 0.945, 0.850)
	lamp.light_energy = 1.15
	lamp.omni_range = 5.2
	lamp.shadow_enabled = false
	room.add_child(lamp)
	# The two leaves of the platform door on each side.
	for side: float in [-1.0, 1.0]:
		for way: float in [-1.0, 1.0]:
			var leaf := Node3D.new()
			leaf.name = "Leaf%d%d" % [int(side > 0.0), int(way > 0.0)]
			coach.add_child(leaf)
			_box(leaf, Vector3(0.05, 1.50, 0.62), Vector3(0, COACH_FLOOR_Y + 0.75, 0), wall)
			_box(leaf, Vector3(0.09, 0.44, 0.62), Vector3(0, COACH_FLOOR_Y + 0.24, 0), red)
			_box(leaf, Vector3(0.03, 0.52, 0.34), Vector3(0, COACH_FLOOR_Y + 1.10, 0), glass)
			_box(leaf, Vector3(0.06, 0.06, 0.06), Vector3(side * 0.02, COACH_FLOOR_Y + 0.96, way * -0.22), metal)
			_leaves.append([leaf, side, way])

# One side of the room: the panel under the windows, the panel over them, the
# pillars between them and the rounded corners of each opening.
func _wall_side(room: Node3D, side: float, cream: Material, wall: Material, glass: Material, red: Material) -> void:
	var at := side * (COACH_WIDE + 0.03)
	var door := 0.74 # Half the width of the doorway, in the middle of the car.
	var slots: Array[Vector2] = [Vector2(-CAR_HALF + 0.06, -door), Vector2(door, CAR_HALF - 0.06)]
	# The band of wall below the windows, and its red waist stripe.
	for slot: Vector2 in slots:
		var span := slot.y - slot.x
		_box(room, Vector3(0.06, WINDOW_LOW - COACH_FLOOR_Y, span), Vector3(at, (WINDOW_LOW + COACH_FLOOR_Y) * 0.5, (slot.x + slot.y) * 0.5), wall)
		_box(room, Vector3(0.075, 0.09, span), Vector3(at, COACH_FLOOR_Y + 0.52, (slot.x + slot.y) * 0.5), red)
	# The lintel over the doorway and the band over the windows.
	_box(room, Vector3(0.06, 2.47 - 2.10, door * 2.0), Vector3(at, (2.47 + 2.10) * 0.5, 0), wall)
	_box(room, Vector3(0.06, 2.47 - WINDOW_HIGH, CAR_HALF * 2.0), Vector3(at, (2.47 + WINDOW_HIGH) * 0.5, 0), cream)
	# Big windows with rounded corners: the opening is the gap left between them.
	for slot: Vector2 in slots:
		var low := slot.x + 0.10
		var high := slot.y - 0.10
		var middle := (low + high) * 0.5
		var wide := high - low
		_box(room, Vector3(0.055, WINDOW_LOW - COACH_FLOOR_Y + 0.16, 0.10), Vector3(at, (WINDOW_LOW + COACH_FLOOR_Y) * 0.5 + 0.08, low - 0.05), cream)
		_box(room, Vector3(0.055, WINDOW_LOW - COACH_FLOOR_Y + 0.16, 0.10), Vector3(at, (WINDOW_LOW + COACH_FLOOR_Y) * 0.5 + 0.08, high + 0.05), cream)
		# The sill under the window and the header over it.
		_box(room, Vector3(0.10, 0.07, wide + 0.24), Vector3(at, WINDOW_LOW - 0.03, middle), cream)
		_box(room, Vector3(0.10, 0.07, wide + 0.24), Vector3(at, WINDOW_HIGH + 0.03, middle), cream)
		# Rounded corners: the opening is drawn in at its four corners, so the
		# glass meets the cream a little gently instead of a sharp right angle.
		for corner: Vector2 in [Vector2(low, WINDOW_LOW), Vector2(low, WINDOW_HIGH), Vector2(high, WINDOW_LOW), Vector2(high, WINDOW_HIGH)]:
			var down := 0.06 if corner.y < 1.6 else -0.06
			var along := 0.06 if corner.x < 0.0 else -0.06
			_box(room, Vector3(0.082, 0.20, 0.20), Vector3(at, corner.y + down, corner.x + along), cream)
		# A slim vertical post in the middle of the glass, like the real cars have.
		_box(room, Vector3(0.04, WINDOW_HIGH - WINDOW_LOW, 0.045), Vector3(at, (WINDOW_LOW + WINDOW_HIGH) * 0.5, middle), cream)

# A long bench on one side, split so it never stands in front of a door.
func _bench_row(room: Node3D, side: float, green: Material, green_dark: Material, metal: Material) -> void:
	for slot: Vector2 in [Vector2(-CAR_HALF + 0.10, -0.80), Vector2(0.80, CAR_HALF - 0.10)]:
		var span := slot.y - slot.x
		var middle := (slot.x + slot.y) * 0.5
		_box(room, Vector3(0.46, 0.08, span), Vector3(side * 0.62, COACH_BENCH_Y - 0.04, middle), green)
		var back := _box(room, Vector3(0.09, 0.34, span), Vector3(side * 0.83, COACH_BENCH_Y + 0.20, middle), green_dark)
		back.rotation = Vector3(0, 0, deg_to_rad(-7.0) * side)
		# The frame under the seat, so it reads as a bench and not a slab.
		for end: float in [slot.x + 0.16, slot.y - 0.16]:
			_box(room, Vector3(0.40, 0.34, 0.06), Vector3(side * 0.62, COACH_FLOOR_Y + 0.17, end), metal)

func _flat(colour: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	material.metallic_specular = 0.3
	return material

func _glass() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.72, 0.84, 0.90, 0.30)
	material.roughness = 0.06
	material.metallic_specular = 0.7
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

func _box(parent: Node3D, size: Vector3, centre: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = centre
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _rod(parent: Node3D, at: Vector3, length: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.018
	mesh.bottom_radius = 0.018
	mesh.height = length
	mesh.radial_segments = 8
	mesh.rings = 0
	mesh.material = material
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.rotation = Vector3(deg_to_rad(90.0), 0, 0)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)

# ------------------------------------------------------------------- the ride --
## What she can do here now: [label, what to call], for the HUD.
## Outside the train: ONLY "Masuk Kereta" (never "Jalan" or "Duduk").
## Inside the train (stopped & open): "Jalan", "Duduk" / "Berdiri", and "Turun".
func offers() -> Array:
	if _busy or not is_instance_valid(_world.player):
		return []
	if rider != null:
		if state != OPEN:
			return []
		var sit_label := "Berdiri" if seated else "Duduk"
		return [["Jalan", drive_train], [sit_label, toggle_sit], ["Turun", get_off]]
	if state != OPEN:
		return []
	var player: Node3D = _world.player
	if not player.call("can_ride") or player.global_position.y < 0.4 or player.global_position.distance_to(platform_spot()) > REACH:
		return []
	return [["Masuk Kereta", board]]

## Where she stands on the platform in front of the open door.
func platform_spot() -> Vector3:
	var track_y: float = float(_railway.track_y_at(stop_at(at_far))) if _railway != null else 0.0
	var spot: Vector3 = _line.frame(stop_at(at_far), track_y) * Vector3(_side() * 2.15, 0.66, 0.0)
	spot.y = maxf(spot.y, 0.64)
	return spot

func stop_at(far: bool) -> float:
	return _line.far_stop if far else 0.0

## Zhao enters the train FIRST (standing inside the carriage, doors stay open,
## train does NOT auto-sit or auto-drive).
func board() -> void:
	if rider != null or _busy or state != OPEN or not is_instance_valid(_world.player):
		return
	var player: Node3D = _world.player
	if not player.call("can_ride"):
		return
	_behind_curtain(func() -> void:
		if not is_instance_valid(player) or not player.call("can_ride") or state != OPEN:
			return
		rider = player
		seated = false
		_look = Vector2.ZERO
		player.call("enter_train", self)
		_mount_rider_visual(false)
		_update_interior_camera(1.0)
		_aim()
		eye.make_current()
		_carry()
		# Doors stay OPEN and train remains calmly parked until she chooses "Jalan".
	)

func _mount_rider_visual(as_seated: bool) -> void:
	if not is_instance_valid(rider):
		return
	var coach := _cars.Coach as Node3D
	var vis: Node3D = rider.get("_visual")
	if vis == null:
		return
	if vis.get_parent() != coach:
		vis.reparent(coach, false)
	vis.visible = true
	vis.rotation = Vector3.ZERO
	var zhao: Node3D = rider.get("_zhao")
	if zhao != null:
		zhao.set("exploring", true)
		zhao.call("set_pose_mode", "sit" if as_seated else "none")
	if as_seated:
		var sit_hip := 0.44
		if zhao != null and zhao.has_method("sitting_hip_above_origin"):
			sit_hip = float(zhao.call("sitting_hip_above_origin"))
		# Place Zhao's hips cleanly onto the wooden bench cushion (Y = COACH_BENCH_Y = 1.04)
		vis.position = Vector3(SEATED_SPOT.x, COACH_BENCH_Y - sit_hip, SEATED_SPOT.z)
		vis.rotation.y = PI * 0.5 - 0.18
	else:
		vis.position = STANDING_SPOT
		vis.rotation.y = PI - 0.42
	if zhao != null:
		zhao.visible = true

## Called ONLY from inside the train: toggles between "Duduk" (seated on bench) and "Berdiri".
func toggle_sit() -> void:
	if rider == null or state != OPEN:
		return
	if seated:
		stand_up()
	else:
		sit_down()

func sit_down() -> void:
	if rider == null or state != OPEN:
		return
	seated = true
	_look = Vector2.ZERO
	_mount_rider_visual(true)
	_update_interior_camera(1.0)
	_aim()

func stand_up() -> void:
	if rider == null or state != OPEN:
		return
	seated = false
	_look = Vector2.ZERO
	_mount_rider_visual(false)
	_update_interior_camera(1.0)
	_aim()

## Called ONLY from inside the train ("Jalan"): seats Zhao comfortably if needed, closes doors, and runs the train.
func drive_train() -> void:
	if rider == null or state != OPEN:
		return
	if not seated:
		sit_down()
	_shut_doors()

## Legacy alias kept clean for any caller; only operates when rider is already inside.
func ride_on() -> void:
	drive_train()

func get_off() -> void:
	if rider == null or state != OPEN or _busy:
		return
	_behind_curtain(func() -> void:
		if rider != null:
			let_go(platform_spot()))

## She leaves the wagon, at this place; also when the full map teleports her.
func let_go(at: Vector3) -> void:
	var player := rider
	rider = null
	seated = false
	_busy = false
	if _curtain != null:
		_curtain.visible = false
		_curtain.color.a = 0.0
	if is_instance_valid(player):
		var vis: Node3D = player.get("_visual")
		if vis != null:
			var zhao: Node3D = player.get("_zhao")
			if zhao != null:
				zhao.call("set_pose_mode", "none")
			if vis.get_parent() != player:
				vis.reparent(player, false)
			vis.position = Vector3.ZERO
			vis.rotation = Vector3(0.0, PI, 0.0)
			vis.visible = true
		var track_y_here: float = float(_railway.track_y_at(s)) if _railway != null else 0.0
		var out: Vector3 = _line.frame(s, track_y_here).basis.x * _side()
		player.call("leave_train", at, atan2(-out.x, -out.z))

func look(moved: Vector2) -> void:
	_look.x = wrapf(_look.x - moved.x * 0.004, -PI, PI)
	_look.y = clampf(_look.y - moved.y * 0.003, -0.52, 0.42)
	_aim()

func _update_interior_camera(blend: float) -> void:
	var target_eye := EYE_SEATED if seated else EYE_STANDING
	_eye_base = _eye_base.lerp(target_eye, blend)
	eye.position = _eye_base

func _aim() -> void:
	var target := _look_target()
	var base_dir := (target - _eye_base).normalized()
	var yaw0 := atan2(-base_dir.x, -base_dir.z)
	var pitch0 := asin(clampf(base_dir.y, -0.95, 0.95))
	eye.rotation = Vector3(clampf(pitch0 + _look.y, -0.55, 0.45), yaw0 + _look.x, 0.0)

# She looks out of the windows on the side away from the platform: the sea.
func _look_target() -> Vector3:
	var across := -_side() * COACH_WIDE
	return Vector3(across, 1.18 if seated else 1.26, SEATED_SPOT.z if seated else STANDING_SPOT.z)

# The platform is on the left at the first island and on the right at the far one.
func _side() -> float:
	return 1.0 if at_far else -1.0

func _shut_doors() -> void:
	state = SHUT
	_clock = 0.0
	_play("door_close", 7.0, 2.35) # Its thud comes as the leaves meet.

func _start_run(from: float, to: float, plan: Dictionary, already := false) -> void:
	var start: float = 0.0 if already else plan.start
	var middle: float = to - from - plan.speed * (start + plan.stop) * 0.5
	_run = {"from": from, "to": to, "speed": plan.speed, "start": start, "stop": plan.stop, "cruise": middle / plan.speed}
	ride_time = start + plan.stop + middle / plan.speed
	state = RUNNING
	_clock = 0.0

# Speed swells and fades along a smooth curve, so the place is known exactly at
# every moment and the wagon's door stops at the platform's gate.
func _follow_plan() -> void:
	var v: float = _run.speed
	var left := ride_time - _clock
	if left <= 0.0:
		s = _run.to
		speed = 0.0
	elif left < _run.stop:
		var r: float = left / _run.stop
		s = _run.to - v * _run.stop * (r * r * r - 0.5 * r * r * r * r)
		speed = v * smoothstep(0.0, 1.0, r)
	elif _clock < _run.start:
		var u: float = _clock / _run.start
		s = _run.from + v * _run.start * (u * u * u - 0.5 * u * u * u * u)
		speed = v * smoothstep(0.0, 1.0, u)
	else:
		s = _run.from + v * (_run.start * 0.5 + _clock - _run.start)
		speed = v

func _process(delta: float) -> void:
	if _line == null:
		return
	_clock += delta
	match state:
		SHUT:
			door = 1.0 - smoothstep(0.35, 2.75, _clock)
			if _clock >= SHUTTING:
				state = CALLING
				_clock = 0.0
				if at_far: # One of the two, never both.
					_play("bell", 1.0)
				else:
					_play("whistle", -7.0)
		CALLING:
			if _clock >= CALL:
				if at_far:
					_start_run(_line.far_stop, _line.length, HOME)
				else:
					_start_run(0.0, _line.far_stop, OUT)
				at_far = not at_far
		RUNNING:
			var braking: bool = ride_time - _clock < float(_run.stop) - 0.8
			_follow_plan()
			if braking and not _run.has("braked"):
				_run["braked"] = true
				_play("brakes", -9.0)
			if speed <= 0.0:
				if not at_far:
					s = 0.0
				state = ARRIVED
				_clock = 0.0
				_play("door_open", 3.0, 0.35)
		ARRIVED:
			door = smoothstep(0.55, 2.1, _clock)
			if _clock >= OPENING:
				state = OPEN
	if rider != null:
		_update_interior_camera(minf(1.0, delta * 4.0))
		_aim()
	_fetch()
	_place()
	_carry()
	_sound(delta)

# The empty train never strands her: out of her sight it changes places and rolls
# in at the island she is on.
func _fetch() -> void:
	var player: Node3D = _world.player
	if rider != null or _busy or not is_instance_valid(player):
		return
	var on_far: bool = _world.FarIsland.holds(Vector2(player.global_position.x, player.global_position.z))
	var away: Vector2 = _line.at(s) - Vector2(player.global_position.x, player.global_position.z)
	if on_far == at_far or away.length() < UNSEEN:
		return
	var plan := OUT if on_far else HOME
	var goal: float = _line.far_stop if on_far else _line.length
	at_far = on_far
	door = 0.0
	_start_run(goal - FETCH, goal, plan, true)

func _place() -> void:
	var beat: float = s * TAU / 6.8
	var lively := clampf(speed / 9.0, 0.0, 1.0)
	for car: String in _cars:
		var middle: float = s + AHEAD[car]
		var apart: float = WHEELS_APART[car.trim_suffix("2")]
		var front: Vector2 = _line.at(middle + apart)
		var back: Vector2 = _line.at(middle - apart)
		var way := (front - back).normalized()
		var sway: float = sin(beat * 0.5 + AHEAD[car]) * 0.0055 * lively
		var bob: float = RAIL + absf(sin(beat * 0.5 + AHEAD[car])) * 0.006 * lively
		var track_y: float = float(_railway.track_y_at(middle)) if _railway != null else 0.0
		var pitch := 0.0
		if _railway != null:
			var t_xf: Transform3D = _railway.track_transform_at(middle, 0.0)
			pitch = asin(clampf(t_xf.basis.z.y, -0.35, 0.35))
		var basis := Basis.looking_at(Vector3(way.x, 0.0, way.y)) * Basis(Vector3.RIGHT, -pitch) * Basis(Vector3.BACK, sway)
		var node: Node3D = _cars[car]
		node.transform = Transform3D(basis, Vector3((front.x + back.x) * 0.5, track_y + bob, (front.y + back.y) * 0.5))
	for wheel in _wheels:
		var turn: Transform3D = (wheel[0] as Node3D).transform
		turn.basis = Basis(Vector3.RIGHT, -fmod(s / float(wheel[1]), TAU)) * (wheel[2] as Basis)
		(wheel[0] as Node3D).transform = turn
	for leaf in _leaves:
		var open := door if leaf[1] == _side() else 0.0
		(leaf[0] as Node3D).position = Vector3(float(leaf[1]) * LEAF_X, 0.0, float(leaf[2]) * lerpf(DOOR_SHUT, DOOR_WIDE, open))
	_stir()

# She is inside the coach: keep her logical world position synced to the carriage.
func _carry() -> void:
	if rider == null:
		return
	if not is_instance_valid(rider):
		rider = null
		seated = false
		return
	rider.global_position = (_cars.Coach as Node3D).global_transform * STANDING_SPOT
	rider.set("velocity", Vector3.ZERO)

# -------------------------------------------------------------- what surrounds it --
func _build_wake(world: Node3D) -> void:
	var foam := ShaderMaterial.new()
	foam.shader = load("res://game/world/train_wake.gdshader")
	foam.set_shader_parameter("noise_tex", world.WorldArtwork.tex(world.TEX_DIR + "noise.png"))
	foam.render_priority = 1
	_wake = MeshInstance3D.new()
	_wake.name = "Wake"
	_wake.mesh = _ribbon
	_wake.material_override = foam
	_wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wake.custom_aabb = AABB(Vector3(-60, -2, -60), Vector3(120, 4, 120))
	add_child(_wake)

# The ribbon of stirred water, laid along the line from the nose backwards.
func _stir() -> void:
	_ribbon.clear_surfaces()
	var strength := smoothstep(0.6, 6.5, speed)
	_wake.visible = strength > 0.0
	if not _wake.visible:
		return
	var middle: Vector2 = _line.at(s)
	_wake.position = Vector3(middle.x, _world.SEA_LEVEL + 0.035, middle.y)
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var steps := 26
	for i in steps + 1:
		var behind := -1.5 + (TAIL + 1.5) * i / steps
		var along: float = s + NOSE - behind
		var p: Vector2 = _line.at(along)
		var way: Vector2 = _line.ahead(along)
		var across := Vector2(-way.y, way.x)
		var open: float = smoothstep(0.5, 5.0, float(_world.shore_distance(p)))
		for side: float in [-10.0, 10.0]:
			var q := p + across * side - middle
			_ribbon.surface_set_color(Color(strength * open, 0, 0))
			_ribbon.surface_set_normal(Vector3.UP)
			_ribbon.surface_set_uv(Vector2(side, behind))
			_ribbon.surface_add_vertex(Vector3(q.x, 0.0, q.y))
	_ribbon.surface_end()

func _build_curtain() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	_curtain = ColorRect.new()
	_curtain.name = "Curtain"
	_curtain.color = Color(0.06, 0.09, 0.08, 0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain.visible = false
	layer.add_child(_curtain)

func _behind_curtain(change: Callable) -> void:
	if _busy:
		return
	_busy = true
	_curtain.visible = true
	var fade := create_tween()
	fade.tween_property(_curtain, "color:a", 1.0, 0.07)
	fade.tween_callback(change)
	fade.tween_interval(0.03)
	fade.tween_property(_curtain, "color:a", 0.0, 0.11)
	fade.tween_callback(func() -> void:
		_curtain.visible = false
		_busy = false)

# ------------------------------------------------------------------------ sound --
# From outside it fades with distance; inside it is all around her.
func _nearness() -> float:
	var camera := get_viewport().get_camera_3d()
	if rider != null or camera == null:
		return 1.0
	var away: float = camera.global_position.distance_to((_cars.Coach as Node3D).global_position)
	return clampf(1.0 / (1.0 + pow(away / 16.0, 2.0)), 0.0, 1.0) * (1.0 - smoothstep(70.0, 110.0, away))

func _play(sound: String, loud: float, from := 0.0) -> void:
	var player: AudioStreamPlayer = _sounds.get(sound)
	if player == null:
		return
	player.set_meta("loud", loud)
	player.volume_db = loud + linear_to_db(maxf(_nearness(), 0.0001))
	player.play(from)

func _sound(_delta: float) -> void:
	var near := _nearness()
	var share := clampf(speed / OUT.speed, 0.0, 1.0)
	var brakes: AudioStreamPlayer = _sounds.get("brakes")
	for sound: String in _sounds:
		var player: AudioStreamPlayer = _sounds[sound]
		if sound == "rails" or sound == "wind":
			var on := share > 0.015 and near > 0.001
			if on and not player.playing:
				player.play(randf() * 8.0)
			elif not on and player.playing:
				player.stop()
			if sound == "rails":
				# The rhythm quickens with the wheels; under the brakes it steps back.
				player.pitch_scale = lerpf(0.58, 1.04, share) * lerpf(1.0, 1.06, clampf(speed / OUT.speed - 1.0, 0.0, 1.0))
				var loud := 5.0 - (3.0 if brakes != null and brakes.playing else 0.0)
				player.volume_db = loud + linear_to_db(maxf(pow(share, 0.7) * near, 0.0001))
			else:
				player.volume_db = -3.0 + linear_to_db(maxf(share * share * near, 0.0001))
		elif player.playing:
			var fade := 1.0
			if sound == "brakes": # It ends with the wheels.
				fade = smoothstep(0.0, 0.10, share) if state == RUNNING else 0.0
			player.volume_db = float(player.get_meta("loud", 0.0)) + linear_to_db(maxf(fade * near, 0.0001))
			if sound == "brakes" and fade <= 0.0:
				player.stop()
