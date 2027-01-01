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
## Ground heights over the meadow (16-bit packed in RG), sampled per blade
## root by the shader so every blade stands on the land under it, on the
## flattest lawn and the steepest slope alike. Null where no height was given.
var _height_tex: ImageTexture
var _height_origin := Vector2.ZERO
var _height_size := Vector2.ZERO
var _height_range := Vector2.ZERO

## `mask` is ground.png: R sand, G path, A 1 - enemy ground. The clearing
## (centre + half-size) is applied per blade root in the shader: the patches
## around the house are still planted, only blades rooted under it are out.
func build(material: ShaderMaterial, mask: Image, world: Vector2, half: Vector2, clear_at := Vector2(99999.0, 99999.0), clear_half := 0.0, lift_at := Callable(), height_at := Callable(), shop_at := Vector2(99999.0, 99999.0), shop_half := Vector2(-1.0, -1.0), dock_at := Vector2(99999.0, 99999.0), dock_half := Vector2(-1.0, -1.0), station_at := Vector2(99999.0, 99999.0), station_half := Vector2(-1.0, -1.0)) -> void:
	material.set_shader_parameter("reach", REACH)
	material.set_shader_parameter("thinning", THINNING)
	material.set_shader_parameter("house_clear", Vector4(clear_at.x, clear_at.y, clear_half, clear_half))
	material.set_shader_parameter("shop_clear", Vector4(shop_at.x, shop_at.y, shop_half.x, shop_half.y))
	material.set_shader_parameter("dock_clear", Vector4(dock_at.x, dock_at.y, dock_half.x, dock_half.y))
	material.set_shader_parameter("station_clear", Vector4(station_at.x, station_at.y, station_half.x, station_half.y))
	_reach = half
	_make_meshes(material)
	if height_at.is_valid():
		_make_height_texture(material, height_at, half)
	var random := RandomNumberGenerator.new()
	random.seed = 437826
	var count := Vector2i((half / PATCH).ceil())
	for z in range(-count.y, count.y):
		for x in range(-count.x, count.x):
			var middle := (Vector2(x, z) + Vector2.ONE * 0.5) * PATCH
			if not _grows(mask, middle / world + Vector2.ONE * 0.5, Vector2.ONE * PATCH / world):
				continue
			var patch := MeshInstance3D.new()
			# An island whose meadow is not at sea height (a high plateau)
			# lifts each patch onto its own ground.
			var py := 0.0
			if lift_at.is_valid():
				py = float(lift_at.call(Vector2(global_position.x + middle.x, global_position.z + middle.y)))
			patch.position = Vector3(middle.x, py, middle.y)
			# Four ways round, so neighbours do not repeat each other.
			patch.rotation.y = random.randi_range(0, 3) * PI * 0.5
			patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Tall enough for the roots the shader plants on a slope's faces.
			patch.custom_aabb = AABB(Vector3(-PATCH * 0.5 - 0.4, -3.5, -PATCH * 0.5 - 0.4), Vector3(PATCH + 0.8, 7.0, PATCH + 0.8))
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

## A heightfield of the meadow rectangle, 16-bit heights packed into RG, so
## the shader can plant every blade root on the ground under it instead of on
## the flat plane of its patch. `height_at` takes world XZ, like `lift_at`.
## Texels sit about two metres apart and are filtered between, and the roots
## rest a touch into the land, so no blade hovers on the steepest slope.
func _make_height_texture(material: ShaderMaterial, height_at: Callable, half: Vector2) -> void:
	var centre := Vector2(global_position.x, global_position.z)
	var margin := half + Vector2.ONE * PATCH
	_height_origin = centre - margin
	_height_size = margin * 2.0
	var res := Vector2i(clampi(int(_height_size.x / 2.0), 16, 512), clampi(int(_height_size.y / 2.0), 16, 512))
	var heights := PackedFloat32Array()
	heights.resize(res.x * res.y)
	var lo := INF
	var hi := -INF
	for yy in res.y:
		for xx in res.x:
			var p := _height_origin + Vector2(xx + 0.5, yy + 0.5) * _height_size / Vector2(res)
			var h := float(height_at.call(p))
			heights[yy * res.x + xx] = h
			lo = minf(lo, h)
			hi = maxf(hi, h)
	# Headroom keeps the packed codes off both ends of their range.
	lo -= 0.4
	hi += 0.4
	_height_range = Vector2(lo, hi)
	var img := Image.create(res.x, res.y, false, Image.FORMAT_RG8)
	for i in heights.size():
		var code := int(round(clampf((heights[i] - lo) / (hi - lo), 0.0, 1.0) * 65535.0))
		img.set_pixel(i % res.x, i / res.x, Color(float(code >> 8) / 255.0, float(code & 255) / 255.0, 0.0))
	_height_tex = ImageTexture.create_from_image(img)
	material.set_shader_parameter("height_tex", _height_tex)
	material.set_shader_parameter("height_rect", Vector4(_height_origin.x, _height_origin.y, 1.0 / _height_size.x, 1.0 / _height_size.y))
	material.set_shader_parameter("height_range", _height_range)
	material.set_shader_parameter("height_on", 1.0)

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
