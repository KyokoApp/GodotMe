extends Node3D
class_name TokoBuah
## Toko buah terbuka di selatan desa (0.5.144): panggung papan 10 x 6 m
## di bawah kanopi genteng yang terbuka ke utara, menghadap jalur
## selatan yang baru. Semua potongan dari kit yang sudah ada - ubin
## wooddark, tiang sudut, atap roundtiles 6x10 diputar supaya
## punggungnya membujur timur-barat, gable brick6 di kedua ujung -
## dan pajangannya dari aset buah yang sudah dicari sebelumnya
## (shophouse/farmcrate_apple, barrel_apples, farmcrate_carrot,
## crate_wooden): peti apel berjajar di atas meja konter, wortel di
## ujungnya, barel apel di kedua sudut depan, peti kayu bertumpuk di
## belakang. Tanah petaknya diratakan apron di Diorama jadi ubinnya
## tidak ditembus terrain; pelat tumbukan menyamai puncak ubin dan
## jalan papan di depan tengah menghubungkannya ke tanah apron.

var _world: Node3D = null
var _body: StaticBody3D = null
var _fence_runs: Array = [] # [Vector2, Vector2] in platform-local XZ


func build(world: Node3D, spec: Dictionary) -> void:
	_world = world
	global_position = Vector3(float(spec.at[0]), 0.0, float(spec.at[1]))
	name = "TokoBuah"
	_body = StaticBody3D.new()
	_body.name = "TokoCollision"
	add_child(_body)
	_platform_and_roof()
	_display()
	_dressing()
	_collide()


# ------------------------------------------------------------------ pieces --
func _piece(path: String, pos: Vector3, rot_y := 0.0) -> Node3D:
	var node: Node3D = _world.call("_load_model", path)
	if node == null:
		push_error("TokoBuah piece missing: " + path)
		return null
	node.position = pos
	node.rotation.y = rot_y
	add_child(node)
	return node


func _timber() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.30, 0.22, 0.16)
	mat.roughness = 0.9
	return mat


func _plaster() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.79, 0.71)
	mat.roughness = 0.95
	return mat


## Kotak visual (tanpa tumbukan sendiri; tumbukan selalu lewat _solid).
func _box_mesh(size: Vector3, pos: Vector3, mat: Material, rot_x := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.x = rot_x
	add_child(mi)
	return mi


# -------------------------------------------------------------------- shell --
func _platform_and_roof() -> void:
	# Panggung papan: ubin wooddark 2 m, puncak rata 0,00 seperti rumah.
	for ix in 5:
		for iz in 3:
			_piece("kitmodels/shop_floor_wooddark.glb",
				Vector3(-4.0 + float(ix) * 2.0, -0.01, -2.0 + float(iz) * 2.0))
	# Pelat tumbukan di puncak ubin, plus jalan papan masuk di depan tengah:
	# tanah apron di sekeliling panggung 8 cm di bawah puncak ubin, jadi
	# tanpa jalan ini bibir panggung adalah dinding kecil yang tak
	# bisa dipanjat controller seperti tangga 0,5.142 dulu.
	_solid(Vector3(10.0, 0.14, 6.0), Vector3(0, -0.07, 0))
	var ramp_basis := Basis(Vector3.RIGHT, -0.05)
	_box_mesh(Vector3(2.2, 0.09, 1.7), Vector3(0, -0.085, -3.78), _timber(), -0.05)
	_solid(Vector3(2.2, 0.09, 1.7), Vector3(0, -0.085, -3.78), ramp_basis)
	# Tiang sudut di empat penjuru dan dua tiang tengah di muka: kanopi
	# terbuka, tanpa dinding, supaya buah terlihat dari jalur.
	for sx in [-4.8, 4.8]:
		for sz in [-2.8, 2.8]:
			_piece("kitmodels/shop_corner_exterior_wood.glb",
				Vector3(sx, 0.0, sz), _corner_rot(sx, sz))
			_solid(Vector3(0.34, 3.0, 0.34), Vector3(sx, 1.5, sz))
	for sx in [-1.6, 1.6]:
		_piece("kitmodels/shop_corner_exterior_wood.glb", Vector3(sx, 0.0, -2.8))
		_solid(Vector3(0.34, 3.0, 0.34), Vector3(sx, 1.5, -2.8))
	# Balok keliling di kepala tiang, tempat atap bertumpu.
	var timber := _timber()
	_box_mesh(Vector3(9.9, 0.16, 0.16), Vector3(0, 2.95, -2.8), timber)
	_box_mesh(Vector3(9.9, 0.16, 0.16), Vector3(0, 2.95, 2.8), timber)
	for sx in [-4.8, 4.8]:
		_box_mesh(Vector3(0.16, 0.16, 5.9), Vector3(sx, 2.95, 0), timber)
	# Kanopi: satu potong genteng 6x10 diputar 90 derajat supaya
	# punggungnya membujur timur-barat (11,85 m) menaungi petak 10 x 6,
	# gable brick6 menutup segitiga di kedua ujung timur-barat.
	_piece("kitmodels/shop_roof_roundtiles_6x10.glb", Vector3(0, 3.12, 0), PI * 0.5)
	_piece("kitmodels/shop_roof_front_brick6.glb", Vector3(4.95, 3.07, 0), PI * 0.5)
	_piece("kitmodels/shop_roof_front_brick6.glb", Vector3(-4.95, 3.07, 0), -PI * 0.5)
	# Strip plester mengikuti lereng terakhir di kedua ujung gable,
	# menyegel celah cahaya antara kaki gable dan ujung atap.
	var strip_mat := _plaster()
	for gx in [4.95, -4.95]:
		for sgn in [1.0, -1.0]:
			var strip := _box_mesh(Vector3(0.3, 0.34, 2.3), Vector3(gx, 4.05, sgn * 1.6), strip_mat)
			strip.rotation.x = sgn * 0.94


func _corner_rot(sx: float, sz: float) -> float:
	if sx > 0.0:
		return PI * 0.5 if sz > 0.0 else PI
	return 0.0 if sz > 0.0 else -PI * 0.5


# ------------------------------------------------------------------ display --
func _display() -> void:
	# Dua meja konter di muka panggung, peti apel berjajar di atasnya
	# dan peti wortel di ujung luar masing-masing meja.
	for tx in [-2.35, 2.35]:
		_piece("shophouse/table_large.glb", Vector3(tx, 0.0, -1.85))
		_solid(Vector3(2.85, 0.81, 1.1), Vector3(tx, 0.4, -1.85))
		var carrot_side := -1.0 if tx < 0.0 else 1.0
		for off in [-0.85, 0.0, 0.85]:
			if signf(off) == carrot_side:
				_piece("shophouse/farmcrate_carrot.glb", Vector3(tx + off, 0.83, -1.85), 0.08 * off)
			else:
				_piece("shophouse/farmcrate_apple.glb", Vector3(tx + off, 0.83, -1.85), 0.1 * off)
	# Barel apel tegak di kedua sudut depan panggung.
	for sx in [-4.35, 4.35]:
		_piece("shophouse/barrel_apples.glb", Vector3(sx, 0.0, -2.3))
		_solid_cyl(0.35, 0.9, Vector3(sx, 0.45, -2.3))
	# Peti kayu bertumpuk di belakang kiri, bersama barel kosong dan
	# lemari simpan di belakang kanan dengan peti wortel di atasnya.
	_piece("shophouse/crate_wooden.glb", Vector3(-4.2, 0.07, 1.9), 0.3)
	_solid(Vector3(1.08, 1.15, 1.1), Vector3(-4.2, 0.58, 1.9))
	_piece("shophouse/crate_wooden.glb", Vector3(-4.12, 1.2, 1.95), 0.85)
	_solid(Vector3(1.08, 1.15, 1.1), Vector3(-4.12, 1.72, 1.95))
	_piece("shophouse/barrel.glb", Vector3(-3.0, 0.0, 2.2))
	_solid_cyl(0.35, 0.9, Vector3(-3.0, 0.45, 2.2))
	_piece("shophouse/cabinet.glb", Vector3(4.15, 0.0, 2.35), PI)
	_solid(Vector3(1.36, 1.0, 0.36), Vector3(4.15, 0.5, 2.35))
	_piece("shophouse/farmcrate_carrot.glb", Vector3(4.15, 1.0, 2.35), PI + 0.1)
	# Bangku pembeli di luar muka panggung, dua potong mengapit jalan
	# papan masuk; bangku kecil di dalam dekat konter timur.
	for bx in [-2.6, 2.6]:
		_piece("shophouse/bench.glb", Vector3(bx, -0.08, -3.9))
		_solid(Vector3(2.78, 0.53, 0.53), Vector3(bx, 0.19, -3.9))
	_piece("shophouse/stool.glb", Vector3(1.1, 0.0, -0.7))
	_solid_cyl(0.24, 0.59, Vector3(1.1, 0.3, -0.7))


func _dressing() -> void:
	# Rambatan di tiang muka: sulur kit menjuntai dari kepala tiang.
	_piece("kitmodels/shop_prop_vine1.glb", Vector3(-4.8, 2.95, -2.86), PI)
	_piece("kitmodels/shop_prop_vine2.glb", Vector3(4.8, 2.95, -2.86), PI)
	_piece("kitmodels/shop_prop_vine1.glb", Vector3(4.86, 2.95, 0.6), PI * 0.5)
	# Papan nama di mulut petak, menghadap jalur selatan.
	var timber := _timber()
	for sx in [-6.9, -5.5]:
		_box_mesh(Vector3(0.14, 2.5, 0.14), Vector3(sx, 1.17, -4.6), timber)
		_solid(Vector3(0.2, 2.5, 0.2), Vector3(sx, 1.17, -4.6))
	var board := _box_mesh(Vector3(1.9, 0.55, 0.07), Vector3(-6.2, 2.05, -4.6), timber)
	board.rotation.z = 0.03
	_piece("shophouse/farmcrate_apple.glb", Vector3(-6.2, 2.36, -4.6), 0.2)
	# Pagar petak: belakang penuh, sisi dari belakang sampai dekat
	# muka; muka tetap terbuka lebar dari jalur.
	_fence_run(Vector2(-6.2, 4.4), Vector2(6.2, 4.4), 0.0)
	_fence_run(Vector2(-6.2, 4.4), Vector2(-6.2, -3.2), PI * 0.5)
	_fence_run(Vector2(6.2, 4.4), Vector2(6.2, -3.2), -PI * 0.5)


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


# ---------------------------------------------------------------- collision --
func _solid(size: Vector3, pos: Vector3, basis = null) -> void:
	var shape := CollisionShape3D.new()
	shape.name = "TokoSolid"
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
	shape.name = "TokoSolidCyl"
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
