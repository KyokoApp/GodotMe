extends RefCounted
## The coastal circuit of the first island. It leaves the platform at the far right
## of the island, runs west along the forest's southern edge, turns south-west out in
## the join field and comes back east along the beach, so the line always returns to
## the same platform and the train never meets a canal at a level. Six spans are
## raised onto their own trestles - the forest inlet once, the new canal twice and the
## canal that splits the island twice - and Railway builds the bents under them, which
## is also what carries the line over open water. `s` is metres along it from the
## first stop; the middle of the first wagon stands at the first platform (s = 0), and
## a round trip returns there. The far island stays in the world, but rail access to
## it is closed for now.
## Points are the plan's track: x, height, z in world metres. The same centreline
## without its heights is tools/replan_island.py: RAIL, which is what keeps the trees
## and rocks clear of the formation.

const STEP := 0.5
const FAR_ACCESS_OPEN := false # Temporary: restore the long route when reopened.
const FAR_STOP_POS := Vector2(156.4, -430.0) # Kept for the future two-island route.
const POINTS: Array[Vector3] = [
	Vector3(193.60, -0.32, -28.00),
	Vector3(174.00, -0.32, -28.00),
	Vector3(168.00, 0.05, -42.00),
	Vector3(177.00, 0.80, -58.00),
	Vector3(190.00, 1.35, -74.00),
	Vector3(201.80, 1.60, -77.30),
	Vector3(161.80, 1.60, -95.60),
	Vector3(122.40, 1.60, -95.60),
	Vector3(61.10, 1.60, -95.60),
	Vector3(12.00, 1.60, -95.60),
	Vector3(-39.00, 1.60, -95.60),
	Vector3(-87.80, 1.60, -95.60),
	Vector3(-138.80, 1.60, -95.60),
	Vector3(-193.30, 1.60, -95.60),
	Vector3(-248.20, 1.60, -95.60),
	Vector3(-265.90, 1.60, -92.20),
	Vector3(-278.60, 1.60, -85.70),
	Vector3(-288.20, 1.60, -77.30),
	Vector3(-295.30, 1.60, -67.60),
	Vector3(-300.00, 1.60, -56.90),
	Vector3(-302.50, 1.60, -45.70),
	Vector3(-302.80, 1.60, -11.30),
	Vector3(-302.50, 1.60, 45.70),
	Vector3(-300.00, 1.60, 56.90),
	Vector3(-295.30, 1.60, 67.60),
	Vector3(-288.20, 1.60, 77.30),
	Vector3(-278.60, 1.60, 85.70),
	Vector3(-265.90, 1.60, 92.20),
	Vector3(-248.20, 1.60, 95.60),
	Vector3(-208.80, 1.60, 95.60),
	Vector3(-147.50, 1.60, 95.60),
	Vector3(-98.40, 1.60, 95.60),
	Vector3(-47.40, 1.60, 95.60),
	Vector3(1.40, 1.60, 95.60),
	Vector3(52.40, 1.60, 95.60),
	Vector3(106.90, 1.60, 95.60),
	Vector3(161.80, 1.60, 95.60),
	Vector3(179.50, 1.60, 92.20),
	Vector3(192.20, 1.60, 85.70),
	Vector3(201.80, 1.60, 77.30),
	Vector3(208.90, 1.60, 67.60),
	Vector3(213.60, 1.60, 56.90),
	Vector3(216.10, 1.60, 45.70),
	Vector3(216.40, 1.60, 20.00),
	Vector3(216.40, 1.35, 0.00),
	Vector3(216.40, 0.20, -16.00),
	Vector3(216.40, -0.32, -28.00),
]
 = [
	Vector3(193.60, -0.32, -28.00),
	Vector3(174.00, -0.32, -28.00),
	Vector3(156.00, -0.32, -31.00),
	Vector3(128.00, 0.35, -29.00),
	Vector3(108.00, 1.30, -32.00),
	Vector3(88.00, 0.35, -36.00),
	Vector3(60.00, -0.32, -42.00),
	Vector3(24.00, -0.32, -44.00),
	Vector3(-8.00, 0.35, -42.00),
	Vector3(-28.00, 1.30, -40.00),
	Vector3(-56.00, 0.35, -38.00),
	Vector3(-84.00, -0.32, -34.00),
	Vector3(-105.00, 1.30, -30.00),
	Vector3(-134.00, -0.32, -28.00),
	Vector3(-166.00, -0.32, -32.00),
	Vector3(-188.00, -0.32, -44.00),
	Vector3(-192.00, -0.32, -58.00),
	Vector3(-176.00, -0.32, -68.00),
	Vector3(-140.00, -0.32, -70.00),
	Vector3(-105.00, 1.30, -70.00),
	Vector3(-66.00, 0.35, -66.00),
	Vector3(-28.00, 1.30, -64.00),
	Vector3(16.00, 0.35, -66.00),
	Vector3(66.00, -0.32, -68.00),
	Vector3(116.00, -0.32, -70.00),
	Vector3(156.00, -0.32, -64.00),
	Vector3(178.00, -0.32, -56.00),
	Vector3(192.00, -0.32, -46.00),
	Vector3(196.00, -0.32, -36.00),
	Vector3(196.00, -0.32, -28.00),
]

var length := 0.0
var far_stop := -1.0 # No far-island stop while access is closed.
var stops := PackedFloat32Array([0.0]) # Only the first-island platform.
var _at := PackedVector2Array()
var _height := PackedFloat32Array()
var _turn := PackedFloat32Array() # Unwrapped; 0 looks west, ahead is (-cos, -sin).
var _step := STEP

func _init() -> void:
	# Centripetal Catmull-Rom through the plan's points (no loops or cusps at
	# the tight bends), sampled dense, then laid out evenly every half metre.
	var dense := PackedVector3Array()
	var n := POINTS.size()
	for i in n:
		var p0: Vector3 = POINTS[(i - 1 + n) % n]
		var p1: Vector3 = POINTS[i]
		var p2: Vector3 = POINTS[(i + 1) % n]
		var p3: Vector3 = POINTS[(i + 2) % n]
		var steps := maxi(6, int(p1.distance_to(p2) / 0.4))
		for j in steps:
			dense.append(_cr(p0, p1, p2, p3, float(j) / steps))
	dense.append(POINTS[0])
	var arc := PackedFloat32Array([0.0])
	for i in range(1, dense.size()):
		arc.append(arc[i - 1] + dense[i - 1].distance_to(dense[i]))
	var total := arc[arc.size() - 1]
	var count := maxi(16, roundi(total / STEP))
	_step = total / count
	length = total
	var seg := 0
	for i in count + 1:
		var s := float(i) * _step
		while seg < arc.size() - 2 and arc[seg + 1] < s:
			seg += 1
		var f := clampf((s - arc[seg]) / maxf(arc[seg + 1] - arc[seg], 0.0001), 0.0, 1.0)
		var p: Vector3 = dense[seg].lerp(dense[seg + 1], f)
		_at.append(Vector2(p.x, p.z))
		_height.append(p.y)
	for i in count + 1:
		var a: Vector2 = _at[(i - 1 + count) % count]
		var b: Vector2 = _at[(i + 1) % count]
		var dir := b - a
		var ang := atan2(-dir.y, -dir.x)
		if i > 0:
			while ang - _turn[i - 1] > PI:
				ang -= TAU
			while ang - _turn[i - 1] < -PI:
				ang += TAU
		_turn.append(ang)
	if FAR_ACCESS_OPEN:
		far_stop = _nearest(FAR_STOP_POS)
		stops = PackedFloat32Array([0.0, far_stop])
	else:
		far_stop = -1.0
		stops = PackedFloat32Array([0.0])

func _nearest(pos: Vector2) -> float:
	var best := 0
	var bd := INF
	for i in _at.size() - 1:
		var d := _at[i].distance_squared_to(pos)
		if d < bd:
			bd = d
			best = i
	return best * _step

# Centripetal Catmull-Rom (Barry-Goldman), alpha = 0.5.
func _cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t0 := 0.0
	var t1 := t0 + sqrt(maxf(p0.distance_to(p1), 0.0001))
	var t2 := t1 + sqrt(maxf(p1.distance_to(p2), 0.0001))
	var t3 := t2 + sqrt(maxf(p2.distance_to(p3), 0.0001))
	var tt := t1 + (t2 - t1) * t
	var a1 := _lerp3(p0, p1, t0, t1, tt)
	var a2 := _lerp3(p1, p2, t1, t2, tt)
	var a3 := _lerp3(p2, p3, t2, t3, tt)
	var b1 := _lerp3(a1, a2, t0, t2, tt)
	var b2 := _lerp3(a2, a3, t1, t3, tt)
	return _lerp3(b1, b2, t1, t2, tt)

func _lerp3(a: Vector3, b: Vector3, ta: float, tb: float, t: float) -> Vector3:
	return a.lerp(b, (t - ta) / maxf(tb - ta, 0.000001)) # No clamp: Barry-Goldman extrapolates A1/A3 past their knots; clamping flattens the curve into chord-tangent corners at every point.

func _index(s: float) -> int:
	return mini(int(fposmod(s, length) / _step), _at.size() - 2)

func at(s: float) -> Vector2:
	var f := fposmod(s, length) / _step
	var i := _index(s)
	return _at[i].lerp(_at[i + 1], f - i)

func height_at(s: float) -> float:
	var f := fposmod(s, length) / _step
	var i := _index(s)
	return lerpf(_height[i], _height[i + 1], f - i)

func turn(s: float) -> float:
	var f := fposmod(s, length) / _step
	var i := _index(s)
	return lerpf(_turn[i], _turn[i + 1], f - i)

func ahead(s: float) -> Vector2:
	var a := turn(s)
	return Vector2(-cos(a), -sin(a))


## Whatever looks along -z, set on the line at this height.
func frame(s: float, height: float) -> Transform3D:
	var p := at(s)
	var way := ahead(s)
	return Transform3D(Basis.looking_at(Vector3(way.x, 0.0, way.y)), Vector3(p.x, height, p.y))
