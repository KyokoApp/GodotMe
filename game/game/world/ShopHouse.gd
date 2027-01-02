extends Node3D
class_name ShopHouse
## Kafe Lavender: the food-and-drink shophouse beside the house, built
## piece by piece from the Medieval Village kit (world/kitmodels, the same
## pieces the placement shop sells) and furnished from the Fantasy Props
## kit (world/shophouse/*.glb). Lavender the chibi NPC keeps the bar: she
## roams the room at her own GLB size, never scaled, and sells food and
## drink that mend Zhao on the spot (LavenderShop.gd).

const WEATHER_SCRIPT := preload("res://game/world/Weather.gd")
const VOICE_SCRIPT := preload("res://game/world/LavenderVoice.gd")
const CENTER := Vector2(37.22, 8.78) # east of the house, fronts in line on the street
const WALL_H := 3.12
const PANEL_SCRIPT := "res://game/world/LavenderShop.gd"

var _world: Node3D = null
var _body: StaticBody3D = null
var _door_pivot: Node3D = null
var _door_angle := 0.0
var _panel: Control = null
var _voice: Node = null

# Lavender, roaming.
var _lav: CharacterBody3D = null
var _lav_anim: AnimationPlayer = null
var _lav_target := Vector3.ZERO
var _lav_wait := 0.0
var _lav_walking := false
var _lav_face := 0.0
var _lav_stuck := 0.0
var _lav_i := 1
var _lav_last := Vector3.ZERO
const LAV_SPEED := 1.15
# Her round: behind the bar, out through the wide gap at its west
# end (counter shortened, bookcase tucked in the north-west corner,
# the north-west sofa table moved south so the lane stays open),
# down the west seats, to the door, up the east seats, and back.
# Every point keeps her capsule (r 0.3) clear of all furniture.
const LAV_LOOP: Array[Vector3] = [
	Vector3(-2.5, 0.0, -6.05), Vector3(2.1, 0.0, -6.05), Vector3(-2.5, 0.0, -6.05),
	Vector3(-3.85, 0.0, -5.95), Vector3(-3.25, 0.0, -5.5), Vector3(-3.2, 0.0, -3.4),
	Vector3(-2.3, 0.0, -1.8),
	Vector3(-2.3, 0.0, 0.0), Vector3(-2.3, 0.0, 3.6),
	Vector3(0.0, 0.0, 3.8), Vector3(0.0, 0.0, 5.9), Vector3(0.0, 0.0, 3.8),
	Vector3(2.3, 0.0, 4.4), Vector3(2.3, 0.0, -0.4), Vector3(0.0, 0.0, 0.4),
	Vector3(-2.3, 0.0, 0.0), Vector3(-2.3, 0.0, -1.8), Vector3(-3.2, 0.0, -3.4),
	Vector3(-3.25, 0.0, -5.5),
	Vector3(-3.85, 0.0, -5.95),
]


func build(world: Node3D) -> void:
	_world = world
	var ground_y: float = world.call("ground_at", CENTER)
	global_position = Vector3(CENTER.x, ground_y + 0.02, CENTER.y)
	# Berdempetan dengan rumah: tembok depan kafe jatuh tepat pada garis tembok
	# depan rumah (x 15,92) dan tembok selatannya menempel tembok utara rumah
	# (z 19,08) - dua bangunan, satu tembok bersama, satu hadap.
	rotation.y = 0.0 # Square to the street, like the house: both doors open on
	# facing east, up the brown lane: the doorstep corridor west of the house
	# stays free, so she can always walk in and out of her own front door.
	name = "ShopHouse"
	_body = StaticBody3D.new()
	_body.name = "ShopCollision"
	add_child(_body)
	_build_shell()
	_build_furniture()
	_build_terrace()
	_build_door()
	_build_lights()
	_build_lavender()
	_panel = Control.new()
	_panel.name = "LavenderPanel"
	_panel.set_script(load(PANEL_SCRIPT))
	var layer := CanvasLayer.new()
	layer.name = "LavenderLayer"
	layer.layer = 5
	add_child(layer)
	layer.add_child(_panel)
	_panel.set("shop", self)


func _piece(path: String, pos: Vector3, rot_y := 0.0) -> Node3D:
	var node: Node3D = _world.call("_load_model", path)
	if node == null:
		push_error("ShopHouse piece missing: " + path)
		return null
	node.position = pos
	node.rotation.y = rot_y
	add_child(node)
	return node


func _box(size: Vector3, pos: Vector3, box_name: String) -> void:
	var shape := CollisionShape3D.new()
	shape.name = box_name
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	shape.position = pos
	_body.add_child(shape)


func _cyl(radius: float, height: float, pos: Vector3, cyl_name: String) -> void:
	var shape := CollisionShape3D.new()
	shape.name = cyl_name
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	shape.shape = c
	shape.position = pos
	_body.add_child(shape)


func _wall(kind: String, pos: Vector3, rot_y := 0.0) -> void:
	_piece("kitmodels/shop_wall_plaster_%s.glb" % kind, pos, rot_y)
	if kind == "window_wide_flat":
		_piece("kitmodels/shop_window_wide_flat1.glb", pos + Vector3(0, 0, 0).rotated(Vector3.UP, rot_y) + Vector3(0, 0, -0.17).rotated(Vector3.UP, rot_y), rot_y)


func _build_shell() -> void:
	# Floors: dark wood inside, light wood on the terrace. The tile tops sit
	# at the node's own datum (local 0.00): the ground under the cafe is
	# carried down to a fixed apron in Diorama, and these tops stand clear
	# of it instead of level with the wandering bare ground (0.5.143).
	for ix in 5:
		for iz in 7:
			_piece("kitmodels/shop_floor_wooddark.glb", Vector3(-4.0 + ix * 2.0, -0.01, -6.0 + iz * 2.0))
	# Pelat lantai kafé: ubin di atasnya yang terlihat, pelatnya yang dipijak,
	# rata di puncak ubin - kaki tidak lagi menunggu terrain di bawah ubin
	# yang naik turun. Menutupi teras juga supaya ambang pintu rata.
	_box(Vector3(10.4, 0.12, 15.8), Vector3(0, -0.06, 0.6), "CafeFloor")
	# South wall (door at centre), wide windows flanking it on both sides:
	# the west end stood plain while the east had the only window, so the
	# front read lopsided from the street (HP, 0.5.144).
	_wall("window_wide_flat", Vector3(-4, 0, 7))
	_wall("straight", Vector3(-2, 0, 7))
	_wall("door_flat", Vector3(0, 0, 7))
	_wall("straight", Vector3(2, 0, 7))
	_wall("window_wide_flat", Vector3(4, 0, 7))
	# North wall behind the bar, one window over the bottles.
	_wall("straight", Vector3(-4, 0, -7), PI)
	_wall("straight", Vector3(-2, 0, -7), PI)
	_wall("window_wide_flat", Vector3(0, 0, -7), PI)
	_wall("straight", Vector3(2, 0, -7), PI)
	_wall("straight", Vector3(4, 0, -7), PI)
	# West and east walls: windows between the sofa sets.
	var side := ["straight", "window_wide_flat", "straight", "window_wide_flat", "straight", "window_wide_flat", "straight"]
	for i in 7:
		var z := -6.0 + i * 2.0
		_wall(side[i], Vector3(-5, 0, z), -PI * 0.5)
		_wall(side[i], Vector3(5, 0, z), PI * 0.5)
	# Corner posts outside, door frame at the entrance.
	for sx in [-5.0, 5.0]:
		for sz in [-7.0, 7.0]:
			_piece("kitmodels/shop_corner_exterior_wood.glb", Vector3(sx, 0.06, sz))
	_piece("kitmodels/shop_doorframe_flat_wooddark.glb", Vector3(0, 0, 7))
	# The one-piece round-tile roof over the 10 x 14 walls, closed at
	# both ends by the kit's brick gable fronts. Measured from the GLB
	# profiles, the fronts sit 0.65 m below the roof origin and their
	# slope then runs 0.2-0.6 m under the roof underside (the daylight
	# stripes); raising them 0.38 m beds their slope edge into the roof
	# underside along most of the gable, and the short plaster strips
	# below seal the last stretch toward the eaves. No slab hangs under
	# the roof any more: nothing crosses the room's airspace.
	_piece("kitmodels/shop_roof_roundtiles_8x14.glb", Vector3(0, WALL_H + 0.22, 0))
	_piece("kitmodels/shop_roof_front_brick8.glb", Vector3(0, WALL_H - 0.05, 7.06))
	_piece("kitmodels/shop_roof_front_brick8.glb", Vector3(0, WALL_H - 0.05, -7.06), PI)
	# Short plaster strips along the last stretch of each gable slope,
	# following the roof underside measured from the GLB (it falls
	# 1.22 m per metre toward the eaves, about 50.7 degrees), flush
	# with the gable wall so they read as wall, not as a floating board.
	var strip_mat := StandardMaterial3D.new()
	strip_mat.albedo_color = Color(0.85, 0.79, 0.71)
	strip_mat.roughness = 0.95
	var slope_ang := atan2(1.22, 1.0)
	for gz in [7.0, -7.0]:
		for sgn in [-1.0, 1.0]:
			var strip := MeshInstance3D.new()
			strip.name = "GableStrip"
			var bm := BoxMesh.new()
			bm.size = Vector3(1.9, 0.36, 0.3)
			strip.mesh = bm
			strip.material_override = strip_mat
			strip.position = Vector3(sgn * 4.0, 3.12, gz)
			strip.rotation.z = -sgn * slope_ang
			add_child(strip)
		# Apex fin: the brick8 fronts are 8.5 m wide on a 10 m gable and
		# their apex stops short of the roof underside, leaving a dark
		# slot under the ridge and open corners beside the strips.
		var fin := MeshInstance3D.new()
		fin.name = "GableFin"
		var fm := BoxMesh.new()
		fm.size = Vector3(0.7, 1.9, 0.28)
		fin.mesh = fm
		fin.material_override = strip_mat
		fin.position = Vector3(0, WALL_H + 4.95, gz)
		add_child(fin)
	# Wall collision: four runs, the south one split around the doorway.
	_box(Vector3(10.44, WALL_H, 0.44), Vector3(0, WALL_H * 0.5, -7), "WallNorth")
	_box(Vector3(0.44, WALL_H, 14.44), Vector3(-5, WALL_H * 0.5, 0), "WallWest")
	_box(Vector3(0.44, WALL_H, 14.44), Vector3(5, WALL_H * 0.5, 0), "WallEast")
	_box(Vector3(4.6, WALL_H, 0.44), Vector3(-2.92, WALL_H * 0.5, 7), "WallSouthL")
	_box(Vector3(4.6, WALL_H, 0.44), Vector3(2.92, WALL_H * 0.5, 7), "WallSouthR")
	_box(Vector3(1.24, WALL_H - 2.14, 0.44), Vector3(0, (WALL_H + 2.14) * 0.5, 7), "WallLintel")


func _furn(name: String, pos: Vector3, rot_y: float, size: Vector2, height: float) -> void:
	_piece("shophouse/%s.glb" % name, pos, rot_y)
	_box(Vector3(size.x, height, size.y), pos + Vector3(0, height * 0.5, 0), name)


func _furn_cyl(name: String, pos: Vector3, radius: float, height: float) -> void:
	_piece("shophouse/%s.glb" % name, pos, 0.0)
	_cyl(radius, height, pos + Vector3(0, height * 0.5, 0), name)


func _sofa_set(x: float, z: float, side: float, with_table := true) -> void:
	# Bench-sofa against the wall, its table in front of it.
	_piece("shophouse/bench.glb", Vector3(x, -0.02, z), PI * 0.5)
	_box(Vector3(0.53, 0.55, 2.78), Vector3(x, 0.255, z), "SofaBench")
	if with_table:
		_piece("shophouse/table_large.glb", Vector3(x + side * 1.17, -0.02, z), PI * 0.5)
		_box(Vector3(0.95, 0.82, 2.85), Vector3(x + side * 1.17, 0.39, z), "SofaTable")


func _build_furniture() -> void:
	# West wall: three sofa benches. The north-west set keeps only its
	# bench: its table stood in Lavender's lane out of the bar gap, so
	# that table now stands alone by the south-west wall.
	_sofa_set(-4.52, -3.6, 1.0, false)
	for z in [0.0, 3.6]:
		_sofa_set(-4.52, z, 1.0)
	_piece("shophouse/table_large.glb", Vector3(-3.35, -0.02, 5.2), PI * 0.5)
	_box(Vector3(0.95, 0.82, 2.85), Vector3(-3.35, 0.39, 5.2), "SofaTableSW")
	for z in [-3.6, 0.0]:
		_sofa_set(4.52, z, -1.0)
	# The L-sofa in the south-east corner with a crate for a side table.
	_piece("shophouse/bench.glb", Vector3(4.52, -0.02, 5.2), PI * 0.5)
	_box(Vector3(0.53, 0.55, 2.78), Vector3(4.52, 0.255, 5.2), "LSofaEast")
	_piece("shophouse/bench.glb", Vector3(3.35, -0.02, 6.42), 0.0)
	_box(Vector3(2.78, 0.55, 0.53), Vector3(3.35, 0.255, 6.42), "LSofaSouth")
	_furn("crate_wooden", Vector3(3.3, 0.03, 5.2), 0.3, Vector2(0.84, 0.91), 0.93)
	# The bar: four cabinets on a shortened counter (west end pulled
	# east so her gap out is wide), the fifth cabinet joins the back-bar
	# storage at the north-east corner. Bookcase tucked hard into the
	# north-west corner so the behind-bar corridor stays clear.
	_box(Vector3(5.7, 1.0, 0.4), Vector3(0.35, 0.48, -5.35), "BarCounter")
	for i in 4:
		_piece("shophouse/cabinet.glb", Vector3(-1.82 + i * 1.36, -0.02, -5.35))
	_piece("shophouse/cabinet.glb", Vector3(3.5, -0.02, -6.62))
	_box(Vector3(1.3, 1.1, 0.4), Vector3(3.5, 0.53, -6.62), "BackBarCabinet")
	for x in [-2.55, -0.85, 0.85, 2.55]:
		_furn_cyl("stool", Vector3(x, -0.02, -4.55), 0.25, 0.6)
	for x in [-2.3, 0.0, 2.3]:
		_piece("shophouse/shelf_small_bottles.glb", Vector3(x, 1.62, -6.6))
	_piece("shophouse/shelf_simple.glb", Vector3(-3.7, 1.95, -6.62))
	_piece("shophouse/shelf_simple.glb", Vector3(3.7, 1.95, -6.62))
	_piece("shophouse/bookcase_2.glb", Vector3(-4.62, -0.02, -6.72), 0.0)
	_box(Vector3(1.46, 2.54, 0.43), Vector3(-4.62, 1.25, -6.72), "Bookcase")
	# Storage, north-east: two chests, barrels and farm crates.
	_furn("chest_wood", Vector3(4.1, -0.02, -5.95), -0.5, Vector2(1.28, 0.76), 0.72)
	_furn("chest_wood", Vector3(4.35, -0.02, -6.5), 0.15, Vector2(1.28, 0.76), 0.72)
	_furn_cyl("barrel", Vector3(4.45, -0.02, -4.85), 0.36, 0.9)
	_piece("shophouse/barrel.glb", Vector3(3.75, -0.02, -5.15))
	_piece("shophouse/farmcrate_carrot.glb", Vector3(4.4, -0.02, -5.5))
	_furn_cyl("nightstand_shelf", Vector3(-4.35, -0.02, -4.6), 0.32, 1.22)
	# Candle stands flanking the bar.
	_piece("shophouse/candlestick_stand.glb", Vector3(-4.55, -0.02, -5.35))
	_piece("shophouse/candlestick_stand.glb", Vector3(3.55, -0.02, -4.35))


func _build_terrace() -> void:
	# Terasnya satu jalur papan saja: tembok depan kafe di z 15,8 dan tepi
	# jalan merah di z 18, jadi tidak ada papan, pagar, laras atau peti yang berdiri
	# di atas aspal. Yang dulu itu: pagar teras pada z 19,9 dan peti apel pada 19,2 -
	# tinggi 0,84 m dan 1,1 m - dan di sanalah dia berhenti dua belas meter dari
	# alun-alun waktu jalan kaki menyusuri jalan merah.
	for ix in 5:
		_piece("kitmodels/shop_floor_woodlight.glb", Vector3(-4.0 + ix * 2.0, -0.01, 7.4))
	# Pagar teras di tepi teras, celahnya di garis jalan masuk.
	for x in [-3.62, -1.55, 1.55, 3.62]:
		_piece("kitmodels/shop_fence.glb", Vector3(x, -0.01, 8.2))
		_box(Vector3(2.06, 0.84, 0.16), Vector3(x, 0.40, 8.2), "TerraceFenceS")
	for sx in [-5.0, 5.0]:
		_piece("kitmodels/shop_fence.glb", Vector3(sx, -0.01, 7.4), PI * 0.5)
		_box(Vector3(0.16, 0.84, 2.06), Vector3(sx, 0.40, 7.4), "TerraceFenceSide")
	# The fence gap stays open: no gate leaf to swing across the path.
	# Barang tunggu tamu: semuanya di atas papan teras, bukan di jalan.
	_furn_cyl("barrel_apples", Vector3(-3.7, -0.02, 7.2), 0.36, 0.9)
	_furn_cyl("barrel", Vector3(4.3, -0.02, 7.4), 0.36, 0.9)
	_piece("shophouse/farmcrate_apple.glb", Vector3(-2.7, -0.02, 7.4), 0.4)
	_piece("shophouse/bench.glb", Vector3(-4.45, -0.02, 7.4), PI * 0.5)
	_box(Vector3(0.53, 0.55, 2.78), Vector3(-4.45, 0.255, 7.4), "TerraceBench")


func _build_door() -> void:
	_door_pivot = Node3D.new()
	_door_pivot.name = "ShopDoorPivot"
	_door_pivot.position = Vector3(-0.56, 0.04, 7.0)
	add_child(_door_pivot)
	var leaf: Node3D = _world.call("_load_model", "kitmodels/shop_door_2_flat.glb")
	if leaf != null:
		leaf.position = Vector3(0.04, 0.0, 0.0)
		_door_pivot.add_child(leaf)
	var door_body := StaticBody3D.new()
	door_body.name = "ShopDoorCollision"
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.12, 2.1, 0.14)
	shape.shape = b
	shape.position = Vector3(0.58, 1.06, 0.0)
	door_body.add_child(shape)
	_door_pivot.add_child(door_body)


func _build_lights() -> void:
	# Warm lamps with soft halos: Weather banks their energy and halo alpha
	# down by day and lets them bloom as the dark gathers (group "warm_lamps").
	for spec in [[Vector3(0, 2.5, -4.6), 8.0, 0.85], [Vector3(0, 2.5, 1.5), 8.0, 0.7], [Vector3(0, 2.3, 9.2), 6.5, 0.55]]:
		var omni := OmniLight3D.new()
		omni.position = spec[0]
		omni.omni_range = spec[1]
		omni.light_energy = spec[2]
		omni.light_color = Color(1.0, 0.83, 0.62)
		omni.shadow_enabled = false
		omni.add_to_group("warm_lamps")
		omni.set_meta("base_energy", float(spec[2]))
		add_child(omni)
		var glow := Sprite3D.new()
		glow.name = "LampGlow"
		glow.texture = WEATHER_SCRIPT.glow_texture()
		glow.pixel_size = float(spec[1]) * 0.3 / 128.0
		glow.shaded = false
		glow.transparent = true
		glow.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		glow.render_priority = 2
		glow.modulate = Color(1.0, 0.78, 0.5, 0.0)
		glow.position = spec[0]
		glow.add_to_group("warm_lamps")
		glow.set_meta("base_color", Color(1.0, 0.78, 0.5, 0.34))
		add_child(glow)


func _build_lavender() -> void:
	_lav = CharacterBody3D.new()
	_lav.name = "Lavender"
	_lav.position = LAV_LOOP[0]
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.0
	shape.shape = cap
	shape.position = Vector3(0, 0.52, 0)
	_lav.add_child(shape)
	var model: Node3D = _world.call("_load_model", "shophouse/lavender.glb")
	if model == null:
		push_error("Lavender model failed to load; she cannot keep the shop")
	var holder := Node3D.new()
	holder.name = "LavenderModel"
	if model != null:
		holder.add_child(model)
	_lav_anim = holder.find_child("*AnimationPlayer*", true, false) as AnimationPlayer
	_lav.add_child(holder)
	add_child(_lav)
	_lav_face = atan2(LAV_LOOP[1].x - LAV_LOOP[0].x, LAV_LOOP[1].z - LAV_LOOP[0].z)
	_lav.rotation.y = _lav_face
	_lav_target = LAV_LOOP[1]
	_lav_last = LAV_LOOP[0]
	_play_lav("Walk")
	# Her voice rides along: LavenderVoice (sound + subtitle above her
	# head), driven by the shop panel.
	_voice = Node3D.new()
	_voice.name = "Voice"
	_voice.set_script(VOICE_SCRIPT)
	_lav.add_child(_voice)


## The LavenderVoice node on her, for the shop panel to drive.
func voice() -> Node:
	return _voice


## True once the light has properly gone (she switches to the night line).
func is_night() -> bool:
	if _world != null:
		var w: Node = _world.get("weather") as Node
		if w != null:
			return float(w.get("daylight")) < 0.35
	return false


func _play_lav(clip: String) -> void:
	if _lav_anim != null and _lav_anim.has_animation(clip):
		if _lav_anim.current_animation != clip:
			_lav_anim.play(clip)


func _advance_lav() -> void:
	_lav_i = (_lav_i + 1) % LAV_LOOP.size()
	_lav_target = LAV_LOOP[_lav_i]
	_lav_last = _lav.position
	_lav_stuck = 0.0


func lavender_global_position() -> Vector3:
	return _lav.global_position if _lav != null else Vector3.ZERO


func lavender_is_walking() -> bool:
	return _lav_walking


func doorway_global() -> Vector3:
	return to_global(Vector3(0, 0, 7.0))


func lavender_offers(pos: Vector3) -> Array:
	if _panel != null and bool(_panel.get("is_open")):
		return []
	if _lav == null:
		return []
	if Vector2(pos.x - _lav.global_position.x, pos.z - _lav.global_position.z).length() <= 2.6:
		return [["Beli Makanan & Minuman", Callable(self, "open_shop")]]
	return []


func open_shop() -> void:
	if _panel != null:
		_panel.call("open_panel")


func _physics_process(delta: float) -> void:
	var player: Node3D = _world.get("player") if _world != null else null
	# The door swings in as she nears it, eases shut behind her.
	if _door_pivot != null and is_instance_valid(player):
		var to_player := Vector2(player.global_position.x, player.global_position.z) - Vector2(doorway_global().x, doorway_global().z)
		var near := to_player.length() < 3.4
		_door_angle = move_toward(_door_angle, 1.85 if near else 0.0, delta * 3.0)
		_door_pivot.rotation.y = _door_angle
	if _lav == null:
		return
	# When Zhao is close, Lavender stops, turns to her and waits to be asked.
	var near_player := false
	if is_instance_valid(player):
		near_player = Vector2(player.global_position.x - _lav.global_position.x, player.global_position.z - _lav.global_position.z).length() <= 2.6
	if near_player and is_instance_valid(player):
		_lav_walking = false
		_play_lav("Idle")
		# Face Zhao in her own (the shop's rotated) frame.
		var to_player_g := player.global_position - _lav.global_position
		to_player_g.y = 0.0
		var to_player_l: Vector3 = _lav.get_parent().get_global_transform().basis.inverse() * to_player_g
		var want := atan2(to_player_l.x, to_player_l.z)
		_lav_face = lerp_angle(_lav_face, want, 1.0 - exp(-8.0 * delta))
		_lav.rotation.y = _lav_face
		_lav.velocity = Vector3.ZERO
		return
	if _lav_wait > 0.0:
		_lav_wait -= delta
		_lav_walking = false
		_play_lav("Idle")
		_lav.velocity = Vector3.ZERO
		_lav_last = _lav.position
		return
	var to_target := _lav_target - _lav.position
	to_target.y = 0.0
	if to_target.length() < 0.35:
		_lav_wait = randf_range(0.8, 2.4)
		if randf() < 0.12:
			_lav_wait = 1.4
			_play_lav("Wave")
		_advance_lav()
		return
	_lav_walking = true
	_play_lav("Walk")
	var dir := to_target.normalized()
	# Walk the flat floor with velocity + slide. The shophouse is
	# rotated (door east), so the loop is in shop-local space while
	# velocity is global: rotate the intended pace into world space
	# through the parent basis, or she walks 90 degrees off her
	# target and orbits it forever. Feet stay at floor height.
	var parent_basis: Basis = _lav.get_parent().get_global_transform().basis
	var gvel: Vector3 = parent_basis * Vector3(dir.x * LAV_SPEED, 0.0, dir.z * LAV_SPEED)
	gvel.y = 0.0
	_lav.velocity = gvel
	_lav.move_and_slide()
	_lav.position.y = 0.0
	var lvel: Vector3 = parent_basis.inverse() * _lav.velocity
	var hv := Vector2(lvel.x, lvel.z)
	if hv.length() > 0.05:
		_lav_face = lerp_angle(_lav_face, atan2(hv.x, hv.y), 1.0 - exp(-8.0 * delta))
		_lav.rotation.y = _lav_face
	# Wedged somehow despite the wide lane: take the next point and
	# walk there. Her position is never snapped or teleported.
	_lav_stuck += delta
	if _lav_stuck >= 0.75:
		if _lav.position.distance_to(_lav_last) < 0.06:
			_advance_lav()
			_lav_wait = 0.3
		_lav_last = _lav.position
		_lav_stuck = 0.0
