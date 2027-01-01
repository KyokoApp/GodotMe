extends Node3D
class_name HouseInterior
## The cottage furnishing inside the GLB house shell: a wooden bed where Zhao
## can rest and wake, a table, a stool and warm lamps. The shell, tile floor,
## windows and front door all come from the house model itself (see Diorama);
## this node only stands the furniture inside it, at the house's position.

const WEATHER_SCRIPT := preload("res://game/world/Weather.gd")
const BED_CENTER := Vector3(1.55, 0.0, -2.35)
const BED_MATTRESS_Y := 0.63
const BED_STAND_POS := Vector3(2.85, 0.0, -1.8)
const BED_WAKE_POS := Vector3(2.85, 0.0, -1.8)
const BED_REACH := 2.35

var built: bool = false
var _interior_lights: Node3D = null
var _solids: Node3D = null


func ensure_built() -> void:
	if built:
		return
	built = true
	name = "HouseInterior"
	_build_lighting()
	_build_bed()
	_build_furniture()
	_build_collisions()


func bed_distance(pos: Vector3) -> float:
	var stand := global_position + BED_STAND_POS
	return Vector2(pos.x, pos.z).distance_to(Vector2(stand.x, stand.z))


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
	_interior_lights = Node3D.new()
	_interior_lights.name = "InteriorLights"
	add_child(_interior_lights)

	var timber := _mat(Color(0.31, 0.24, 0.19))
	var lantern_glow := _mat(Color(0.97, 0.91, 0.79), 0.65, Color(1.0, 0.92, 0.76), 1.35)
	_cyl(_interior_lights, "PendantCord", 0.015, 0.015, 0.52, Vector3(0.9, 2.86, 1.9), timber, 8)
	_sphere(_interior_lights, "PendantGlobe", 0.24, Vector3(0.9, 2.60, 1.9), Vector3(1.0, 0.85, 1.0), lantern_glow)
	_cyl(_interior_lights, "PendantCapTop", 0.11, 0.16, 0.05, Vector3(0.9, 2.84, 1.9), timber, 12)
	_cyl(_interior_lights, "PendantCapBot", 0.14, 0.09, 0.05, Vector3(0.9, 2.42, 1.9), timber, 12)

	# Soft warm central pendant lamp
	var pendant_light := OmniLight3D.new()
	pendant_light.name = "PendantLampLight"
	pendant_light.position = Vector3(0.9, 2.52, 1.9)
	pendant_light.light_color = Color(1.0, 0.89, 0.74)
	pendant_light.light_energy = 1.75
	pendant_light.omni_range = 12.0
	pendant_light.omni_attenuation = 1.35
	pendant_light.shadow_enabled = false
	pendant_light.add_to_group("warm_lamps")
	pendant_light.set_meta("base_energy", 1.75)
	_interior_lights.add_child(pendant_light)
	_halo(_interior_lights, pendant_light.position, 3.2, Color(1.0, 0.84, 0.62, 0.30))

	# Gentle bedside warm lantern glow
	var bed_lamp := OmniLight3D.new()
	bed_lamp.name = "BedsideLanternLight"
	bed_lamp.position = Vector3(2.62, 1.05, -3.15)
	bed_lamp.light_color = Color(1.0, 0.83, 0.62)
	bed_lamp.light_energy = 1.25
	bed_lamp.omni_range = 5.4
	bed_lamp.omni_attenuation = 1.5
	bed_lamp.add_to_group("warm_lamps")
	bed_lamp.set_meta("base_energy", 1.25)
	_interior_lights.add_child(bed_lamp)
	_halo(_interior_lights, bed_lamp.position, 1.7, Color(1.0, 0.78, 0.5, 0.34))
# A soft halo sprite at a lamp head: Weather fades its alpha in as the
# day darkens (group "warm_lamps"), so the light spreads as haze.
func _halo(parent: Node3D, pos: Vector3, diameter: float, base_color: Color) -> void:
	var glow := Sprite3D.new()
	glow.name = "LampGlow"
	glow.texture = WEATHER_SCRIPT.glow_texture()
	glow.pixel_size = diameter / 128.0
	glow.shaded = false
	glow.transparent = true
	glow.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	glow.render_priority = 2
	glow.modulate = Color(base_color.r, base_color.g, base_color.b, 0.0)
	glow.position = pos
	glow.add_to_group("warm_lamps")
	glow.set_meta("base_color", base_color)
	parent.add_child(glow)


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
	stand.position = Vector3(2.62, 0.0, -3.15)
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
	_box(bed, "FootBenchTop", Vector3(0.96, 0.07, 0.34), Vector3(-0.65, 0.36, hl + 0.87), oak_mid)
	for sx: float in [-1.03, -0.27]:
		for sz: float in [hl + 0.75, hl + 0.99]:
			_box(bed, "FootBenchLeg", Vector3(0.07, 0.33, 0.07), Vector3(sx, 0.165, sz), oak_dark)


func _build_furniture() -> void:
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
	table.position = Vector3(0.9, 0.0, 1.9)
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
	_box(furn, "StoolTop", Vector3(0.46, 0.06, 0.46), Vector3(0.1, 0.45, 1.9), oak_mid)
	for sx: float in [-0.16, 0.16]:
		for sz: float in [-0.16, 0.16]:
			_box(furn, "StoolLeg", Vector3(0.06, 0.42, 0.06), Vector3(0.1 + sx, 0.21, 1.9 + sz), oak_dark)

	# Dapur menempel dinding timur: bak cuci di bawah jendela slot z=1,
	# kompor di selatannya, kulkas di sudut tenggara. Semua bersih dari
	# jalur pintu kamar (bukaan di dinding partisi z=0,2, x 1,45..2,35).
	var counter := Node3D.new()
	counter.name = "KitchenCounter"
	counter.position = Vector3(3.3, 0.0, 1.9)
	add_child(counter)
	_box(counter, "CounterBody", Vector3(0.60, 0.86, 1.90), Vector3(0.0, 0.43, 0.0), oak_mid)
	_box(counter, "CounterTop", Vector3(0.66, 0.06, 1.98), Vector3(0.0, 0.92, 0.0), oak_dark)
	_box(counter, "Sink", Vector3(0.44, 0.03, 0.60), Vector3(0.0, 0.96, -0.75), _mat(Color(0.62, 0.66, 0.68), 0.35))
	_box(counter, "Hob", Vector3(0.48, 0.025, 0.52), Vector3(0.0, 0.955, 0.45), _mat(Color(0.16, 0.16, 0.18), 0.4))
	_box(furn, "Fridge", Vector3(0.64, 1.80, 0.64), Vector3(3.25, 0.90, 3.25), _mat(Color(0.78, 0.80, 0.82), 0.5))

	# Woven rug over the plank floor between bed and table.
	_box(furn, "Rug", Vector3(2.3, 0.018, 2.6), Vector3(0.9, 0.012, 1.9), _mat(Color(0.55, 0.32, 0.24), 0.98))
	_box(furn, "RugBand", Vector3(2.3, 0.02, 0.28), Vector3(0.9, 0.013, 1.9), _mat(Color(0.72, 0.52, 0.34), 0.98))
	# Woven doormat inside the front door
	_box(furn, "DoorMat", Vector3(0.72, 0.015, 1.22), Vector3(-1.0, 0.008, 2.95), _mat(Color(0.49, 0.41, 0.33), 0.98))

	# Quiet framed mountain ink print hanging on the north wall beside the bed
	var art := Node3D.new()
	art.name = "WallFrame"
	art.position = Vector3(2.85, 1.72, -3.53)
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

	# Furniture collisions (walk around cleanly, never walk through bed or table)
	_add_static_box(_solids, "BedSolid", Vector3(1.58, 0.72, 2.34), Vector3(BED_CENTER.x, 0.36, BED_CENTER.z))
	_add_static_box(_solids, "FootBenchSolid", Vector3(1.04, 0.42, 0.42), Vector3(BED_CENTER.x - 0.65, 0.21, BED_CENTER.z + 2.0))
	_add_static_box(_solids, "NightstandSolid", Vector3(0.72, 0.78, 0.70), Vector3(2.62, 0.39, -3.15))
	_add_static_box(_solids, "TableSolid", Vector3(1.02, 0.80, 1.52), Vector3(0.9, 0.40, 1.9))
	_add_static_box(_solids, "StoolSolid", Vector3(0.54, 0.52, 0.54), Vector3(0.1, 0.26, 1.9))
	_add_static_box(_solids, "KitchenSolid", Vector3(0.66, 0.98, 1.98), Vector3(3.3, 0.49, 1.9))
	_add_static_box(_solids, "FridgeSolid", Vector3(0.70, 1.84, 0.70), Vector3(3.25, 0.92, 3.25))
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
