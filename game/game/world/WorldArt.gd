class_name WorldArt
const PLAIN_CARDS := 0.02 # Metres; plain leaf cards from about 14 m in 720 lines.
extends RefCounted
## Runtime texture loading for world content.
##
## The packs are plain PCKPacker archives, so PNGs are stored raw and there are
## no .import files to `load()`: every texture comes off the pack as bytes and is
## turned into an ImageTexture here. Results are cached per path.


static var _cache: Dictionary = {}


static func tex(path: String) -> ImageTexture:
	if _cache.has(path):
		return _cache[path]
	if not FileAccess.file_exists(path):
		push_error("Tekstur dunia tidak ditemukan: %s" % path)
		return null
	var data := FileAccess.get_file_as_bytes(path)
	var img := Image.new()
	if img.load_png_from_buffer(data) != OK:
		push_error("PNG rusak: %s" % path)
		return null
	var t := ImageTexture.create_from_image(img)
	_cache[path] = t
	return t


## Billboard material for a prop: alpha-scissored so it can cast real shadows
## (transparent materials do not), per-pixel shading so the sun actually lights
## the sprite, and nearest filtering because it is pixel art.
static func sprite_material(texture: Texture2D, tint: Color = Color.WHITE,
		unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture
	m.albedo_color = tint
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.45
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if unshaded \
		else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.95
	return m


## Ground material. `tiles_x`/`tiles_z` control the texture repeat so one 256 px
## tile can cover several metres without stretching.
static func ground_material(texture: Texture2D, tiles_x: float,
		tiles_z: float, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture
	m.albedo_color = tint
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.uv1_scale = Vector3(tiles_x, tiles_z, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 1.0
	m.metallic = 0.0
	return m


## The same mesh with coarser index lists. The renderer takes one only where its
## error stays below a pixel on the screen. Vertices, skin and materials stay.
## Surfaces with a material in `whole` keep all their triangles; if it names an
## outline() there, its leaf cards are cut to it.
static func with_lods(source: ArrayMesh, whole: Dictionary = {}) -> ArrayMesh:
	if source == null or source.get_blend_shape_count() > 0:
		return source
	var maker := ImporterMesh.new()
	for surface in source.get_surface_count():
		var format := source.surface_get_format(surface)
		if source.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES or not format & Mesh.ARRAY_FORMAT_INDEX:
			return source
		maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(surface), [], {}, source.surface_get_material(surface), source.surface_get_name(surface), format & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	maker.generate_lods(60.0, 25.0, [])
	var result := ArrayMesh.new()
	for surface in maker.get_surface_count():
		var lods := {}
		var rim: PackedVector3Array = whole.get(maker.get_surface_material(surface), PackedVector3Array())
		if not rim.is_empty():
			_add_trimmed(result, source.surface_get_arrays(surface), rim)
			result.surface_set_material(surface, maker.get_surface_material(surface))
			continue
		if not whole.has(maker.get_surface_material(surface)):
			for i in maker.get_surface_lod_count(surface):
				lods[maker.get_surface_lod_size(surface, i)] = maker.get_surface_lod_indices(surface, i)
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, maker.get_surface_arrays(surface), [], lods, maker.get_surface_format(surface))
		result.surface_set_material(surface, maker.get_surface_material(surface))
		result.surface_set_name(surface, maker.get_surface_name(surface))
	return result


## The far versions of a mesh with too many hard edges for with_lods(): vertices
## in the same cell of `cells` metres that face the same way become one. Shown
## only where a cell is smaller than a pixel.
static func with_far_versions(source: ArrayMesh, cells: Array) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var lods := {}
		for cell: float in cells:
			var first := {}
			var merged := PackedInt32Array()
			merged.resize(points.size())
			for i in points.size():
				var at := Vector3i((points[i] / cell).round())
				var side := normals[i].abs().max_axis_index()
				var key := Vector4i(at.x, at.y, at.z, side * 2 + int(normals[i][side] > 0.0))
				if not first.has(key):
					first[key] = i
				merged[i] = first[key]
			var list := PackedInt32Array()
			for i in range(0, indices.size(), 3):
				var a := merged[indices[i]]
				var b := merged[indices[i + 1]]
				var c := merged[indices[i + 2]]
				if a != b and b != c and c != a:
					list.append(a)
					list.append(b)
					list.append(c)
			lods[cell] = list
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		result.surface_set_material(surface, source.surface_get_material(surface))
	return result


## The outline of what a leaf picture shows, as eight half planes: x and y point
## outward, z is how far the leaves reach that way.
static func outline(image: Image) -> PackedVector3Array:
	var result := PackedVector3Array()
	var size := Vector2(image.get_size())
	for side in 8:
		var out := Vector2.from_angle(TAU * side / 8.0)
		var reach := -INF
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x, y).a > 0.2:
					reach = maxf(reach, out.dot(Vector2(x + 0.5, y + 0.5) / size))
		result.append(Vector3(out.x, out.y, reach + 5.0 / size.x)) # Room for the blur of the smaller pictures.
	return result


## Leaf cards cut to the outline of the leaves: most of a card is empty, and every
## empty pixel costs as much as a leaf. Far away the plain cards are lighter.
static func _add_trimmed(result: ArrayMesh, arrays: Array, rim: PackedVector3Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var plain: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var list := PackedInt32Array()
	var cuts := {} # Corner weights of the cut triangle; only a few kinds exist.
	for i in range(0, plain.size(), 3):
		var a := plain[i]
		var b := plain[i + 1]
		var c := plain[i + 2]
		var kind := [uvs[a].snappedf(0.001), uvs[b].snappedf(0.001), uvs[c].snappedf(0.001)]
		if not cuts.has(kind):
			var shift := ((uvs[a] + uvs[b] + uvs[c]) / 3.0).floor()
			var shape: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
			for plane in rim:
				var kept: Array[Vector3] = []
				for k in shape.size():
					var from := shape[k]
					var to := shape[(k + 1) % shape.size()]
					var over_from := _over(plane, uvs[a] * from.x + uvs[b] * from.y + uvs[c] * from.z - shift)
					var over_to := _over(plane, uvs[a] * to.x + uvs[b] * to.y + uvs[c] * to.z - shift)
					if over_from <= 0.0:
						kept.append(from)
					if over_from * over_to < 0.0:
						kept.append(from.lerp(to, over_from / (over_from - over_to)))
				shape = kept
			cuts[kind] = shape
		var first := points.size()
		var corners: Array[Vector3] = cuts[kind]
		for w in corners:
			points.append(points[a] * w.x + points[b] * w.y + points[c] * w.z)
			normals.append((normals[a] * w.x + normals[b] * w.y + normals[c] * w.z).normalized())
			uvs.append(uvs[a] * w.x + uvs[b] * w.y + uvs[c] * w.z)
		for k in range(2, corners.size()):
			list.append(first)
			list.append(first + k - 1)
			list.append(first + k)
	var trimmed := []
	trimmed.resize(Mesh.ARRAY_MAX)
	trimmed[Mesh.ARRAY_VERTEX] = points
	trimmed[Mesh.ARRAY_NORMAL] = normals
	trimmed[Mesh.ARRAY_TEX_UV] = uvs
	trimmed[Mesh.ARRAY_INDEX] = list
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, trimmed, [], {PLAIN_CARDS: plain})


static func _over(plane: Vector3, uv: Vector2) -> float:
	return plane.x * uv.x + plane.y * uv.y - plane.z
