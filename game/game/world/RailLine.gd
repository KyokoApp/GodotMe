extends RefCounted
## The one-way loop of the three islands (see the owner's plan): west from the
## first platform and climbing over the sea to the cave mouth in the cliff
## island's south-west cliff, through the tunnel under its ridge to the cliff
## platform, then down to the far island, once around it, and home along the
## sea snake to the first platform. `s` is metres along it from the first stop;
## the middle of the first wagon stands at the platforms at s = 0, cliff_stop
## and far_stop. Points are the plan's track: x, height, z in world metres.

const STEP := 0.5
const CLIFF_STOP_POS := Vector2(-60.0, -744.0)
const FAR_STOP_POS := Vector2(156.4, -430.0)
const PORTAL_A_POS := Vector2(-283.0, -752.0) # The cave mouth (goa), south-west.
const PORTAL_B_POS := Vector2(-92.0, -759.0) # Out of the hill just west of the cliff platform.
const POINTS: Array[Vector3] = [
	Vector3(43.60, -0.32, -39.45),
	Vector3(-30.00, -0.32, -39.45),
	Vector3(-90.00, -0.65, -42.00),
	Vector3(-150.00, -0.72, -68.00),
	Vector3(-185.00, 0.80, -140.00),
	Vector3(-215.00, 2.40, -230.00),
	Vector3(-240.00, 4.20, -330.00),
	Vector3(-258.00, 5.60, -440.00),
	Vector3(-270.00, 6.60, -550.00),
	Vector3(-278.00, 7.30, -655.00),
	Vector3(-282.00, 7.60, -720.00),
	Vector3(-283.00, 7.70, -752.00),
	Vector3(-296.00, 7.95, -800.00),
	Vector3(-293.00, 8.10, -820.00),
	Vector3(-289.00, 8.16, -839.00),
	Vector3(-282.00, 8.22, -851.00),
	Vector3(-270.00, 8.27, -858.00),
	Vector3(-255.00, 8.30, -862.00),
	Vector3(-232.00, 8.34, -862.00),
	Vector3(-198.00, 8.40, -835.00),
	Vector3(-168.00, 8.48, -815.00),
	Vector3(-140.00, 8.55, -800.00),
	Vector3(-118.00, 8.60, -782.00),
	Vector3(-92.00, 8.60, -759.00),
	Vector3(-78.00, 8.70, -752.00),
	Vector3(-60.00, 8.68, -744.00),
	Vector3(-20.00, 8.30, -722.00),
	Vector3(40.00, 7.00, -714.00),
	Vector3(95.00, 4.40, -712.00),
	Vector3(125.00, 2.00, -678.00),
	Vector3(148.00, 0.00, -622.00),
	Vector3(162.00, -0.55, -562.00),
	Vector3(185.00, -0.70, -525.00),
	Vector3(225.00, -0.72, -502.00),
	Vector3(300.00, -0.72, -502.00),
	Vector3(345.00, -0.72, -488.00),
	Vector3(359.00, -0.72, -455.00),
	Vector3(359.00, -0.72, -405.00),
	Vector3(345.00, -0.72, -372.00),
	Vector3(315.00, -0.72, -358.00),
	Vector3(240.00, -0.72, -358.00),
	Vector3(190.00, -0.72, -368.00),
	Vector3(170.00, -0.66, -392.00),
	Vector3(160.00, -0.50, -415.00),
	Vector3(156.40, -0.32, -430.00),
	Vector3(156.40, -0.55, -460.00),
	Vector3(150.00, -0.68, -488.00),
	Vector3(144.00, -0.72, -526.00),
	Vector3(124.00, -0.72, -562.00),
	Vector3(100.00, -0.72, -588.00),
	Vector3(70.00, -0.72, -592.00),
	Vector3(48.00, -0.72, -568.00),
	Vector3(40.00, -0.72, -522.00),
	Vector3(46.00, -0.72, -470.00),
	Vector3(58.00, -0.72, -440.00),
	Vector3(66.00, -0.72, -408.00),
	Vector3(88.00, -0.72, -325.00),
	Vector3(102.00, -0.72, -250.00),
	Vector3(112.00, -0.72, -175.00),
	Vector3(114.00, -0.68, -105.00),
	Vector3(100.00, -0.70, -58.00),
	Vector3(82.00, -0.62, -44.00),
	Vector3(64.00, -0.32, -39.45),
]

var length := 0.0
var cliff_stop := 0.0
var far_stop := 0.0
var tunnel_a := 0.0 # s of the two tunnel mouths.
var tunnel_b := 0.0
var stops := PackedFloat32Array([0.0, 0.0, 0.0]) # main, cliff, far; stops[0] is 0.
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
	cliff_stop = _nearest(CLIFF_STOP_POS)
	far_stop = _nearest(FAR_STOP_POS)
	tunnel_a = _nearest(PORTAL_A_POS)
	tunnel_b = _nearest(PORTAL_B_POS)
	stops = PackedFloat32Array([0.0, cliff_stop, far_stop])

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

## Whether this place along the line is inside the tunnel (mouth to mouth).
func in_tunnel(s: float) -> bool:
	var u := fposmod(s, length)
	return u > tunnel_a and u < tunnel_b

## Whatever looks along -z, set on the line at this height.
func frame(s: float, height: float) -> Transform3D:
	var p := at(s)
	var way := ahead(s)
	return Transform3D(Basis.looking_at(Vector3(way.x, 0.0, way.y)), Vector3(p.x, height, p.y))
