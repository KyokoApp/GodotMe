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

var world: Node3D = null
var spec: Dictionary = {}
var door_rot := 0.0			# putaran daun pintu waktu tertutup
var door_out := Vector3(0.0, 0.0, 1.0)	# arah keluar pintu, koordinat bangunan
var door_local := Vector3.ZERO		# tengah pintu, koordinat bangunan
var span_x := 8.0
var span_z := 8.0
var storeys := 1


func build(at: Vector3, what: Dictionary, node_world: Node3D) -> void:
	world = node_world
	spec = what
	span_x = float(what.get("w", 8))
	span_z = float(what.get("d", 8))
	storeys = int(what.get("storeys", 1))
	global_position = at
	name = "KitBuilding_" + String(what.get("name", "anon"))
	for course in storeys:
		_ring(course)
	_roof()
	_door()
	if bool(what.get("porch", false)):
		_porch()
	if bool(what.get("awning", false)):
		_awning()
	if bool(what.get("balcony", false)):
		_balcony()
	if bool(what.get("jetty", false)):
		_jetty()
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
	# seperempat ke arah dalam, supaya modulo tetap bertemu modul
	match side:
		"+z":
			return 0.0
		"-z":
			return PI
		"+x":
			return -PI * 0.5
		_:
			return PI * 0.5


func _front() -> String:
	return String(spec.get("door", "+z"))


func _along(side: String) -> float:
	return span_x if side in ["+z", "-z"] else span_z


## Titik sumbu dinding sisi ini: permukaan luarnya jatuh tepat pada garis denah,
## jadi tidak ada tembok yang menggantung di luar tapaknya sendiri.
func _out(side: String) -> float:
	var inset := (span_z if side in ["+z", "-z"] else span_x) * 0.5 - FACE
	return inset if side.ends_with("+") else -inset


func _at(side: String, t: float, y: float, lift := 0.0) -> Vector3:
	if side in ["+z", "-z"]:
		return Vector3(t, y, _out(side) + door_normal(side) * lift)
	return Vector3(_out(side) + door_normal(side) * lift, y, t)


## Vektor keluar (menjauhi bangunan) untuk sisi ini, dalam koordinat bangunan.
func door_normal(side: String) -> float:
	return 1.0 if side.ends_with("+") else -1.0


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
func _ring(course: int) -> void:
	var base := float(course) * WALL_H
	var door_side := _front()
	for side in ["+z", "-z", "+x", "-x"]:
		var rot := _side_rot(side)
		var n := _count(side)
		var mid := _mid(side)
		for i in n:
			var path := _wall_mesh()
			if side == door_side and course == 0 and i == mid:
				if not _has_door_module():
					continue # keluarganya tak punya: lubang dibiarkan, kusennya tetap ada
				path = _trim("door_flat") # tembok kit yang memang dipotong pintunya
			elif i == 0 or i == n - 1:
				pass # modul tepi: biarpun polos, ia yang menutup sambungan ke pojok
			elif i == mid and side == door_side:
				path = _trim("window_wide_flat") # susun di atas pintu jadi jendela
			elif n > 2 and course == 0:
				path = _trim("window_wide_flat")
			elif n > 2 and storeys > 1 and i % 2 == 1:
				path = _trim("window_wide_flat")
			_piece(path, _at(side, _slot(side, i), base), rot)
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
				   Vector3(-span_x * 0.5 + MOD * (float(ix) + 0.5), 0.04,
						   -span_z * 0.5 + MOD * (float(iz) + 0.5)))
			if is_player_house and tile != null:
				tile.name = "HouseWoodTile"


func _corner_rot(sx: float, sz: float) -> float:
	if sx > 0.0:
		return PI * 0.5 if sz > 0.0 else PI
	return 0.0 if sz > 0.0 else -PI * 0.5


func _roof() -> void:
	var y := float(storeys) * WALL_H
	var roof := String(spec.get("roof", "roundtiles_8x8"))
	_piece("kitmodels/shop_roof_%s.glb" % roof, Vector3(0.0, y, 0.0))
	if roof.contains("tower"):
		return # menara: atapnya sudah tutup sendiri, tidak ada jurai
	var gable := "brick8"
	if span_x <= 6.7:
		gable = "brick6"
	elif span_x <= 4.4:
		gable = "brick4"
	for side in ["+z", "-z"]:
		var z := span_z * 0.5 - 0.45
		_piece("kitmodels/shop_roof_front_%s.glb" % gable,
			   Vector3(0.0, y - 0.06, z if side == "+z" else -z), _side_rot(side))


# --------------------------------------------------------------------- door --
func _door() -> void:
	var side := _front()
	var rot := _side_rot(side)
	var at := _at(side, _slot(side, _mid(side)), 0.0)
	door_local = Vector3(at.x, 0.0, at.z)
	door_out = Vector3(0.0, 0.0, door_normal(side))
	door_rot = rot
	_piece("kitmodels/shop_doorframe_flat_wooddark.glb", at, rot)
	# tiap pintu depan punya jalan naik: dua paving kit di ambangnya, tinggi
	# lantainya sama dengan lantai dalam, jadi tidak ada bordes yang menggantung
	for i in [0, 1]:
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


# ----------------------------------------------------------------- dressing --
func _porch() -> void:
	# serambi kayu tiga papan di depan pintu, dengan dua tiang penyangga
	var side := _front()
	var rot := _side_rot(side)
	for i in [-1, 0, 1]:
		_piece("kitmodels/shop_floor_wooddark.glb",
			   _at(side, _slot(side, _mid(side)) + float(i) * MOD, -0.02) + door_out * 1.05, rot)
	for sgn in [-1.0, 1.0]:
		_piece("kitmodels/shop_prop_support.glb",
			   _at(side, _slot(side, _mid(side)) + sgn * 2.0, 0.0) + door_out * 1.95
			   + Vector3(0.0, 1.62, 0.0), rot)


func _awning() -> void:
	# kios: atap datar di atas tiang, persis menghadap jalan
	var side := _front()
	var rot := _side_rot(side)
	var t := _slot(side, _mid(side))
	for i in [-2, 0, 2]:
		_piece("kitmodels/shop_overhang_roof_plaster.glb",
			   _at(side, t + float(i), WALL_H - 0.34) + door_out * 1.00, rot)
		_piece("kitmodels/shop_prop_support.glb",
			   _at(side, t + float(i), 0.0) + door_out * 1.86 + Vector3(0.0, 1.66, 0.0), rot)


func _balcony() -> void:
	var side := _front()
	var rot := _side_rot(side)
	var t := _slot(side, _mid(side))
	for off in [-1.2, 1.2]:
		_piece("kitmodels/shop_balcony_simple_straight.glb",
			   _at(side, t + off, WALL_H - 0.14), rot)


func _jetty() -> void:
	# tingkat atas maju di atas jalan: modulo tembok yang memang dibuat menjorok
	var side := _front()
	var rot := _side_rot(side)
	for i in _count(side):
		_piece("kitmodels/shop_overhang_plaster_long.glb",
			   _at(side, _slot(side, i), WALL_H) + door_out * 0.30, rot)


func _chimney() -> void:
	_piece("kitmodels/shop_prop_chimney.glb",
		   Vector3(span_x * 0.5 - 1.4, float(storeys) * WALL_H - 0.24, -0.9))


func _crate(i: int) -> void:
	var side := _front()
	var rot := _side_rot(side)
	var off := _at(side, _slot(side, _mid(side)), 0.02) + door_out * 3.2 \
		+ Vector3(float(i) * 1.25 - 1.9, 0.0, 0.0).rotated(Vector3.UP, rot)
	_piece("kitmodels/shop_crate.glb", off, 0.4 * float(i))
	if i % 3 == 2:
		_piece("kitmodels/shop_crate.glb", off + Vector3(0.0, 1.08, 0.0), 0.4 * float(i) + 0.7)


func _wagon() -> void:
	_piece("kitmodels/shop_prop_wagon.glb",
		   Vector3(-span_x * 0.5 - 2.6, 0.02, -span_z * 0.5 + 1.8), PI * 0.5)


func _paddock() -> void:
	# pagar halaman: papan kit 2 m dengan gap di tengah buat jalan setapak
	var side := _front()
	var rot := _side_rot(side)
	var span := _along(side)
	var n := int(round(span / 2.0)) + 2
	for i in n:
		var t := -span * 0.5 - 2.0 + 2.0 * (float(i) + 0.5)
		if absf(t - _slot(side, _mid(side))) < 1.6:
			_piece("kitmodels/shop_gate.glb", _at(side, t, 0.0) + door_out * 3.2, rot)
		else:
			_piece("kitmodels/shop_fence.glb", _at(side, t, 0.0) + door_out * 3.2, rot)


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
			if side == door_side and course == 0:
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
				if side in ["+z", "-z"]:
					_add(body, Vector3(along, 1.05, DEEP), Vector3(0.0, WALL_H - 0.48, out))
				else:
					_add(body, Vector3(DEEP, 1.05, along), Vector3(out, WALL_H - 0.48, 0.0))
			elif side in ["+z", "-z"]:
				_add(body, Vector3(along, WALL_H, DEEP), Vector3(0.0, cy, out))
			else:
				_add(body, Vector3(DEEP, WALL_H, along), Vector3(out, cy, 0.0))
	# pelat lantainya ditenggelamkam: muka tanah di tapak ini 0,00 m, dan bibir
	# 10 cm di ambang pintu itu tembok bagi CharacterBody3D - di situ dia berhenti
	# mendadak di depan pintu rumahnya sendiri. Papan lantai kit yang kelihatan itu
	# memang tidak ber-tumbukan, sama seperti lantainya Kafe Lavender.
	_add(body, Vector3(span_x, 0.20, span_z), Vector3(0.0, -0.12, 0.0))


func _add(body: StaticBody3D, size: Vector3, pos: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.name = "KitWall"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = pos
	body.add_child(shape)
