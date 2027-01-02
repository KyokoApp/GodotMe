extends Node3D
class_name GarasiMobil
## Garasi mobil di jalur selatan (0.5.144): bangunan batu 8 x 6 m dengan
## bukaan lebar 3,2 m menghadap utara ke jalur, atap genteng 6x8
## diputar supaya punggungnya membujur timur-barat, lantai bata
## unevenbrick di atas pelat tumbukan yang rata dengan puncak ubin,
## dan jalan masuk papan/bata dari tanah apron ke lantai garasi.
## Di dalamnya seekor "mobil" gaya low-poly mainan dari kotak dan
## silinder (dunia ini belum punya model mobil kit): badan, kabin
## kaca, empat roda, bemper, lampu, parkir menghadap pintu keluar.
## Meja kerja, peti, barel, rak botol dan ban serep melengkapi isi
## garasi supaya terasa dipakai, bukan sekadar gudang kosong.

var _world: Node3D = null
var _body: StaticBody3D = null
var _fence_runs: Array = []


func build(world: Node3D, spec: Dictionary) -> void:
	_world = world
	global_position = Vector3(float(spec.at[0]), 0.0, float(spec.at[1]))
	name = "GarasiMobil"
	_body = StaticBody3D.new()
	_body.name = "GarasiCollision"
	add_child(_body)
	_shell()
	_car()
	_contents()
	_collide()


# ------------------------------------------------------------------ pieces --
func _piece(path: String, pos: Vector3, rot_y := 0.0) -> Node3D:
	var node: Node3D = _world.call("_load_model", path)
	if node == null:
		push_error("GarasiMobil piece missing: " + path)
		return null
	node.position = pos
	node.rotation.y = rot_y
	add_child(node)
	return node


func _mat(color: Color, roughness := 0.9, metallic := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


func _timber() -> StandardMaterial3D:
	return _mat(Color(0.30, 0.22, 0.16))


func _stone() -> StandardMaterial3D:
	return _mat(Color(0.52, 0.50, 0.47), 0.95)


func _box_mesh(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


# -------------------------------------------------------------------- shell --
func _shell() -> void:
	# Lantai bata: ubin unevenbrick 2 m, puncak rata 0,00 seperti rumah,
	# pelat tumbukannya menyamai puncak itu dari ujung ke ujung.
	for ix in 4:
		for iz in 3:
			_piece("kitmodels/shop_floor_unevenbrick.glb",
				Vector3(-3.0 + float(ix) * 2.0, -0.01, -2.0 + float(iz) * 2.0))
	_solid(Vector3(8.0, 0.14, 6.0), Vector3(0, -0.07, 0))
	# Jalan masuk garasi: papan bata miring landai dari tanah apron
	# (-0,08) ke lantai (0,00), selebar bukaan pintu.
	var ramp_basis := Basis(Vector3.RIGHT, -0.035)
	_box_mesh(Vector3(3.4, 0.1, 2.6), Vector3(0, -0.09, -4.15), _mat(Color(0.55, 0.42, 0.36), 0.95))
	_solid(Vector3(3.4, 0.1, 2.6), Vector3(0, -0.09, -4.15), ramp_basis)
	# Dinding batu: belakang dan samping penuh modul 2 m.
	for ix in 4:
		_piece("kitmodels/shop_stone_wall.glb", Vector3(-3.0 + float(ix) * 2.0, 0, 3.0), PI)
		_solid(Vector3(2.0, 3.12, 0.44), Vector3(-3.0 + float(ix) * 2.0, 1.56, 3.0))
	for iz in 3:
		var z := -2.0 + float(iz) * 2.0
		_piece("kitmodels/shop_stone_wall.glb", Vector3(-4.0, 0, z), -PI * 0.5)
		_solid(Vector3(0.44, 3.12, 2.0), Vector3(-4.0, 1.56, z))
		_piece("kitmodels/shop_stone_wall.glb", Vector3(4.0, 0, z), PI * 0.5)
		_solid(Vector3(0.44, 3.12, 2.0), Vector3(4.0, 1.56, z))
	# Muka utara: modul sudut di kedua ujung, bukaan tengah 3,2 m,
	# dua pilar batu dan kepala dinding di atasnya ala kusen kit.
	for sx in [-3.0, 3.0]:
		_piece("kitmodels/shop_stone_wall.glb", Vector3(sx, 0, -3.0), 0.0)
		_solid(Vector3(2.0, 3.12, 0.44), Vector3(sx, 1.56, -3.0))
	var stone := _stone()
	for sx in [-1.85, 1.85]:
		_box_mesh(Vector3(0.5, 3.12, 0.71), Vector3(sx, 1.56, -3.0), stone)
		_solid(Vector3(0.5, 3.12, 0.71), Vector3(sx, 1.56, -3.0))
	_box_mesh(Vector3(4.2, 0.98, 0.71), Vector3(0, 2.63, -3.0), stone)
	_solid(Vector3(4.2, 0.98, 0.71), Vector3(0, 2.63, -3.0))
	# Tiang sudut kayu di empat penjuru.
	for sx in [-4.0, 4.0]:
		for sz in [-3.0, 3.0]:
			_piece("kitmodels/shop_corner_exterior_wood.glb", Vector3(sx, 0.0, sz), _corner_rot(sx, sz))
	# Atap genteng 6x8 diputar 90 derajat (punggung timur-barat),
	# gable brick6 di kedua ujung dan strip plester menyegel lerengnya.
	_piece("kitmodels/shop_roof_roundtiles_6x8.glb", Vector3(0, 3.12, 0), PI * 0.5)
	_piece("kitmodels/shop_roof_front_brick6.glb", Vector3(3.95, 3.07, 0), PI * 0.5)
	_piece("kitmodels/shop_roof_front_brick6.glb", Vector3(-3.95, 3.07, 0), -PI * 0.5)
	var strip_mat := _mat(Color(0.85, 0.79, 0.71), 0.95)
	for gx in [3.95, -3.95]:
		for sgn in [1.0, -1.0]:
			var strip := MeshInstance3D.new()
			strip.name = "GarasiGableStrip"
			var bm := BoxMesh.new()
			bm.size = Vector3(0.3, 0.34, 2.3)
			strip.mesh = bm
			strip.material_override = strip_mat
			strip.position = Vector3(gx, 4.05, sgn * 1.6)
			strip.rotation.x = sgn * 0.94
			add_child(strip)
	# Papan nama di atas bukaan.
	_box_mesh(Vector3(1.7, 0.42, 0.07), Vector3(0, 2.45, -3.42), _timber())
	# Pagar samping dari tembok garasi ke belakang petak.
	_fence_run(Vector2(-4.6, 3.4), Vector2(-4.6, 6.4), PI * 0.5)
	_fence_run(Vector2(4.6, 3.4), Vector2(4.6, 6.4), -PI * 0.5)
	_fence_run(Vector2(-4.6, 6.4), Vector2(4.6, 6.4), 0.0)


func _corner_rot(sx: float, sz: float) -> float:
	if sx > 0.0:
		return PI * 0.5 if sz > 0.0 else PI
	return 0.0 if sz > 0.0 else -PI * 0.5


func _fence_run(a: Vector2, b: Vector2, rot: float) -> void:
	var len := a.distance_to(b)
	if len < 0.4:
		return
	var dir := (b - a) / len
	var n := maxi(1, int(ceil(len / 2.06)))
	var step := len / float(n)
	for i in n:
		var at2 := a + dir * (step * (float(i) + 0.5))
		_piece("kitmodels/shop_fence.glb", Vector3(at2.x, -0.08, at2.y), rot)
	_fence_runs.append([a, b])


# ---------------------------------------------------------------------- car --
## Mobil mainan low-poly dari primitif: badan bawah, kabin dengan
## pita kaca, atap, empat roda silinder, bemper, grille, lampu depan
## menyala redup dan spion. Menghadap -z (hidung ke pintu garasi).
func _car() -> void:
	var car_pos := Vector3(0, 0, 0.35) # pusat mobil di lantai garasi
	var body_mat := _mat(Color(0.15, 0.42, 0.46), 0.35, 0.15)
	var glass_mat := _mat(Color(0.07, 0.10, 0.15), 0.15, 0.35)
	var dark_mat := _mat(Color(0.10, 0.10, 0.11), 0.85)
	var hub_mat := _mat(Color(0.72, 0.72, 0.74), 0.4, 0.4)
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(0.95, 0.88, 0.62)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(0.9, 0.8, 0.5)
	lamp_mat.emission_energy_multiplier = 0.7
	var parts := [
		[Vector3(1.78, 0.62, 4.35), Vector3(0, 0.62, 0), body_mat],
		[Vector3(1.62, 0.34, 2.15), Vector3(0, 1.08, 0.3), body_mat],
		[Vector3(1.66, 0.42, 2.0), Vector3(0, 1.36, 0.3), glass_mat],
		[Vector3(1.58, 0.07, 1.85), Vector3(0, 1.60, 0.3), body_mat],
		[Vector3(1.8, 0.18, 0.18), Vector3(0, 0.45, -2.25), dark_mat],
		[Vector3(1.8, 0.18, 0.18), Vector3(0, 0.45, 2.25), dark_mat],
		[Vector3(0.92, 0.2, 0.06), Vector3(0, 0.66, -2.19), dark_mat],
		[Vector3(0.34, 0.16, 0.06), Vector3(-0.62, 0.74, -2.19), lamp_mat],
		[Vector3(0.34, 0.16, 0.06), Vector3(0.62, 0.74, -2.19), lamp_mat],
		[Vector3(0.3, 0.14, 0.05), Vector3(-0.62, 0.74, 2.19), _mat(Color(0.55, 0.12, 0.10), 0.3)],
		[Vector3(0.3, 0.14, 0.05), Vector3(0.62, 0.74, 2.19), _mat(Color(0.55, 0.12, 0.10), 0.3)],
		[Vector3(0.16, 0.1, 0.24), Vector3(-0.96, 1.28, -0.72), body_mat],
		[Vector3(0.16, 0.1, 0.24), Vector3(0.96, 1.28, -0.72), body_mat],
		[Vector3(0.52, 0.16, 0.04), Vector3(0, 0.58, 2.36), _mat(Color(0.9, 0.9, 0.88), 0.5)],
	]
	for entry in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = entry[0]
		mi.mesh = bm
		mi.material_override = entry[2]
		mi.position = car_pos + entry[1]
		add_child(mi)
	for wx in [-0.84, 0.84]:
		for wz in [-1.45, 1.45]:
			var wheel := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.33
			cyl.bottom_radius = 0.33
			cyl.height = 0.24
			wheel.mesh = cyl
			wheel.material_override = dark_mat
			wheel.position = car_pos + Vector3(wx, 0.33, wz)
			wheel.rotation.z = PI * 0.5
			add_child(wheel)
			var hub := MeshInstance3D.new()
			var hc := CylinderMesh.new()
			hc.top_radius = 0.16
			hc.bottom_radius = 0.16
			hc.height = 0.26
			hub.mesh = hc
			hub.material_override = hub_mat
			hub.position = wheel.position
			hub.rotation.z = PI * 0.5
			add_child(hub)
	# Tumbukan mobil: satu kotak badan dan satu kotak kabin.
	_solid(Vector3(1.82, 1.05, 4.45), car_pos + Vector3(0, 0.85, 0))
	_solid(Vector3(1.68, 0.72, 2.1), car_pos + Vector3(0, 1.35, 0.3))


# ----------------------------------------------------------------- contents --
func _contents() -> void:
	# Meja kerja di dinding barat (membujur ke selatan) supaya tidak
	# bertabrakan dengan buritan mobil yang parkir di tengah, peti dan
	# barel di sudut belakang, rak botol di dinding belakang dan ban
	# serep bersandar di kanan.
	_piece("shophouse/table_large.glb", Vector3(-3.25, 0.0, 0.6), PI * 0.5)
	_solid(Vector3(1.1, 0.81, 2.85), Vector3(-3.25, 0.4, 0.6))
	_piece("shophouse/crate_wooden.glb", Vector3(3.3, 0.07, 2.3), 0.2)
	_solid(Vector3(1.08, 1.15, 1.1), Vector3(3.3, 0.58, 2.3))
	_piece("shophouse/barrel.glb", Vector3(-3.4, 0.0, 2.4))
	_solid_cyl(0.35, 0.9, Vector3(-3.4, 0.45, 2.4))
	_piece("shophouse/shelf_small_bottles.glb", Vector3(1.7, 1.75, 2.72), PI)
	_piece("shophouse/chest_wood.glb", Vector3(2.2, 0.02, 1.1), -0.4)
	_solid(Vector3(1.28, 0.72, 0.76), Vector3(2.2, 0.38, 1.1))
	var tyre := MeshInstance3D.new()
	tyre.name = "BanSerep"
	var tc := CylinderMesh.new()
	tc.top_radius = 0.33
	tc.bottom_radius = 0.33
	tc.height = 0.22
	tyre.mesh = tc
	tyre.material_override = _mat(Color(0.09, 0.09, 0.1), 0.9)
	tyre.position = Vector3(3.55, 0.34, 0.4)
	tyre.rotation.x = PI * 0.5 - 0.22
	add_child(tyre)


# ---------------------------------------------------------------- collision --
func _solid(size: Vector3, pos: Vector3, basis = null) -> void:
	var shape := CollisionShape3D.new()
	shape.name = "GarasiSolid"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	if basis != null:
		shape.transform = Transform3D(basis, pos)
	else:
		shape.position = pos
	_body.add_child(shape)


func _solid_cyl(radius: float, height: float, pos: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.name = "GarasiSolidCyl"
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = height
	shape.shape = cyl
	shape.position = pos
	_body.add_child(shape)


func _collide() -> void:
	for run in _fence_runs:
		var fa: Vector2 = run[0]
		var fb: Vector2 = run[1]
		var flen := fa.distance_to(fb)
		if flen < 0.3:
			continue
		var fmid := (fa + fb) * 0.5
		if is_equal_approx(fa.y, fb.y):
			_solid(Vector3(flen, 0.9, 0.16), Vector3(fmid.x, 0.37, fmid.y))
		else:
			_solid(Vector3(0.16, 0.9, flen), Vector3(fmid.x, 0.37, fmid.y))
