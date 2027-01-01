extends Node3D
class_name KitBuilding
## Satu bangunan desa - rumah, kios, pandai besi, gudang, menara - disusun dari
## potongan Medieval Village kit yang SUDAH ada di patch_kitmodels: tidak ada model
## baru, tidak ada yang di-scale. Semua jarak di file ini diukur dari profil potongan
## itu sendiri (dibaca langsung dari GLB-nya): tembok kit 2,00 m lebar dan 3,12 m
## tinggi dengan badan di -0,31 .. +0,09, atap roundtiles satu ukuran lebih lebar dari
## yang ditutupinya, penutup jurai di kepala tembok, tiang sudut di tiap pojok.
## ShopHouse.gd menyusun Kafe Lavender dengan cara yang sama, dan kafe memang tetap
## punya ShopHouse - file ini untuk tujuh tapak lainnya.

const WALL_H := 3.12	# satu susun tembok kit, terukur
const MOD := 2.0	# tembok kit datang dalam modulo 2 m
const FACE := 0.09	# permukaan luar tembok 0,09 m di depan titik asalnya
const DEEP := 0.40	# tebal badan tembok itu sendiri
const SOLID := 8
const STAIR_W := 1.68	# lebar tangga interior kit, terukur dari GLB-nya

var world: Node3D = null
var spec: Dictionary = {}
var door_rot := 0.0			# putaran daun pintu waktu tertutup
var door_out := Vector3(0.0, 0.0, 1.0)	# arah keluar pintu, koordinat bangunan
var door_local := Vector3.ZERO		# tengah pintu, koordinat bangunan
var span_x := 8.0
var span_z := 8.0
var storeys := 1
var _fence_runs: Array = [] # [Vector2, Vector2] yard fence segments, collided in _collide
var _plan: Dictionary = {}        # denah dari island.json (tools/house_plans.py)
var _plan_solids: Array = []      # [size, pos] partisi/tangga/pelat, ikut _collide
var _win_lifts: Dictionary = {}   # "lantai|sisi|tengah slot" -> 0,0 jendela / 0,56 servis


func build(at: Vector3, what: Dictionary, node_world: Node3D) -> void:
	world = node_world
	spec = what
	span_x = float(what.get("w", 8))
	span_z = float(what.get("d", 8))
	storeys = int(what.get("storeys", 1))
	_read_plan()
	global_position = at
	name = "KitBuilding_" + String(what.get("name", "anon"))
	for course in storeys:
		_ring(course)
	_posts_and_floor()
	_roof()
	_door()
	_plan_walls()
	_plan_stairs()
	if bool(what.get("balcony", false)):
		_balcony_door()
	if bool(what.get("porch", false)):
		_porch()
	if bool(what.get("awning", false)):
		_awning()
	if bool(what.get("balcony", false)):
		_balcony()
	if bool(what.get("chimney", false)):
		_chimney()
	for i in int(what.get("crates", 0)):
		_crate(i)
	if bool(what.get("wagon", false)):
		_wagon()
	if bool(what.get("paddock", false)):
		_paddock()
	_collide()


# ------------------------------------------------------------------ pieces --
func _piece(path: String, pos: Vector3, rot_y := 0.0) -> Node3D:
	var node: Node3D = world.call("_load_model", path)
	if node == null:
		push_error("KitBuilding piece missing: " + path)
		return null
	node.position = pos
	node.rotation.y = rot_y
	add_child(node)
	return node


func _side_rot(side: String) -> float:
	# convention ShopHouse: depan apa adanya, belakang setengah putaran, samping
	# seperempat ke arah LUAR, supaya muka modul (+z lokal, 0,09 m di depan
	# titik asal) menghadap keluar dan badannya jatuh ke dalam tapak. Modul
	# kit single-sided: arah hadap yang terbalik membuat dinding samping
	# timur tak terlihat dari luar sama sekali (0.5.138, penilaian HP).
	match side:
		"+z":
			return 0.0
		"-z":
			return PI
		"+x":
			return PI * 0.5
		_:
			return -PI * 0.5


func _front() -> String:
	return String(spec.get("door", "+z"))


func _along(side: String) -> float:
	return span_x if side in ["+z", "-z"] else span_z


## Titik sumbu dinding sisi ini: permukaan luarnya jatuh tepat pada garis denah,
## jadi tidak ada tembok yang menggantung di luar tapaknya sendiri.
## Tanda sisi adalah huruf pertama ("+z"/"-x"): ends_with("+") tidak pernah
## benar untuk string itu, dan selama itu sisi +z semua bangunan menumpuk
## di sisi -z - dinding selatan hilang, serambi pindah ke utara (0.5.138).
func _out(side: String) -> float:
	var inset := (span_z if side in ["+z", "-z"] else span_x) * 0.5 - FACE
	return inset if side.begins_with("+") else -inset


func _at(side: String, t: float, y: float, lift := 0.0) -> Vector3:
	if side in ["+z", "-z"]:
		return Vector3(t, y, _out(side) + door_normal(side) * lift)
	return Vector3(_out(side) + door_normal(side) * lift, y, t)


## Vektor keluar (menjauhi bangunan) untuk sisi ini, dalam koordinat bangunan.
func door_normal(side: String) -> float:
	return 1.0 if side.begins_with("+") else -1.0


func _wall_mesh() -> String:
	match String(spec.get("wall", "plaster")):
		# the kit ships no plain brick module - its brick family only makes
		# openings - so brick plots stand on stone and take their windows from the
		# uneven-brick trims, which is how the shop itself is put together
		"stone", "brick":
			return "kitmodels/shop_stone_wall.glb"
		"wood":
			return "kitmodels/shop_wood_wall.glb"
		_:
			return "kitmodels/shop_wall_plaster_straight.glb"


func _trim(kind: String) -> String:
	# pintu dan jendela sudah dipotong di keluarga plester / bata uneven ini
	if String(spec.get("wall", "plaster")) == "brick":
		return "kitmodels/shop_wall_unevenbrick_%s.glb" % kind
	return "kitmodels/shop_wall_plaster_%s.glb" % kind


func _count(side: String) -> int:
	return maxi(2, int(round(_along(side) / MOD)))


func _slot(side: String, i: int) -> float:
	return -_along(side) * 0.5 + MOD * (float(i) + 0.5)


func _mid(side: String) -> int:
	var n := _count(side)
	return n / 2 if n % 2 == 1 else n / 2 - 1

## Tengah modul tempat daun pintu berdiri: titik nol tapak kalau jumlah modul
## sisi itu ganjil, setengah modul ke kiri kalau genap. Kusen kit memang duduk
## di situ, jadi lubang di tembok tabrakan pun ikut ke situ, bukan ke tengah.
func _door_t(side: String) -> float:
	return _slot(side, _mid(side))
## Keluarga tembok yang ikut dipotong pintunya di paket kit ini: plester dan
## bata uneven - sama seperti yang dipakai ShopHouse menyusun depan kafedenya.
## Kayu dan batu hanya punya tembok polos, jadi pintunya lubang plus kusen kit.
func _has_door_module() -> bool:
	return String(spec.get("wall", "plaster")) in ["plaster", "brick"]

# -------------------------------------------------------------------- shell --
## Denah datang dari island.json apa adanya (tools/house_plans.py): ruangan,
## dinding dalam, bukaan, jendela per ruangan, tangga. Builder tidak menggambar
## denah sendiri - ia hanya menyusun potongan kit sesuai denah itu, sama seperti
## ia menyusun dinding luar dari denah tapaknya.
func _read_plan() -> void:
	var raw: Variant = spec.get("plan", null)
	_plan = raw if raw is Dictionary else {}
	_plan_solids = []
	_win_lifts = {}
	var levels: Array = _plan.get("levels", []) if not _plan.is_empty() else []
	for lv in levels.size():
		for win in levels[lv].get("windows", []):
			var lift := 0.56 if bool(win.get("service", false)) else 0.0
			var key := "%d|%s|%.2f" % [lv, String(win.get("side", "")), float(win.get("at", 0.0))]
			_win_lifts[key] = lift


## -1 = tanpa jendela; selain itu tinggi angkat unitnya (0 biasa, 0,56 servis
## supaya ambangnya di 1,50 m seperti kamar mandi/gudang pada umumnya).
func _plan_window(course: int, side: String, t: float) -> float:
	return float(_win_lifts.get("%d|%s|%.2f" % [course, side, t], -1.0))


func _partition_mat() -> Material:
	return _family_mat()


func _ring(course: int) -> void:
	# Every slot gets its module: no slot is ever left empty, so no wall can
	# be missing. Window slots keep the straight module and take a framed,
	# glazed unit on the face instead of the kit window module's open hole
	# (0.5.138: windows were holes to the sky). Wood and stone have no door
	# module in the kit, so their doorway slot stays open here and _door()
	# dresses it with a same-family surround, frame and leaf.
	var base := float(course) * WALL_H
	var door_side := _front()
	for side in ["+z", "-z", "+x", "-x"]:
		var rot := _side_rot(side)
		var n := _count(side)
		var mid := _mid(side)
		for i in n:
			var is_door: bool = side == door_side and course == 0 and i == mid
			# balkonnya punya pintu sendiri di lantai satu, di slot yang sama
			# dengan pintu depan: tanpa itu balkon hanya bisa dicapai lewat
			# jendela palsu di dinding padat (0.5.141 dan sebelumnya)
			var is_balcony_door: bool = side == door_side and course == 1 and i == mid and bool(spec.get("balcony", false))
			if (is_door or is_balcony_door) and _has_door_module():
				_piece(_trim("door_flat"), _at(side, _slot(side, i), base), rot)
			elif is_door or is_balcony_door:
				pass # keluarganya tak punya modul pintu: surround menyusul
			else:
				_piece(_wall_mesh(), _at(side, _slot(side, i), base), rot)
				var lift := _plan_window(course, side, _slot(side, i))
				if lift < 0.0 and _plan.is_empty() and _wants_window(course, side, i, n, mid):
					lift = 0.0 # denah lama tanpa plan: pola jendela lama
				if lift >= 0.0:
					_window_unit(_at(side, _slot(side, i), base), rot, lift)


func _wants_window(course: int, side: String, i: int, n: int, mid: int) -> bool:
	if i == 0 or i == n - 1:
		return false # modul tepi tetap polos di bawah tiang sudut
	if course == 0:
		return n > 2
	if side == _front() and i == mid:
		return true # susun di atas pintu depan jadi jendela
	return storeys > 1 and i % 2 == 1


func _posts_and_floor() -> void:
	# corner posts once per level and the floor tiles once: building these
	# inside _ring duplicated them once per course (same place, z-fighting)
	for sx in [-span_x * 0.5, span_x * 0.5]:
		for sz in [-span_z * 0.5, span_z * 0.5]:
			for lvl in storeys:
				_piece("kitmodels/shop_corner_exterior_wood.glb",
					   Vector3(sx, float(lvl) * WALL_H, sz), _corner_rot(sx, sz))
	# lantai rumah memakai ubin papan wooddark MegaKit yang sama seperti dulu;
	# ubinnya dinamai supaya ContentSmoke bisa menemukannya (find_child
	# "HouseWoodTile") dan memastikan lantai itu memang ada
	var is_player_house := bool(spec.get("player", false))
	for ix in int(round(span_x / MOD)):
		for iz in int(round(span_z / MOD)):
			var tile := _piece("kitmodels/shop_floor_wooddark.glb",
				   Vector3(-span_x * 0.5 + MOD * (float(ix) + 0.5), -0.01,
						   -span_z * 0.5 + MOD * (float(iz) + 0.5)))
			if is_player_house and tile != null:
				tile.name = "HouseWoodTile"


# ------------------------------------------------------------ carpentry bits --
func _timber_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.30, 0.22, 0.16)
	mat.roughness = 0.9
	return mat


func _family_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	match String(spec.get("wall", "plaster")):
		"wood":
			mat.albedo_color = Color(0.45, 0.34, 0.26)
		"stone":
			mat.albedo_color = Color(0.52, 0.50, 0.47)
		"brick":
			mat.albedo_color = Color(0.60, 0.44, 0.35)
		_:
			mat.albedo_color = Color(0.85, 0.79, 0.71)
	mat.roughness = 0.95
	return mat


func _box(parent: Node, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## A framed, glazed window mounted on the wall face (module local +z 0.09):
## dark reveal, glass, timber frame and muntins, sill. Never a hole: the
## straight wall module stays solid behind it on every family.
func _window_unit(at: Vector3, rot: float, lift := 0.0) -> void:
	var unit := Node3D.new()
	unit.name = "WindowUnit"
	unit.position = Vector3(at.x, at.y + lift, at.z)
	unit.rotation.y = rot
	add_child(unit)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.09, 0.11, 0.14)
	dark.roughness = 0.35
	dark.metallic = 0.25
	var glass_mat := StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.55, 0.72, 0.85, 0.35)
	glass_mat.roughness = 0.08
	glass_mat.metallic = 0.1
	var timber := _timber_mat()
	# the reveal is planted deep through the wall (z -0.17..0.17): the stone
	# module face sits at local 0.0, not +0.09 like plaster and wood, and a
	# shallow unit sank behind it - only the muntin showed (0.5.138 HP pass)
	_box(unit, Vector3(1.36, 1.46, 0.34), Vector3(0, 1.73, 0.0), dark)
	_box(unit, Vector3(1.22, 1.32, 0.02), Vector3(0, 1.73, 0.19), glass_mat)
	for sx in [-0.68, 0.68]:
		_box(unit, Vector3(0.12, 1.58, 0.07), Vector3(sx, 1.73, 0.21), timber)
	for sy in [0.94, 2.52]:
		_box(unit, Vector3(1.48, 0.12, 0.07), Vector3(0, sy, 0.21), timber)
	_box(unit, Vector3(0.055, 1.32, 0.03), Vector3(0, 1.73, 0.21), timber)
	_box(unit, Vector3(1.22, 0.055, 0.03), Vector3(0, 1.73, 0.21), timber)
	_box(unit, Vector3(1.56, 0.09, 0.22), Vector3(0, 0.885, 0.20), timber)


## Doorway surround for the wood and stone families, which ship no door
## module: two piers and a lintel of the same family fill the 2 m slot
## around a 1.24 m opening, the kit frame and leaf sit in it.
func _door_surround(at: Vector3, rot: float) -> void:
	var hold := Node3D.new()
	hold.name = "DoorSurround"
	hold.position = at
	hold.rotation.y = rot
	add_child(hold)
	var mat := _family_mat()
	for sx in [-0.845, 0.845]:
		_box(hold, Vector3(0.45, WALL_H, 0.71), Vector3(sx, WALL_H * 0.5, -0.16), mat)
	_box(hold, Vector3(2.14, WALL_H - 2.14, 0.71), Vector3(0, (WALL_H + 2.14) * 0.5, -0.16), mat)


func _corner_rot(sx: float, sz: float) -> float:
	if sx > 0.0:
		return PI * 0.5 if sz > 0.0 else PI
	return 0.0 if sz > 0.0 else -PI * 0.5


## Inti lonceng menara: frustum persegi mengikuti tiang GLB yang menyempit
## dari sudut (±1,19 ; ±1,08) di y+2,90 ke (±0,31) di y+4,70, terukur dari
## simpulnya. Kotak inti lama selebar 1,66 m menyisakan celah langit di
## sudut bawah lonceng dan ditembus tiang yang menyempit di bagian atas.
func _lantern_core(base_y: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.20, 0.25)
	mat.roughness = 0.28
	mat.metallic = 0.2
	var y0 := base_y + 2.90
	var y1 := base_y + 4.72
	var b := Vector2(1.10, 1.00)
	var t := Vector2(0.40, 0.36)
	var bb := [Vector3(-b.x, y0, -b.y), Vector3(b.x, y0, -b.y), Vector3(b.x, y0, b.y), Vector3(-b.x, y0, b.y)]
	var tt := [Vector3(-t.x, y1, -t.y), Vector3(t.x, y1, -t.y), Vector3(t.x, y1, t.y), Vector3(-t.x, y1, t.y)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := [[3, 2], [0, 3], [2, 1], [1, 0]]
	for f in faces:
		var p0: Vector3 = bb[f[0]]
		var p1: Vector3 = bb[f[1]]
		var p2: Vector3 = tt[f[1]]
		var p3: Vector3 = tt[f[0]]
		for v in [p0, p1, p2, p0, p2, p3]:
			st.add_vertex(v)
	for v in [tt[0], tt[2], tt[1], tt[0], tt[3], tt[2], bb[0], bb[1], bb[2], bb[0], bb[2], bb[3]]:
		st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "LanternCore"
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)

func _roof() -> void:
	var y := float(storeys) * WALL_H
	var roof := String(spec.get("roof", "roundtiles_8x8"))
	var rot90 := bool(spec.get("roof_rot", false))
	_piece("kitmodels/shop_roof_%s.glb" % roof, Vector3(0.0, y, 0.0), PI * 0.5 if rot90 else 0.0)
	if roof.contains("tower"):
		_lantern_core(y)
		return
	var gable := "brick8"
	var half_w := 4.26
	var rise := 5.31
	if rot90 or span_x <= 6.7:
		# gudang's roof is turned: its gable ends span the 6 m depth (brick6)
		gable = "brick6"
		half_w = 3.35
		rise = 4.38
	var strip_mat := _family_mat()
	var slope := sqrt(half_w * half_w + rise * rise)
	var ang := atan2(rise, half_w)
	for end in [1.0, -1.0]:
		var hold := Node3D.new()
		hold.name = "GableEnd"
		if rot90:
			hold.position = Vector3(end * (span_x * 0.5 - 0.45), y - 0.05, 0.0)
			hold.rotation.y = PI * 0.5 if end > 0.0 else -PI * 0.5
		else:
			hold.position = Vector3(0.0, y - 0.05, end * (span_z * 0.5 - 0.45))
			hold.rotation.y = 0.0 if end > 0.0 else PI
		add_child(hold)
		var piece: Node3D = world.call("_load_model", "kitmodels/shop_roof_front_%s.glb" % gable)
		if piece != null:
			hold.add_child(piece)
		# Kafe Lavender seals hers the same way: short strips along the last
		# stretch of each gable slope, flush with the gable wall, so the
		# daylight stripe between gable edge and roof underside is shut
		for sgn in [1.0, -1.0]:
			var strip := _box(hold, Vector3(slope * 0.30, 0.36, 0.30),
				Vector3(sgn * half_w * 0.85, rise * 0.15, 0.0), strip_mat)
			strip.rotation.z = -sgn * ang


# --------------------------------------------------------------------- door --
func _door() -> void:
	var side := _front()
	var rot := _side_rot(side)
	var at := _at(side, _slot(side, _mid(side)), 0.0)
	door_local = Vector3(at.x, 0.0, at.z)
	door_out = Vector3(0.0, 0.0, door_normal(side))
	door_rot = rot
	var out_vec := Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, rot)
	_piece("kitmodels/shop_doorframe_flat_wooddark.glb", at + out_vec * 0.08, rot)
	if not _has_door_module():
		_door_surround(at, rot)
	# tiap pintu depan punya jalan naik: dua paving kit di ambangnya, tinggi
	# lantainya sama dengan lantai dalam, jadi tidak ada bordes yang menggantung;
	# rumah berserambi memakai lantai serambinya sendiri untuk paving pertama
	var from := 0 if bool(spec.get("porch", false)) else 1
	for i in range(from, 2):
		_piece("kitmodels/shop_floor_brick.glb",
			   at + door_out * (0.95 + 1.9 * float(i)) + Vector3(0.0, -0.02, 0.0), rot)
	if bool(spec.get("player", false)):
		# pintu rumah: engsel di kusen kiri, DIPUTAR World.gd lewat _door_pivot
		# seperti daun pintu lama - yang berubah cuma hadapnya
		var pivot := Node3D.new()
		pivot.name = "FrontDoorPivot"
		pivot.position = at + Vector3(-0.58, 0.0, 0.0).rotated(Vector3.UP, rot)
		pivot.rotation.y = rot
		add_child(pivot)
		# daun pintinya pintu kit juga, engsel di tepi kiri seperti Kafe Lavender:
		# titik asal modelnya sudah di engsel, jadi ia cukup digeser 0,04 m
		# dimuat langsung ke engsel: add_child tidak memindahkan node yang sudah
		# punya induk, jadi _piece (yang menempel ke bangunan) tidak dipakai di sini
		var leaf: Node3D = world.call("_load_model", "kitmodels/shop_door_2_flat.glb")
		if leaf != null:
			leaf.name = "FrontDoorLeaf"
			leaf.position = Vector3(0.04, 0.0, 0.0)
			pivot.add_child(leaf)
		var body := StaticBody3D.new()
		body.name = "FrontDoorCollision"
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var sbox := BoxShape3D.new()
		sbox.size = Vector3(1.12, 2.10, 0.14)
		shape.shape = sbox
		shape.position = Vector3(0.58, 1.06, 0.0)
		body.add_child(shape)
		pivot.add_child(body)
	else:
		# every other plot gets the same kit leaf, shut: an open doorway into
		# a hollow shell is the exposure the owner saw in 0.5.138
		var shut: Node3D = world.call("_load_model", "kitmodels/shop_door_2_flat.glb")
		if shut != null:
			shut.name = "DoorLeaf"
			shut.position = at + Vector3(-0.56, 0.0, 0.08).rotated(Vector3.UP, rot)
			shut.rotation.y = rot
			add_child(shut)


## Pintu balkon untuk keluarga tanpa modul pintu (menara batu): surround
## dan daun tertutup di lantai satu. Keluarga plester/bata uneven sudah
## dapat modul pintunya di _ring, sama seperti pintu depan.
func _balcony_door() -> void:
	if _has_door_module():
		return
	var side := _front()
	var rot := _side_rot(side)
	var at := _at(side, _slot(side, _mid(side)), WALL_H)
	_door_surround(at, rot)
	var shut: Node3D = world.call("_load_model", "kitmodels/shop_door_2_flat.glb")
	if shut != null:
		shut.name = "BalconyDoorLeaf"
		shut.position = at + Vector3(-0.56, 0.0, 0.08).rotated(Vector3.UP, rot)
		shut.rotation.y = rot
		add_child(shut)


## Dinding dalam dari denah: tiap persegi dinding dipotong oleh bukaan
## pintunya, sisanya papan penuh setinggi lantai, di atas bukaan ada
## kepala dinding 2,10 m ke atas. Segmennya ikut bertumbukan.
func _plan_walls() -> void:
	if _plan.is_empty():
		return
	var levels: Array = _plan.get("levels", [])
	var mat := _partition_mat()
	for course in mini(storeys, levels.size()):
		var base := float(course) * WALL_H
		var openings: Array = levels[course].get("openings", [])
		for wall in levels[course].get("walls", []):
			_build_partition(wall, openings, base, mat)


func _partition_box(along_x: bool, a0: float, a1: float, t0: float, t1: float, ybase: float, height: float, mat: Material) -> void:
	if a1 - a0 < 0.02 or height <= 0.01:
		return
	var size := Vector3(a1 - a0, height, t1 - t0) if along_x else Vector3(t1 - t0, height, a1 - a0)
	var pos: Vector3
	if along_x:
		pos = Vector3((a0 + a1) * 0.5, ybase + height * 0.5, (t0 + t1) * 0.5)
	else:
		pos = Vector3((t0 + t1) * 0.5, ybase + height * 0.5, (a0 + a1) * 0.5)
	_box(self, size, pos, mat)
	_plan_solids.append([size, pos])


func _build_partition(wall: Array, openings: Array, base: float, mat: Material) -> void:
	var x0 := float(wall[0])
	var z0 := float(wall[1])
	var x1 := float(wall[2])
	var z1 := float(wall[3])
	var along_x: bool = (x1 - x0) >= (z1 - z0)
	var a0 := x0 if along_x else z0
	var a1 := x1 if along_x else z1
	var cuts: Array = []
	for op in openings:
		var orc: Array = op["rect"]
		if along_x:
			if float(orc[3]) <= z0 or float(orc[1]) >= z1:
				continue
			cuts.append([maxf(a0, float(orc[0])), minf(a1, float(orc[2]))])
		else:
			if float(orc[2]) <= x0 or float(orc[0]) >= x1:
				continue
			cuts.append([maxf(a0, float(orc[1])), minf(a1, float(orc[3]))])
	for i in cuts.size():
		for j in range(i + 1, cuts.size()):
			if float(cuts[j][0]) < float(cuts[i][0]):
				var tmp: Array = cuts[i]
				cuts[i] = cuts[j]
				cuts[j] = tmp
	var t0v := z0 if along_x else x0
	var t1v := z1 if along_x else x1
	var cur := a0
	for c in cuts:
		if float(c[0]) > cur:
			_partition_box(along_x, cur, float(c[0]), t0v, t1v, base, WALL_H, mat)
		_partition_box(along_x, float(c[0]), float(c[1]), t0v, t1v, base + 2.1, WALL_H - 2.1, mat)
		cur = maxf(cur, float(c[1]))
	if cur < a1:
		_partition_box(along_x, cur, a1, t0v, t1v, base, WALL_H, mat)


## Tangga kit interior simple (jejak 4,62 m terukur dari GLB-nya, naik ke
## -z lokal) dipasang sesuai denah, anak tangganya dapat tumbukan sendiri
## supaya bisa dinaiki, dan lantai tingkat di atasnya adalah pelat dengan
## lubang tangga yang sama persis dengan jejak tangganya.
func _plan_stairs() -> void:
	if _plan.is_empty():
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.32, 0.23)
	mat.roughness = 0.9
	for st in _plan.get("stairs", []):
		var lv := int(st.get("level", 0))
		var base := float(lv) * WALL_H
		var origin: Array = st.get("origin", [0.0, 0.0])
		var rot_deg := float(st.get("rot", 0))
		_piece("kitmodels/shop_stair_interior_simple.glb",
			   Vector3(float(origin[0]), base, float(origin[1])), deg_to_rad(rot_deg))
		var width := float(st.get("width", STAIR_W))
		var risers := int(st.get("risers", 18))
		var rise := float(st.get("rise", 0.173))
		var going := float(st.get("going", 0.257))
		var dir := Vector2(0.0, -1.0).rotated(deg_to_rad(rot_deg))
		var run := float(risers) * going
		var rise_total := float(risers) * rise
		var yaw := deg_to_rad(rot_deg)
		var ang := atan2(rise_total, run)
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, ang)
		var slope_len := sqrt(run * run + rise_total * rise_total)
		var mid := Vector3(float(origin[0]), base, float(origin[1])) \
			+ Vector3(dir.x, 0.0, dir.y) * (run * 0.5) + Vector3(0.0, rise_total * 0.5, 0.0)
		var down_slope: Vector3 = basis * Vector3(0.0, 0.0, 1.0)
		var nrm: Vector3 = basis * Vector3.UP
		var centre := mid + down_slope * (going * 0.5) - nrm * 0.13
		_plan_solids.append([Vector3(width, 0.30, slope_len + going), centre, basis])
		_floor_slab(lv + 1, st.get("rect", []), mat)




func _floor_slab(course: int, void_rect: Array, mat: Material) -> void:
	if void_rect.size() < 4:
		return
	var ix := span_x * 0.5 - DEEP
	var iz := span_z * 0.5 - DEEP
	var vx0 := float(void_rect[0]) - 0.02
	var vz0 := float(void_rect[1]) - 0.02
	var vx1 := float(void_rect[2]) + 0.02
	var vz1 := float(void_rect[3]) + 0.02
	var y := float(course) * WALL_H - 0.06
	var pieces := [
		[-ix, -iz, ix, vz0], [-ix, vz1, ix, iz],
		[-ix, vz0, vx0, vz1], [vx1, vz0, ix, vz1]]
	for rc in pieces:
		var sx := float(rc[2]) - float(rc[0])
		var sz := float(rc[3]) - float(rc[1])
		if sx < 0.03 or sz < 0.03:
			continue
		var size := Vector3(sx, 0.12, sz)
		var pos := Vector3((float(rc[0]) + float(rc[2])) * 0.5, y, (float(rc[1]) + float(rc[3])) * 0.5)
		_box(self, size, pos, mat)
		_plan_solids.append([size, pos])


# ----------------------------------------------------------------- dressing --
func _porch() -> void:
	# serambi kayu tiga papan di depan pintu, atap papan di atas dua tiang
	# sudut kit yang berakar di tanah (ujung atas 2,58 m tepat di papan atap).
	# Tiang lama memakai shop_prop_support yang geometrinya mulai 1,21 m di
	# atas titik asalnya: digeser +1,62 ia melayang 2,8 m di udara (0.5.138).
	var side := _front()
	var rot := _side_rot(side)
	var t := _slot(side, _mid(side))
	for i in [-1, 0, 1]:
		_piece("kitmodels/shop_floor_wooddark.glb",
			   _at(side, t + float(i) * MOD, -0.02) + door_out * 1.05, rot)
		_piece("kitmodels/shop_overhang_roof_plaster.glb",
			   _at(side, t + float(i) * MOD, 2.72) + door_out * 1.05, rot)
	for sgn in [-1.0, 1.0]:
		_piece("kitmodels/shop_corner_exterior_wood.glb",
			   _at(side, t + sgn * 2.6, -0.42) + door_out * 1.95, rot)


func _awning() -> void:
	# kios: atap datar di atas tiang sudut kit yang berakar di tanah, ujungnya
	# tepat di bawah papan atap (2,46 m), persis menghadap jalan
	var side := _front()
	var rot := _side_rot(side)
	var t := _slot(side, _mid(side))
	for i in [-2, 0, 2]:
		_piece("kitmodels/shop_overhang_roof_plaster.glb",
			   _at(side, t + float(i), WALL_H - 0.34) + door_out * 1.00, rot)
	for i in [-2, 2]:
		_piece("kitmodels/shop_corner_exterior_wood.glb",
			   _at(side, t + float(i), -0.54) + door_out * 1.86, rot)


func _balcony() -> void:
	# dua potong balkon 2 m rapat berdampingan (offset lama +-1,2 menyisakan
	# celah 0,4 m di tengah), dijaga empat brace kayu dari dinding ke tepi luar
	var side := _front()
	var rot := _side_rot(side)
	var t := _slot(side, _mid(side))
	var hold := Node3D.new()
	hold.name = "Balcony"
	hold.position = _at(side, t, WALL_H - 0.14)
	hold.rotation.y = rot
	add_child(hold)
	var timber := _timber_mat()
	for off in [-1.0, 1.0]:
		var piece: Node3D = world.call("_load_model", "kitmodels/shop_balcony_simple_straight.glb")
		if piece != null:
			piece.position = Vector3(off, 0.0, 0.0)
			hold.add_child(piece)
		# potongan kit-nya hanya bidang pagar 1 m dari dinding: lantai
		# balkonnya papan sendiri yang tertanam ke muka dinding
		_box(hold, Vector3(2.0, 0.10, 1.24), Vector3(off, -0.06, 0.52), timber)
	for bx in [-1.8, -0.6, 0.6, 1.8]:
		var brace := _box(hold, Vector3(0.09, 1.35, 0.09), Vector3(bx, -0.48, 0.50), timber)
		brace.rotation.x = 0.77


func _chimney() -> void:
	# cerobong kit 3,18 m (terukur) berdiri di punggung atap: kakinya
	# ditanam 1,9 m di bawah puncak terukur atapnya, jadi ia muncul dari
	# kedua lereng dan puncaknya melewati bubungan. Penempatan lama di
	# dekat eave menembus lereng miring sebagai serpihan melayang.
	var rise_top := 6.0 if String(spec.get("roof", "")).contains("8x") else 4.89
	_piece("kitmodels/shop_prop_chimney.glb",
		   Vector3(0.0, float(storeys) * WALL_H + rise_top - 1.9, -0.9))


func _crate(i: int) -> void:
	# Peti halaman: di DALAM pagar, 2,0 m dari muka dinding, berjajar menjauh
	# dari jalur pintu. Dulu di 3,2 m persis di garis pagar depan - peti
	# menembus pagar dan daun gerbang, dan menutup jalan masuk (poin 4).
	var side := _front()
	var rot := _side_rot(side)
	var off := _at(side, _slot(side, _mid(side)), 0.02) + door_out * 2.0 \
		+ Vector3(-1.9 - float(i) * 1.25, 0.0, 0.0).rotated(Vector3.UP, rot)
	_piece("kitmodels/shop_crate.glb", off, 0.4 * float(i))
	if i % 3 == 2:
		_piece("kitmodels/shop_crate.glb", off + Vector3(0.0, 1.08, 0.0), 0.4 * float(i) + 0.7)


func _wagon() -> void:
	# Gerobak barat sejajar dinding (panjangnya ke z): badan 1,95 m muat di
	# halaman 3,2 m dengan ruang dari dinding dan dari pagar barat. Dulu
	# berputar 90 derajat: badannya menembus garis pagar (poin 4).
	_piece("kitmodels/shop_prop_wagon.glb",
		   Vector3(-span_x * 0.5 - 1.85, 0.02, -span_z * 0.5 + 2.3), 0.0)


func _paddock() -> void:
	# Pagar halaman penuh: satu pagar menempel mengelilingi halaman rumah
	# ini sendiri di keempat sisi, gap 2 m di depan pintu buat jalan setapak.
	# Margin per sisi dari denah (fence_m, dijepit Diorama antar-rumah):
	# rumah berdempetan tetap berpagar masing-masing, sisi yang menempel
	# dinding tetangga dilewati (poin 3). Daun gerbang kit tidak dipakai:
	# gap terbuka yang dilalui jalan, bukan panel pintu di tengah pagar.
	var fm: Array = spec.get("fence_m", [3.2, 3.2, 3.2, 3.2])
	var px := float(fm[0]); var nx := float(fm[1]); var pz := float(fm[2]); var nz := float(fm[3])
	var ex := span_x * 0.5 + px; var wx := -(span_x * 0.5 + nx)
	var south := span_z * 0.5 + pz; var north := -(span_z * 0.5 + nz)
	var front := _front(); var t := _door_t(front)
	match front:
		"+z":
			if pz > 0.0: _gap_run(Vector2(wx, south), Vector2(ex, south), t, 0.0)
			if nz > 0.0: _fence_run(Vector2(wx, north), Vector2(ex, north), PI)
		"-z":
			if nz > 0.0: _gap_run(Vector2(wx, north), Vector2(ex, north), t, PI)
			if pz > 0.0: _fence_run(Vector2(wx, south), Vector2(ex, south), 0.0)
		"+x":
			if px > 0.0: _gap_run(Vector2(ex, north), Vector2(ex, south), t, PI * 0.5)
			if nx > 0.0: _fence_run(Vector2(wx, north), Vector2(wx, south), -PI * 0.5)
		_:
			if nx > 0.0: _gap_run(Vector2(wx, north), Vector2(wx, south), t, -PI * 0.5)
			if px > 0.0: _fence_run(Vector2(ex, north), Vector2(ex, south), PI * 0.5)
	if px > 0.0 and front != "+x":
		_fence_run(Vector2(ex, north), Vector2(ex, south), PI * 0.5)
	if nx > 0.0 and front != "-x":
		_fence_run(Vector2(wx, north), Vector2(wx, south), -PI * 0.5)


## One straight run of fence pieces; the segment is kept for collision.
func _fence_run(a: Vector2, b: Vector2, rot: float) -> void:
	var len := a.distance_to(b)
	if len < 0.4:
		return
	var dir := (b - a) / len
	var n := maxi(1, int(ceil(len / 2.06)))
	var step := len / float(n)
	for i in n:
		var at2 := a + dir * (step * (float(i) + 0.5))
		_piece("kitmodels/shop_fence.glb", Vector3(at2.x, 0.0, at2.y), rot)
	_fence_runs.append([a, b])


## A front run with the gate gap (2 m centred on the door slot) left open.
func _gap_run(a: Vector2, b: Vector2, t: float, rot: float) -> void:
	var along_x := is_equal_approx(a.y, b.y)
	var door_at := Vector2(t, a.y) if along_x else Vector2(a.x, t)
	var dir := (b - a) / a.distance_to(b)
	var d := (door_at - a).length()
	if d - 1.0 > 0.4:
		_fence_run(a, a + dir * (d - 1.0), rot)
	if a.distance_to(b) - (d + 1.0) > 0.4:
		_fence_run(a + dir * (d + 1.0), b, rot)

# ---------------------------------------------------------------- collision --
func _collide() -> void:
	## Kotak per sisi per susun, bukan per papan: lebih ringan untuk HP, dan
	## lubang pintunya tetap lubang yang sama waktu diselesaikan mesin fisika.
	var body := StaticBody3D.new()
	body.name = "KitBuildingCollision"
	body.collision_layer = SOLID
	body.collision_mask = 0
	add_child(body)
	var door_side := _front()
	for course in storeys:
		var cy := float(course) * WALL_H + WALL_H * 0.5
		for side in ["+z", "-z", "+x", "-x"]:
			var along := _along(side) + DEEP
			var out := _out(side)
			var ground_door: bool = side == door_side and course == 0 and bool(spec.get("player", false))
			var balcony_gap: bool = side == door_side and course == 1 and bool(spec.get("balcony", false))
			if ground_door or balcony_gap:
				# dua tembok di kiri-kanan pintu, ambangnya tetap terbuka - dan
				# lubangnya di tengah modul tempat kusen kit berdiri (_door_t)
				var dt := _door_t(side)
				var edge := _along(side) * 0.5
				var left := (dt - 0.85) + edge
				var right := edge - (dt + 0.85)
				if side in ["+z", "-z"]:
					if left > 0.2:
						_add(body, Vector3(left, WALL_H, DEEP),
							Vector3(dt - 0.85 - left * 0.5, cy, out))
					if right > 0.2:
						_add(body, Vector3(right, WALL_H, DEEP),
							Vector3(dt + 0.85 + right * 0.5, cy, out))
				else:
					if left > 0.2:
						_add(body, Vector3(DEEP, WALL_H, left),
							Vector3(out, cy, dt - 0.85 - left * 0.5))
					if right > 0.2:
						_add(body, Vector3(DEEP, WALL_H, right),
							Vector3(out, cy, dt + 0.85 + right * 0.5))
				var hy := float(course) * WALL_H + WALL_H - 0.48
				if side in ["+z", "-z"]:
					_add(body, Vector3(along, 1.05, DEEP), Vector3(0.0, hy, out))
				else:
					_add(body, Vector3(DEEP, 1.05, along), Vector3(out, hy, 0.0))
				if course == 1:
					# daun balkon tertutup mengisi bukaannya
					if side in ["+z", "-z"]:
						_add(body, Vector3(1.24, 2.10, 0.16), Vector3(dt, float(course) * WALL_H + 1.05, out))
					else:
						_add(body, Vector3(0.16, 2.10, 1.24), Vector3(out, float(course) * WALL_H + 1.05, dt))
			elif side in ["+z", "-z"]:
				_add(body, Vector3(along, WALL_H, DEEP), Vector3(0.0, cy, out))
			else:
				_add(body, Vector3(DEEP, WALL_H, along), Vector3(out, cy, 0.0))
	# Pagar halaman: kotak per segmen lurus; gap di depan pintu tetap terbuka.
	for run in _fence_runs:
		var fa: Vector2 = run[0]; var fb: Vector2 = run[1]
		var flen := fa.distance_to(fb)
		if flen < 0.3:
			continue
		var fmid := (fa + fb) * 0.5
		if is_equal_approx(fa.y, fb.y):
			_add(body, Vector3(flen, 1.0, 0.16), Vector3(fmid.x, 0.5, fmid.y))
		else:
			_add(body, Vector3(0.16, 1.0, flen), Vector3(fmid.x, 0.5, fmid.y))
	# Denah: partisi dalam, anak tangga, dan pelat lantai tingkat dari plan.
	for entry in _plan_solids:
		if entry.size() > 2:
			_add(body, entry[0], entry[1], entry[2])
		else:
			_add(body, entry[0], entry[1])
	# Pelat lantainya rata dengan muka tanah tapak (0,00 m): ubin papan kit di
	# atasnya yang terlihat (atasnya kini juga 0,00), jadi kaki tidak
	# tenggelam ke papan dan tidak ada bibir di ambang pintu. Papan lantai
	# itu memang tidak ber-tumbukan, sama seperti lantainya Kafe Lavender.
	_add(body, Vector3(span_x, 0.20, span_z), Vector3(0.0, -0.10, 0.0))


func _add(body: StaticBody3D, size: Vector3, pos: Vector3, basis = null) -> void:
	var shape := CollisionShape3D.new()
	shape.name = "KitWall"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	if basis != null:
		shape.transform = Transform3D(basis, pos)
	else:
		shape.position = pos
	body.add_child(shape)
