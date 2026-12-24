extends RefCounted
## The one-way loop between the islands: west from the first platform, north over
## the water to the far island's west beach, then around that island and back to
## the first platform from the east. `s` is metres along it from the first stop.

const WEST := -26.0
const NORTH := -256.0
const EAST := 165.0
const SOUTH := -39.45
const STOP_X := 43.6 # Where the middle of the first wagon stands at the first platform,
const FAR_STOP_Z := -193.6 # and at the far one.
# Each corner starts and ends this far from where the straights would meet.
const BENDS: Array[float] = [46.0, 44.0, 50.0, 90.0]
const STEP := 0.5

var length := 0.0
var far_stop := 0.0
var _at := PackedVector2Array()
var _turn := PackedFloat32Array() # 0 looks west, a quarter turn north.
var _step := STEP

func _init() -> void:
	# A bend eases in and out, so nothing jerks; how much of its length it gains
	# along each side does not depend on its size.
	var gain := 0.0
	for i in 200:
		var t := (i + 0.5) / 200.0
		gain += sin(PI * 0.5 * smoothstep(0.0, 1.0, t)) / 200.0
	var sides: Array[float] = [STOP_X - WEST, SOUTH - NORTH, EAST - WEST, SOUTH - NORTH, EAST - STOP_X]
	var parts: Array[Vector2] = [] # Length, turn.
	for i in 5:
		var before := BENDS[i - 1] if i > 0 else 0.0
		var after := BENDS[i] if i < 4 else 0.0
		parts.append(Vector2(sides[i] - before - after, 0.0))
		if i < 4:
			parts.append(Vector2(BENDS[i] / gain, PI * 0.5))
	for part in parts:
		length += part.x
	var count := int(ceil(length / STEP))
	_step = length / count
	var place := Vector2(STOP_X, SOUTH)
	for i in count + 1:
		_at.append(place)
		_turn.append(_heading(parts, i * _step))
		var ahead := _heading(parts, (i + 0.5) * _step)
		place += Vector2(-cos(ahead), -sin(ahead)) * _step
	# Rounding leaves a few millimetres; spread them over the whole loop.
	var gap := _at[0] - _at[count]
	for i in count + 1:
		_at[i] += gap * (float(i) / count)
	for i in count:
		if _at[i].x < WEST + 1.0 and _at[i].y <= FAR_STOP_Z:
			far_stop = (i - inverse_lerp(_at[i].y, _at[i - 1].y, FAR_STOP_Z)) * _step
			break

func _heading(parts: Array[Vector2], s: float) -> float:
	var turned := 0.0
	for part in parts:
		if s < part.x:
			return turned + part.y * smoothstep(0.0, 1.0, s / part.x)
		s -= part.x
		turned += part.y
	return turned

func at(s: float) -> Vector2:
	var f := fposmod(s, length) / _step
	var i := mini(int(f), _at.size() - 2)
	return _at[i].lerp(_at[i + 1], f - i)

func turn(s: float) -> float:
	var f := fposmod(s, length) / _step
	var i := mini(int(f), _turn.size() - 2)
	return lerpf(_turn[i], _turn[i + 1], f - i)

func ahead(s: float) -> Vector2:
	var a := turn(s)
	return Vector2(-cos(a), -sin(a))

## Whatever looks along -z, set on the line at this height.
func frame(s: float, height: float) -> Transform3D:
	var p := at(s)
	var way := ahead(s)
	return Transform3D(Basis.looking_at(Vector3(way.x, 0.0, way.y)), Vector3(p.x, height, p.y))
