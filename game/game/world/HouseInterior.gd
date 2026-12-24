extends Node3D
class_name HouseInterior
## Calm, simple cottage interior with a wooden bed where Zhao can rest and wake.
## Built lazily when entering the house and cleanly toggled with the outdoor world.

const ROOM_HALF_X := 4.4
const ROOM_HALF_Z := 3.7
const ROOM_HEIGHT := 3.25

const DOOR_SPAWN := Vector3(1.35, 0.0, 1.55)
const DOOR_EXIT := Vector2(1.45, 2.65)
const DOOR_REACH := 1.95

const BED_CENTER := Vector3(-2.35, 0.0, -1.65)
const BED_MATTRESS_Y := 0.63
const BED_STAND_POS := Vector3(-1.05, 0.0, -1.45)
const BED_WAKE_POS := Vector3(-0.95, 0.0, -1.35)
const BED_REACH := 2.35

var built: bool = false
var _south_wall: Node3D = null
var _ceiling: Node3D = null
var _room_env: WorldEnvironment = null
var _interior_lights: Node3D = null
var _solids: Node3D = null


func ensure_built() -> void:
	if built:
		return
	built = true
	name = "HouseInterior"
	_build_lighting()
	_build_floor_and_walls()
	_build_bed()
	_build_furniture_and_door()
	_build_collisions()


func door_distance(pos: Vector3) -> float:
	return Vector2(pos.x, pos.z).distance_to(DOOR_EXIT)


func bed_distance(pos: Vector3) -> float:
	return Vector2(pos.x, pos.z).distance_to(Vector2(BED_STAND_POS.x, BED_STAND_POS.z))


func update_camera_cutaway(cam_global_pos: Vector3) -> void:
	if _south_wall != null:
		_south_wall.visible = cam_global_pos.z < ROOM_HALF_Z - 0.15
	if _ceiling != null:
		_ceiling.visible = cam_global_pos.y < ROOM_HEIGHT - 0.12


func _mat(albedo: Color, roughness: float = 0.88, emission: Color = Color(0, 0, 0), emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = roughness
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m


func _box(parent: Node3D, box_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, cyl_name: String, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, segs: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = cyl_name
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _sphere(parent: Node3D, sph_name: String, rad: float, pos: Vector3, scale_v: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = sph_name
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.radial_segments = 20
	sm.rings = 12
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_v
	parent.add_child(mi)
	return mi


func _build_lighting() -> void:
	_room_env = WorldEnvironment.new()
	_room_env.name = "InteriorEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.11, 0.13, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.87, 0.82, 0.75)
	env.ambient_light_energy = 0.74
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.fog_enabled = false
	env.glow_enabled = false
	_room_env.environment = env
	add_child(_room_env)

	_interior_lights = Node3D.new()
	_interior_lights.name = "InteriorLights"
	add_child(_interior_lights)

	# Calm afternoon daylight angling gently through the west window
	var sun := DirectionalLight3D.new()
	sun.name = "WindowDaylight"
	sun.rotation_degrees = Vector3(-32.0, 62.0, 0.0)
	sun.light_color = Color(1.0, 0.91, 0.76)
	sun.light_energy = 0.72
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	_interior_lights.add_child(sun)

	# Soft warm central pendant lamp
	var pendant_light := OmniLight3D.new()
	pendant_light.name = "PendantLampLight"
	pendant_light.position = Vector3(0.0, 2.52, -0.15)
	pendant_light.light_color = Color(1.0, 0.89, 0.74)
	pendant_light.light_energy = 1.75
	pendant_light.omni_range = 12.0
	pendant_light.omni_attenuation = 1.35
	pendant_light.shadow_enabled = false
	_interior_lights.add_child(pendant_light)

	# Gentle bedside warm lantern glow
	var bed_lamp := OmniLight3D.new()
	bed_lamp.name = "BedsideLanternLight"
	bed_lamp.position = Vector3(-1.22, 1.10, -2.45)
	bed_lamp.light_color = Color(1.0, 0.83, 0.62)
	bed_lamp.light_energy = 1.25
	bed_lamp.omni_range = 5.4
	bed_lamp.omni_attenuation = 1.5
	_interior_lights.add_child(bed_lamp)


func _build_floor_and_walls() -> void:
	var root := Node3D.new()
	root.name = "RoomShell"
	add_child(root)

	var plank_a := _mat(Color(0.46, 0.36, 0.28))
	var plank_b := _mat(Color(0.42, 0.33, 0.25))
	var timber := _mat(Color(0.31, 0.24, 0.19))
	var plaster := _mat(Color(0.81, 0.77, 0.69), 0.94)
	var trim := _mat(Color(0.36, 0.28, 0.22))

	# Warm cedar/oak wooden floorboards (y = 0.0)
	var floor_w := ROOM_HALF_X * 2.0 + 0.4
	var floor_d := ROOM_HALF_Z * 2.0 + 0.4
	_box(root, "FloorBase", Vector3(floor_w, 0.20, floor_d), Vector3(0.0, -0.10, 0.0), timber)
	var strips := 14
	var strip_d := (ROOM_HALF_Z * 2.0) / float(strips)
	for i in range(strips):
		var z := -ROOM_HALF_Z + strip_d * (float(i) + 0.5)
		_box(root, "FloorPlank_%d" % i, Vector3(ROOM_HALF_X * 2.0, 0.02, strip_d - 0.015), Vector3(0.0, -0.01, z), plank_a if (i % 2 == 0) else plank_b)

	# Calm woven floor rug in center of room
	var rug_main := _mat(Color(0.56, 0.56, 0.49), 0.98)
	var rug_border := _mat(Color(0.39, 0.45, 0.41), 0.98)
	_box(root, "RugBorder", Vector3(2.95, 0.014, 2.55), Vector3(0.45, 0.007, 0.25), rug_border)
	_box(root, "RugCenter", Vector3(2.65, 0.018, 2.25), Vector3(0.45, 0.009, 0.25), rug_main)

	var wall_t := 0.22
	var h := ROOM_HEIGHT

	# North wall (Z = -ROOM_HALF_Z)
	_box(root, "WallNorth", Vector3(ROOM_HALF_X * 2.0 + wall_t * 2.0, h, wall_t), Vector3(0.0, h * 0.5, -ROOM_HALF_Z - wall_t * 0.5), plaster)
	_box(root, "BaseNorth", Vector3(ROOM_HALF_X * 2.0, 0.24, 0.05), Vector3(0.0, 0.12, -ROOM_HALF_Z + 0.025), trim)

	# East wall (X = +ROOM_HALF_X)
	_box(root, "WallEast", Vector3(wall_t, h, ROOM_HALF_Z * 2.0), Vector3(ROOM_HALF_X + wall_t * 0.5, h * 0.5, 0.0), plaster)
	_box(root, "BaseEast", Vector3(0.05, 0.24, ROOM_HALF_Z * 2.0), Vector3(ROOM_HALF_X - 0.025, 0.12, 0.0), trim)

	# West wall (X = -ROOM_HALF_X) with calm sunlit wooden window (Z = -1.15..+0.35, Y = 1.05..2.32)
	var win_z0 := -1.15
	var win_z1 := 0.35
	var win_y0 := 1.05
	var win_y1 := 2.32
	# South section of west wall
	var ws_len := (ROOM_HALF_Z - win_z1)
	_box(root, "WallWestSouth", Vector3(wall_t, h, ws_len), Vector3(-ROOM_HALF_X - wall_t * 0.5, h * 0.5, win_z1 + ws_len * 0.5), plaster)
	# North section of west wall
	var wn_len := (win_z0 - (-ROOM_HALF_Z))
	_box(root, "WallWestNorth", Vector3(wall_t, h, wn_len), Vector3(-ROOM_HALF_X - wall_t * 0.5, h * 0.5, -ROOM_HALF_Z + wn_len * 0.5), plaster)
	# Below & above window
	var win_zc := (win_z0 + win_z1) * 0.5
	var win_w := win_z1 - win_z0
	_box(root, "WallWestBelowWin", Vector3(wall_t, win_y0, win_w), Vector3(-ROOM_HALF_X - wall_t * 0.5, win_y0 * 0.5, win_zc), plaster)
	_box(root, "WallWestAboveWin", Vector3(wall_t, h - win_y1, win_w), Vector3(-ROOM_HALF_X - wall_t * 0.5, (win_y1 + h) * 0.5, win_zc), plaster)
	_box(root, "BaseWest", Vector3(0.05, 0.24, ROOM_HALF_Z * 2.0), Vector3(-ROOM_HALF_X + 0.025, 0.12, 0.0), trim)

	# Window frame, sill, mullions & warm calm daylight pane
	var win_h := win_y1 - win_y0
	var win_yc := (win_y0 + win_y1) * 0.5
	var sun_pane := _mat(Color(0.95, 0.92, 0.80), 0.3, Color(1.0, 0.94, 0.80), 0.85)
	_box(root, "WindowPane", Vector3(0.04, win_h - 0.08, win_w - 0.08), Vector3(-ROOM_HALF_X - 0.05, win_yc, win_zc), sun_pane)
	_box(root, "WindowSill", Vector3(0.28, 0.08, win_w + 0.16), Vector3(-ROOM_HALF_X + 0.06, win_y0, win_zc), timber)
	_box(root, "WindowTop", Vector3(0.24, 0.09, win_w + 0.14), Vector3(-ROOM_HALF_X, win_y1, win_zc), timber)
	_box(root, "WindowLeft", Vector3(0.22, win_h + 0.08, 0.09), Vector3(-ROOM_HALF_X, win_yc, win_z0), timber)
	_box(root, "WindowRight", Vector3(0.22, win_h + 0.08, 0.09), Vector3(-ROOM_HALF_X, win_yc, win_z1), timber)
	_box(root, "WindowMullionV", Vector3(0.07, win_h, 0.06), Vector3(-ROOM_HALF_X - 0.02, win_yc, win_zc), timber)
	_box(root, "WindowMullionH", Vector3(0.07, 0.06, win_w), Vector3(-ROOM_HALF_X - 0.02, win_yc + 0.12, win_zc), timber)

	# Four quiet oak corner posts
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(root, "CornerPost", Vector3(0.18, h, 0.18), Vector3(sx * (ROOM_HALF_X - 0.06), h * 0.5, sz * (ROOM_HALF_Z - 0.06)), timber)

	# South wall (camera cutaway when camera sits near/behind south wall)
	_south_wall = Node3D.new()
	_south_wall.name = "WallSouth"
	root.add_child(_south_wall)
	_box(_south_wall, "SouthPlaster", Vector3(ROOM_HALF_X * 2.0 + wall_t * 2.0, h, wall_t), Vector3(0.0, h * 0.5, ROOM_HALF_Z + wall_t * 0.5), plaster)
	_box(_south_wall, "SouthBase", Vector3(ROOM_HALF_X * 2.0, 0.24, 0.05), Vector3(0.0, 0.12, ROOM_HALF_Z - 0.025), trim)

	# Ceiling & beams (camera cutaway when camera rises near ceiling)
	_ceiling = Node3D.new()
	_ceiling.name = "Ceiling"
	root.add_child(_ceiling)
	var ceil_mat := _mat(Color(0.58, 0.49, 0.40))
	_box(_ceiling, "CeilSlab", Vector3(ROOM_HALF_X * 2.0 + 0.3, 0.16, ROOM_HALF_Z * 2.0 + 0.3), Vector3(0.0, h + 0.08, 0.0), ceil_mat)
	for bz: float in [-2.2, 0.0, 2.2]:
		_box(_ceiling, "CeilBeam", Vector3(ROOM_HALF_X * 2.0, 0.16, 0.16), Vector3(0.0, h - 0.08, bz), timber)
	# Warm central paper pendant lantern
	var lantern_glow := _mat(Color(0.97, 0.91, 0.79), 0.65, Color(1.0, 0.92, 0.76), 1.35)
	_cyl(_ceiling, "PendantCord", 0.015, 0.015, 0.44, Vector3(0.0, h - 0.22, -0.15), timber, 8)
	_sphere(_ceiling, "PendantGlobe", 0.24, Vector3(0.0, h - 0.56, -0.15), Vector3(1.0, 0.85, 1.0), lantern_glow)
	_cyl(_ceiling, "PendantCapTop", 0.11, 0.16, 0.05, Vector3(0.0, h - 0.34, -0.15), timber, 12)
	_cyl(_ceiling, "PendantCapBot", 0.14, 0.09, 0.05, Vector3(0.0, h - 0.76, -0.15), timber, 12)


func _build_bed() -> void:
	var bed := Node3D.new()
	bed.name = "Bed"
	bed.position = BED_CENTER
	add_child(bed)

	var oak_dark := _mat(Color(0.34, 0.25, 0.19))
	var oak_mid := _mat(Color(0.45, 0.34, 0.26))
	var linen := _mat(Color(0.89, 0.85, 0.77), 0.94)
	var sheet_cuff := _mat(Color(0.94, 0.91, 0.85), 0.92)
	var sage_blanket := _mat(Color(0.42, 0.52, 0.47), 0.96)
	var sage_fold := _mat(Color(0.48, 0.59, 0.53), 0.95)

	var bw := 1.44
	var bl := 2.26
	var hw := bw * 0.5
	var hl := bl * 0.5

	# Four carved oak bedposts
	for sx: float in [-1.0, 1.0]:
		# Tall headboard posts (Z = -hl)
		_box(bed, "HeadPost", Vector3(0.11, 1.08, 0.11), Vector3(sx * hw, 0.54, -hl), oak_dark)
		_sphere(bed, "HeadFinial", 0.07, Vector3(sx * hw, 1.12, -hl), Vector3(1.0, 0.9, 1.0), oak_mid)
		# Footboard posts (Z = +hl)
		_box(bed, "FootPost", Vector3(0.11, 0.58, 0.11), Vector3(sx * hw, 0.29, hl), oak_dark)

	# Headboard & footboard carved oak panels
	_box(bed, "HeadboardPanel", Vector3(bw - 0.08, 0.64, 0.08), Vector3(0.0, 0.72, -hl), oak_mid)
	_box(bed, "HeadboardCap", Vector3(bw + 0.12, 0.08, 0.13), Vector3(0.0, 1.03, -hl), oak_dark)
	_box(bed, "FootboardPanel", Vector3(bw - 0.08, 0.30, 0.07), Vector3(0.0, 0.42, hl), oak_mid)

	# Bed side rails & slatted base frame
	_box(bed, "SideRailL", Vector3(0.09, 0.20, bl), Vector3(-hw, 0.34, 0.0), oak_dark)
	_box(bed, "SideRailR", Vector3(0.09, 0.20, bl), Vector3(hw, 0.34, 0.0), oak_dark)
	_box(bed, "BedBase", Vector3(bw - 0.10, 0.12, bl - 0.08), Vector3(0.0, 0.38, 0.0), oak_mid)

	# Plush cream linen mattress (top cleanly at y = BED_MATTRESS_Y = 0.63)
	var matt_h := BED_MATTRESS_Y - 0.42
	_box(bed, "Mattress", Vector3(bw - 0.12, matt_h, bl - 0.14), Vector3(0.0, 0.42 + matt_h * 0.5, 0.0), linen)
	_box(bed, "MattressTopPad", Vector3(bw - 0.14, 0.04, bl - 0.16), Vector3(0.0, BED_MATTRESS_Y - 0.02, 0.0), linen)

	# Calm sage-green folded wool blanket over the lower two-thirds of the bed
	_box(bed, "BlanketBody", Vector3(bw - 0.06, 0.065, 1.46), Vector3(0.0, BED_MATTRESS_Y + 0.005, 0.28), sage_blanket)
	_box(bed, "BlanketFoldHem", Vector3(bw - 0.04, 0.078, 0.22), Vector3(0.0, BED_MATTRESS_Y + 0.012, -0.34), sage_fold)
	# Soft ivory sheet cuff peeking cleanly above the blanket
	_box(bed, "SheetCuff", Vector3(bw - 0.10, 0.035, 0.22), Vector3(0.0, BED_MATTRESS_Y + 0.005, -0.50), sheet_cuff)

	# Soft plump ivory pillow at the head of the bed (Z local = -0.68)
	_box(bed, "PillowBase", Vector3(0.86, 0.13, 0.44), Vector3(0.0, BED_MATTRESS_Y + 0.065, -0.72), linen)
	_sphere(bed, "PillowCrown", 0.30, Vector3(0.0, BED_MATTRESS_Y + 0.07, -0.72), Vector3(1.38, 0.28, 0.72), sheet_cuff)

	# Bedside nightstand with warm brass lantern & small ceramic cup
	var stand := Node3D.new()
	stand.name = "Nightstand"
	stand.position = Vector3(-1.18, 0.0, -2.45)
	add_child(stand)
	_box(stand, "StandBody", Vector3(0.64, 0.68, 0.62), Vector3(0.0, 0.34, 0.0), oak_mid)
	_box(stand, "StandTop", Vector3(0.70, 0.06, 0.68), Vector3(0.0, 0.71, 0.0), oak_dark)
	_box(stand, "StandDrawer", Vector3(0.50, 0.20, 0.04), Vector3(0.0, 0.50, 0.31), oak_dark)

	# Warm bedside brass lantern
	var brass := _mat(Color(0.70, 0.59, 0.41), 0.55)
	var lantern_glass := _mat(Color(0.98, 0.91, 0.76), 0.35, Color(1.0, 0.86, 0.62), 1.65)
	_cyl(stand, "LanternBase", 0.11, 0.12, 0.06, Vector3(0.0, 0.77, -0.04), brass, 12)
	_cyl(stand, "LanternGlass", 0.085, 0.09, 0.22, Vector3(0.0, 0.91, -0.04), lantern_glass, 12)
	_cyl(stand, "LanternRoof", 0.04, 0.12, 0.07, Vector3(0.0, 1.05, -0.04), brass, 12)

	# Small quiet wooden bench at the foot of the bed (restrained, out of walking path)
	_box(bed, "FootBenchTop", Vector3(0.96, 0.07, 0.34), Vector3(0.0, 0.36, hl + 0.48), oak_mid)
	for sx: float in [-0.38, 0.38]:
		for sz: float in [hl + 0.36, hl + 0.60]:
			_box(bed, "FootBenchLeg", Vector3(0.07, 0.33, 0.07), Vector3(sx, 0.165, sz), oak_dark)


func _build_furniture_and_door() -> void:
	var furn := Node3D.new()
	furn.name = "Furniture"
	add_child(furn)

	var oak_dark := _mat(Color(0.34, 0.25, 0.19))
	var oak_mid := _mat(Color(0.45, 0.34, 0.26))
	var door_wood := _mat(Color(0.47, 0.35, 0.26))
	var brass := _mat(Color(0.74, 0.63, 0.44), 0.5)
	var ceramic := _mat(Color(0.76, 0.78, 0.74), 0.65)
	var leaf_mat := _mat(Color(0.38, 0.49, 0.40), 0.88)

	# Simple quiet wooden table & chair on the east wall
	var table := Node3D.new()
	table.name = "CornerTable"
	table.position = Vector3(3.35, 0.0, -1.65)
	add_child(table)
	_box(table, "TableTop", Vector3(0.92, 0.07, 1.42), Vector3(0.0, 0.74, 0.0), oak_mid)
	for sx: float in [-0.36, 0.36]:
		for sz: float in [-0.60, 0.60]:
			_box(table, "TableLeg", Vector3(0.08, 0.71, 0.08), Vector3(sx, 0.355, sz), oak_dark)
	# Small ceramic vase + calm green sprig & closed journal
	_cyl(table, "Vase", 0.09, 0.13, 0.28, Vector3(0.0, 0.91, -0.32), ceramic, 12)
	_cyl(table, "SprigStem", 0.015, 0.018, 0.32, Vector3(0.0, 1.15, -0.32), leaf_mat, 8)
	_sphere(table, "SprigLeaf1", 0.10, Vector3(-0.06, 1.22, -0.30), Vector3(1.1, 0.55, 0.9), leaf_mat)
	_sphere(table, "SprigLeaf2", 0.09, Vector3(0.06, 1.16, -0.35), Vector3(1.0, 0.55, 0.9), leaf_mat)
	_box(table, "ClosedJournal", Vector3(0.28, 0.045, 0.36), Vector3(0.04, 0.80, 0.26), _mat(Color(0.42, 0.34, 0.28)))

	# Simple wooden stool tucked neatly near the table
	_box(furn, "StoolTop", Vector3(0.46, 0.06, 0.46), Vector3(2.42, 0.45, -1.55), oak_mid)
	for sx: float in [-0.16, 0.16]:
		for sz: float in [-0.16, 0.16]:
			_box(furn, "StoolLeg", Vector3(0.06, 0.42, 0.06), Vector3(2.42 + sx, 0.21, -1.55 + sz), oak_dark)

	# Front wooden door on the south wall (+Z = ROOM_HALF_Z)
	var door := Node3D.new()
	door.name = "FrontDoor"
	door.position = Vector3(DOOR_EXIT.x, 0.0, ROOM_HALF_Z - 0.04)
	add_child(door)
	_box(door, "DoorFrameL", Vector3(0.12, 2.24, 0.24), Vector3(-0.60, 1.12, 0.0), oak_dark)
	_box(door, "DoorFrameR", Vector3(0.12, 2.24, 0.24), Vector3(0.60, 1.12, 0.0), oak_dark)
	_box(door, "DoorFrameTop", Vector3(1.32, 0.14, 0.24), Vector3(0.0, 2.24, 0.0), oak_dark)
	_box(door, "DoorLeaf", Vector3(1.08, 2.12, 0.10), Vector3(0.0, 1.06, 0.02), door_wood)
	_box(door, "DoorInsetTop", Vector3(0.78, 0.82, 0.05), Vector3(0.0, 1.48, -0.03), oak_mid)
	_box(door, "DoorInsetBot", Vector3(0.78, 0.72, 0.05), Vector3(0.0, 0.58, -0.03), oak_mid)
	_sphere(door, "DoorKnob", 0.055, Vector3(-0.38, 1.02, -0.08), Vector3.ONE, brass)

	# Woven doormat inside the front door
	_box(furn, "DoorMat", Vector3(1.22, 0.015, 0.72), Vector3(DOOR_EXIT.x, 0.008, ROOM_HALF_Z - 0.56), _mat(Color(0.49, 0.41, 0.33), 0.98))

	# Quiet framed mountain ink print hanging on the north wall beside the bed
	var art := Node3D.new()
	art.name = "WallFrame"
	art.position = Vector3(0.85, 1.72, -ROOM_HALF_Z + 0.05)
	add_child(art)
	_box(art, "FrameOuter", Vector3(1.12, 0.84, 0.06), Vector3.ZERO, oak_dark)
	_box(art, "FramePaper", Vector3(0.96, 0.68, 0.04), Vector3(0.0, 0.0, 0.015), _mat(Color(0.88, 0.84, 0.76)))
	_box(art, "FrameHillA", Vector3(0.64, 0.20, 0.02), Vector3(-0.10, -0.14, 0.032), _mat(Color(0.45, 0.54, 0.50)))
	_box(art, "FrameHillB", Vector3(0.52, 0.14, 0.02), Vector3(0.14, -0.18, 0.034), _mat(Color(0.36, 0.45, 0.42)))
	_sphere(art, "FrameSun", 0.08, Vector3(0.22, 0.14, 0.032), Vector3(1.0, 1.0, 0.2), _mat(Color(0.84, 0.74, 0.58)))


func _build_collisions() -> void:
	_solids = Node3D.new()
	_solids.name = "InteriorCollision"
	add_child(_solids)

	var hx := ROOM_HALF_X
	var hz := ROOM_HALF_Z
	var h := ROOM_HEIGHT

	# Floor
	_add_static_box(_solids, "Floor", Vector3(hx * 2.0 + 0.4, 0.4, hz * 2.0 + 0.4), Vector3(0.0, -0.2, 0.0))
	# Four interior walls (tall enough for camera raycast containment!)
	_add_static_box(_solids, "WallNorth", Vector3(hx * 2.0 + 0.6, h, 0.3), Vector3(0.0, h * 0.5, -hz - 0.15))
	_add_static_box(_solids, "WallSouth", Vector3(hx * 2.0 + 0.6, h, 0.3), Vector3(0.0, h * 0.5, hz + 0.15))
	_add_static_box(_solids, "WallEast", Vector3(0.3, h, hz * 2.0 + 0.6), Vector3(hx + 0.15, h * 0.5, 0.0))
	_add_static_box(_solids, "WallWest", Vector3(0.3, h, hz * 2.0 + 0.6), Vector3(-hx - 0.15, h * 0.5, 0.0))

	# Furniture collisions (walk around cleanly, never walk through bed or table)
	_add_static_box(_solids, "BedSolid", Vector3(1.58, 0.72, 2.34), Vector3(BED_CENTER.x, 0.36, BED_CENTER.z))
	_add_static_box(_solids, "FootBenchSolid", Vector3(1.04, 0.42, 0.42), Vector3(BED_CENTER.x, 0.21, BED_CENTER.z + 1.62))
	_add_static_box(_solids, "NightstandSolid", Vector3(0.72, 0.78, 0.70), Vector3(-1.18, 0.39, -2.45))
	_add_static_box(_solids, "TableSolid", Vector3(1.02, 0.80, 1.52), Vector3(3.35, 0.40, -1.65))
	_add_static_box(_solids, "StoolSolid", Vector3(0.54, 0.52, 0.54), Vector3(2.42, 0.26, -1.55))


func _add_static_box(parent: Node3D, box_name: String, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = box_name
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = pos
	body.add_child(shape)
	parent.add_child(body)
