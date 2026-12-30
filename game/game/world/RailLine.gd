extends RefCounted
## The one-way loop between the two islands: north-west from the first
## platform, climbing over the sea, east across the north sea, then
## down to the far island's west beach, once around it, and home along the
## sea snake to the first platform. `s` is metres along it from the first stop;
## the middle of the first wagon stands at the platforms at s = 0 and far_stop.
## Points are the plan's track: x, height, z in world metres.

const STEP := 0.5
const FAR_STOP_POS := Vector2(156.4, -430.0)
const POINTS: Array[Vector3] = [
	Vector3(43.60, -0.32, -39.45),
	Vector3(10.00, -0.32, -45.00),
	Vector3(-20.00, -0.50, -60.00),
	Vector3(-35.00, 0.80, -140.00),
	Vector3(-15.00, 2.00, -240.00),
	Vector3(25.00, 3.50, -330.00),
	Vector3(80.00, 3.00, -385.00),
	Vector3(120.00, 1.50, -415.00),
	Vector3(156.40, -0.32, -430.00),
	Vector3(156.40, -0.55, -460.00),
	Vector3(170.00, -0.68, -488.00),
	Vector3(210.00, -0.72, -505.00),
	Vector3(270.00, -0.72, -505.00),
	Vector3(330.00, -0.72, -480.00),
	Vector3(359.00, -0.72, -430.00),
	Vector3(359.00, -0.72, -380.00),
	Vector3(340.00, -0.72, -360.00),
	Vector3(280.00, -0.72, -355.00),
	Vector3(220.00, -0.72, -360.00),
	Vector3(175.00, -0.72, -375.00),
	Vector3(140.00, -0.50, -325.00),
	Vector3(95.00, -0.60, -240.00),
	Vector3(60.00, -0.65, -160.00),
	Vector3(48.00, -0.62, -80.00),
	Vector3(64.00, -0.32, -39.45),
]

var length := 0.0
var far_stop := 0.0
var stops := PackedFloat32Array([0.0, 0.0]) # main, far; stops[0] is 0.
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
	far_stop = _nearest(FAR_STOP_POS)
	stops = PackedFloat32Array([0.0, far_stop])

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
