extends RefCounted
## Quaternius spear plus original ornamental fittings. Model axis is +Y.
const MODEL := "res://game/characters/weapons/Spear.glb"
const SCALE := 0.23
const TIP_FROM_GRIP := 1.39

static func create() -> Node3D:
	var root := Node3D.new()
	root.name = "SpearVisual"
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var result := doc.append_from_buffer(FileAccess.get_file_as_bytes(MODEL), "", state)
	if result != OK:
		push_error("Spear model failed to load: %d" % result)
		return root
	var weapon := doc.generate_scene(state) as Node3D
	if weapon == null:
		push_error("Spear scene could not be created")
		return root
	weapon.name = "QuaterniusSpear"
	weapon.scale = Vector3.ONE * SCALE
	# Grip is ~1.0 m above the source model origin; leave tip ~1.39 m ahead.
	weapon.position.y = -0.35
	root.add_child(weapon)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.72, 0.48, 0.16)
	gold.metallic = 0.65
	gold.roughness = 0.35
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.48, 0.035, 0.055)
	red.roughness = 0.8
	var gem := StandardMaterial3D.new()
	gem.albedo_color = Color(0.08, 0.70, 0.75)
	gem.metallic = 0.25
	gem.roughness = 0.24
	gem.emission_enabled = true
	gem.emission = Color(0.02, 0.36, 0.42)
	gem.emission_energy_multiplier = 0.6
	for y in [-0.28, -0.12, 0.08, 0.45, 0.83, 0.91]:
		var band := MeshInstance3D.new()
		band.name = "GoldFitting"
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.047
		cylinder.bottom_radius = 0.047
		cylinder.height = 0.028
		cylinder.radial_segments = 8
		band.mesh = cylinder
		band.material_override = gold
		band.position.y = y
		root.add_child(band)
	var jewel := MeshInstance3D.new()
	jewel.name = "TealJewel"
	var diamond := BoxMesh.new()
	diamond.size = Vector3(0.13, 0.16, 0.10)
	jewel.mesh = diamond
	jewel.material_override = gem
	jewel.position = Vector3(0.0, 0.97, 0.0)
	jewel.rotation.z = PI * 0.25
	root.add_child(jewel)
	var ribbon := MeshInstance3D.new()
	ribbon.name = "CrimsonRibbon"
	var flag := BoxMesh.new()
	flag.size = Vector3(0.20, 0.28, 0.025)
	ribbon.mesh = flag
	ribbon.material_override = red
	ribbon.position = Vector3(0.11, 0.65, 0.0)
	ribbon.rotation.z = -0.25
	root.add_child(ribbon)
	return root

# Align +Y (point) with the travel direction; grip stays at the root origin.
static func aim(direction: Vector3) -> Basis:
	var tip := direction.normalized()
	if tip.length_squared() < 0.01:
		tip = Vector3.FORWARD
	var reference := Vector3.UP if absf(tip.dot(Vector3.UP)) < 0.97 else Vector3.RIGHT
	var side := tip.cross(reference).normalized()
	return Basis(side, tip, side.cross(tip).normalized())
