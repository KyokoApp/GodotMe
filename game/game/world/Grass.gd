extends Node3D
## The island's grass. Every patch of the meadow shows one of a few ready-made
## meshes, thinner the farther it is, so near grass is dense and the total stays
## about what the old tufts cost. The shader places, thins and moves the blades.

const PATCH := 6.0
const REACH := 26.0
const THINNING := 1.6
const BLADES_PER_METRE := 72.0 # Next to the camera.
# Share of the blades in each mesh, and rows per blade.
const LEVELS := [[1.0, 3], [0.62, 2], [0.38, 2], [0.22, 2], [0.11, 1], [0.045, 1]]
const REFRESH := 0.12

var _patches: Array[MeshInstance3D] = []
var _meshes: Array[ArrayMesh] = []
var _caps: Array[float] = []
var _wait := 0.0
var _reach := Vector2.ZERO # Half the size of the meadow, around this node.
var _asleep := false
var suppressed := false

## `mask` is ground.png: R sand, G path, A 1 - enemy ground. The clearing
## (centre + half-size) is applied per blade root in the shader: the patches
## around the house are still planted, only blades rooted under it are out.
func build(material: ShaderMaterial, mask: Image, world: Vector2, half: Vector2, clear_at := Vector2(99999.0, 99999.0), clear_half := 0.0, lift_at := Callable()) -> void:
	material.set_shader_parameter("reach", REACH)
	material.set_shader_parameter("thinning", THINNING)
	material.set_shader_parameter("house_clear", Vector4(clear_at.x, clear_at.y, clear_half, clear_half))
	_reach = half
	_make_meshes(material)
	var random := RandomNumberGenerator.new()
	random.seed = 437826
	var count := Vector2i((half / PATCH).ceil())
	for z in range(-count.y, count.y):
		for x in range(-count.x, count.x):
			var middle := (Vector2(x, z) + Vector2.ONE * 0.5) * PATCH
			if not _grows(mask, middle / world + Vector2.ONE * 0.5, Vector2.ONE * PATCH / world):
				continue
			var patch := MeshInstance3D.new()
			# An island whose meadow is not at sea height (the cliff plateau)
			# lifts each patch onto its own ground.
			var py := 0.0
			if lift_at.is_valid():
				py = float(lift_at.call(Vector2(global_position.x + middle.x, global_position.z + middle.y)))
			patch.position = Vector3(middle.x, py, middle.y)
			# Four ways round, so neighbours do not repeat each other.
			patch.rotation.y = random.randi_range(0, 3) * PI * 0.5
			patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			patch.custom_aabb = AABB(Vector3(-PATCH * 0.5 - 0.4, -0.1, -PATCH * 0.5 - 0.4), Vector3(PATCH + 0.8, 1.2, PATCH + 0.8))
			patch.visible = false
			add_child(patch)
			_patches.append(patch)

func _grows(mask: Image, middle: Vector2, size: Vector2) -> bool:
	for i in 7:
		for k in 7:
			var at := Vector2i((middle + (Vector2(i, k) / 6.0 - Vector2.ONE * 0.5) * size) * Vector2(mask.get_size()))
			if Rect2i(Vector2i.ZERO, mask.get_size()).has_point(at):
				var zones := mask.get_pixelv(at)
				if zones.r < 0.4 and zones.g < 0.45 and zones.a > 0.55:
					return true
	return false

func _make_meshes(material: ShaderMaterial) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 90210
	var total := int(BLADES_PER_METRE * PATCH * PATCH)
	var roots := PackedVector2Array()
	var looks := PackedColorArray()
	for i in total:
		roots.append((Vector2(random.randf(), random.randf()) - Vector2.ONE * 0.5) * PATCH)
		looks.append(Color((i + 0.5) / total, random.randf(), random.randf(), random.randf()))
	for level: Array in LEVELS:
		var rows: int = level[1]
		var points := PackedVector3Array()
		var shapes := PackedVector2Array()
		var colors := PackedColorArray()
		var indices := PackedInt32Array()
		for i in int(total * float(level[0])):
			var first := points.size()
			for row in rows + 1:
				var t := float(row) / rows
				for side: float in ([0.0] if row == rows else [-1.0, 1.0]):
					points.append(Vector3(roots[i].x, 0.0, roots[i].y))
					shapes.append(Vector2(side * pow(1.0 - t, 0.7), t))
					colors.append(looks[i])
			for row in rows - 1:
				var a := first + row * 2
				indices.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
			var last := first + (rows - 1) * 2
			indices.append_array([last, last + 2, last + 1])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_TEX_UV] = shapes
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material)
		_meshes.append(mesh)
		_caps.append(float(level[0]))

func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = REFRESH
		refresh()

## Give every patch the thinnest mesh that still holds the blades seen from here.
func refresh() -> void:
	if suppressed:
		visible = false
		for patch in _patches:
			patch.visible = false
		return
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var at := eye.global_position - global_position
	# Nobody near this island: nothing to choose.
	var away := maxf(absf(at.x) - _reach.x, absf(at.z) - _reach.y) > REACH + PATCH
	if away and _asleep:
		return
	_asleep = away
	visible = not away
	for patch in _patches:
		var gap := Vector3(maxf(absf(at.x - patch.position.x) - PATCH * 0.5, 0.0), at.y, maxf(absf(at.z - patch.position.z) - PATCH * 0.5, 0.0))
		# She may come up to a metre closer before the next look.
		var near := maxf(gap.length() - 1.0, 0.0)
		patch.visible = near < REACH
		if not patch.visible:
			continue
		var needed := pow(1.0 - near / REACH, THINNING)
		var level := _caps.size() - 1
		while level > 0 and _caps[level] < needed:
			level -= 1
		if patch.mesh != _meshes[level]:
			patch.mesh = _meshes[level]
