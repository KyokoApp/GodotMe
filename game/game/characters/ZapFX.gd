extends Node3D
## Short lightning strikes for the hardest sword blows: the closing blow of the
## charge (hold) attack and the last strike of the normal combo, when they land
## on an enemy. A jagged bolt falls out of the air onto the contact point, with
## two lesser branches and a small ground flash, in the colour of the selected
## skill: pale ice cyan for SKILL, warm fire orange for ULT. Pooled unshaded
## ribbons with no shadows, gone in a fifth of a second, so a strike never
## covers the fighter or the enemy and costs almost nothing.

const LIFE := 0.26
const SLOTS := 4
const BOLT_HEIGHT := 3.4
const MAIN_SEGMENTS := 7
const GLOW_WIDTH := 0.17
const CORE_WIDTH := 0.055
const FLASH_RADIUS := 0.62

class Bolt:
	var root: Node3D
	var bolt: MeshInstance3D
	var flash: MeshInstance3D
	var age := INF
	var life := LIFE

var _bolts: Array[Bolt] = []
var _next := 0
var _rng := RandomNumberGenerator.new()
var strikes := 0 # For the tests.

func _ready() -> void:
	name = "ZapFX"
	_rng.randomize()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color.WHITE
	for i in SLOTS:
		var bolt := Bolt.new()
		bolt.root = Node3D.new()
		bolt.root.visible = false
		add_child(bolt.root)
		bolt.bolt = MeshInstance3D.new()
		bolt.bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bolt.bolt.material_override = material
		bolt.root.add_child(bolt.bolt)
		bolt.flash = MeshInstance3D.new()
		bolt.flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bolt.flash.material_override = material
		bolt.root.add_child(bolt.flash)
		_bolts.append(bolt)

# One strike on `point`, in the skill's colour. Reuses the next pooled bolt.
func strike(point: Vector3, color: Color) -> void:
	strikes += 1
	var bolt := _bolts[_next]
	_next = (_next + 1) % SLOTS
	bolt.root.global_position = point
	bolt.root.rotation.y = _rng.randf_range(0.0, TAU)
	bolt.root.scale = Vector3.ONE
	bolt.bolt.transparency = 0.0
	bolt.flash.transparency = 0.0
	bolt.root.visible = true
	bolt.age = 0.0
	bolt.life = LIFE * _rng.randf_range(0.9, 1.12)
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var glow := Color(color, 0.32)
	var core := Color(color.lerp(Color.WHITE, 0.55), 0.95)
	var path := _bolt_path()
	for crossed in [false, true]:
		_strip(verts, colors, path, GLOW_WIDTH, glow, false if not crossed else true)
		_strip(verts, colors, path, CORE_WIDTH, core, false if not crossed else true)
	for branch_at in [2, 4]:
		var outward := Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0))
		if outward.length_squared() < 0.01:
			outward = Vector3.RIGHT
		var branch := _branch_path(path[branch_at] as Vector3, outward.normalized())
		for crossed in [false, true]:
			_strip(verts, colors, branch, GLOW_WIDTH * 0.6, glow, false if not crossed else true)
			_strip(verts, colors, branch, CORE_WIDTH * 0.7, core, false if not crossed else true)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	bolt.bolt.mesh = mesh
	bolt.flash.mesh = _flash_mesh(color)
	bolt.flash.position = Vector3(0.0, 0.03, 0.0)

func _process(delta: float) -> void:
	for bolt in _bolts:
		if bolt.age == INF:
			continue
		bolt.age += delta
		var k := bolt.age / bolt.life
		if k >= 1.0:
			bolt.age = INF
			bolt.root.visible = false
			continue
		var fade := clampf(k * k + sin(bolt.age * 95.0) * 0.07 * (1.0 - k), 0.0, 1.0)
		bolt.bolt.transparency = fade
		bolt.flash.transparency = clampf(fade * 1.4, 0.0, 1.0)
		var thin := 1.0 - 0.35 * k
		bolt.root.scale = Vector3(thin, 1.0, thin)

# From high above the contact point, jagged as it falls, ending exactly on it.
# Local space: the origin is the contact point.
func _bolt_path() -> Array:
	var points: Array = []
	var p := Vector3(_rng.randf_range(-0.35, 0.35), BOLT_HEIGHT, _rng.randf_range(-0.35, 0.35))
	points.append(p)
	for i in MAIN_SEGMENTS:
		var t := float(i + 1) / float(MAIN_SEGMENTS)
		var jitter := 0.17 * (1.0 - t * 0.55)
		p += Vector3(_rng.randf_range(-jitter, jitter), -BOLT_HEIGHT / float(MAIN_SEGMENTS), _rng.randf_range(-jitter, jitter))
		points.append(p)
	points[points.size() - 1] = Vector3.ZERO
	return points

# A shorter fork running down and away from a point on the main bolt.
func _branch_path(from: Vector3, outward: Vector3) -> Array:
	var points: Array = [from]
	var p := from
	for i in 3:
		p += outward * _rng.randf_range(0.25, 0.4) + Vector3(_rng.randf_range(-0.08, 0.08), -_rng.randf_range(0.12, 0.3), _rng.randf_range(-0.08, 0.08))
		points.append(p)
	return points

# One ribbon along a path: wide and faint for the glow, narrow and bright for
# the core. `crossed` builds the same ribbon turned 90 degrees around the path,
# so the bolt reads from every side.
func _strip(verts: PackedVector3Array, colors: PackedColorArray, points: Array, width: float, color: Color, crossed: bool) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var seg := b - a
		if seg.length_squared() < 0.00001:
			continue
		seg = seg.normalized()
		var side := Vector3.RIGHT - seg * Vector3.RIGHT.dot(seg)
		if side.length_squared() < 0.001:
			side = Vector3.FORWARD - seg * Vector3.FORWARD.dot(seg)
		side = side.normalized()
		if crossed:
			side = seg.cross(side).normalized()
		var ta := float(i) / float(points.size() - 1)
		var tb := float(i + 1) / float(points.size() - 1)
		var wa := width * _taper(ta) * 0.5
		var wb := width * _taper(tb) * 0.5
		var a0 := a - side * wa
		var a1 := a + side * wa
		var b0 := b - side * wb
		var b1 := b + side * wb
		var ca := Color(color, color.a * (0.45 + 0.55 * ta))
		var cb := Color(color, color.a * (0.45 + 0.55 * tb))
		verts.append_array([a0, a1, b0, a1, b1, b0])
		colors.append_array([ca, ca, cb, ca, cb, cb])

func _taper(t: float) -> float:
	var head := clampf(0.35 + 0.65 * smoothstep(0.0, 0.22, t), 0.35, 1.0)
	return head * lerpf(1.0, 0.45, smoothstep(0.82, 1.0, t))

# A flat glow on the contact point, feathered to nothing at its rim.
func _flash_mesh(color: Color) -> ArrayMesh:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var rim := Color(color, 0.0)
	var mid := Color(color, 0.34)
	var centre := Color(color.lerp(Color.WHITE, 0.4), 0.8)
	var spokes := 14
	for i in spokes:
		var a0 := TAU * float(i) / float(spokes)
		var a1 := TAU * float(i + 1) / float(spokes)
		var p0 := Vector3(cos(a0), 0.0, sin(a0)) * FLASH_RADIUS
		var p1 := Vector3(cos(a1), 0.0, sin(a1)) * FLASH_RADIUS
		var m0 := p0 * 0.5
		var m1 := p1 * 0.5
		verts.append_array([Vector3.ZERO, m0, m1, m0, p0, p1, m0, p1, m1])
		colors.append_array([centre, mid, mid, mid, rim, rim, mid, rim, mid])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
