class_name WorldArt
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
## Surfaces with a material in `whole` keep all their triangles.
static func with_lods(source: ArrayMesh, whole: Array = []) -> ArrayMesh:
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
		if maker.get_surface_material(surface) not in whole:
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


## A crown is hundreds of leaf cards deep in each other. One mesh per side it can
## be seen from, all alike but with the cards of that side first, so the ones
## behind them are already covered and never shaded.
static func sorted_by_side(source: ArrayMesh, leaves: Array, sides: int) -> Array[ArrayMesh]:
	var result: Array[ArrayMesh] = []
	for side in sides:
		result.append(ArrayMesh.new())
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for side in sides:
			if source.surface_get_material(surface) in leaves:
				var angle := TAU * side / sides
				var toward := Vector3(sin(angle), 0.0, cos(angle))
				var order: Array[Vector2] = []
				for card in indices.size() / 6: # Two triangles, four corners.
					var at := indices[card * 6] / 4 * 4
					order.append(Vector2(-toward.dot(points[at] + points[at + 1] + points[at + 2] + points[at + 3]), card))
				order.sort()
				var list := PackedInt32Array()
				for entry in order:
					list.append_array(indices.slice(int(entry.y) * 6, int(entry.y) * 6 + 6))
				arrays[Mesh.ARRAY_INDEX] = list
			result[side].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			result[side].surface_set_material(surface, source.surface_get_material(surface))
	return result
