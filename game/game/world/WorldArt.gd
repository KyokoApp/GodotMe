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


## A plant seen from very far: of its leaf cards only every `keep`-th stays, grown
## so that the crown looks as full; bark goes by its coarsest version, or with
## `cell` metres by corners joined within such cells.
static func thinned(source: ArrayMesh, leaves: Array, keep: int, cell := 0.0) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var paint := source.surface_get_material(surface)
		if paint in leaves:
			# Triangles that share a corner are one card.
			var card := PackedInt32Array()
			card.resize(points.size())
			for i in points.size():
				card[i] = i
			for i in range(0, indices.size(), 3):
				var low := mini(card[indices[i]], mini(card[indices[i + 1]], card[indices[i + 2]]))
				for k in 3:
					card[indices[i + k]] = low
			var number := {}
			var middle := {}
			var count := {}
			for i in points.size():
				var own := card[i]
				if not number.has(own):
					number[own] = number.size()
					middle[own] = Vector3.ZERO
					count[own] = 0
				middle[own] += points[i]
				count[own] += 1
			var fewer := PackedInt32Array()
			for i in range(0, indices.size(), 3):
				if number[card[indices[i]]] % keep == 0:
					fewer.append_array([indices[i], indices[i + 1], indices[i + 2]])
			for i in points.size():
				var heart: Vector3 = middle[card[i]] / float(count[card[i]])
				points[i] = heart + (points[i] - heart) * sqrt(float(keep)) * 0.92
			arrays[Mesh.ARRAY_VERTEX] = points
			arrays[Mesh.ARRAY_INDEX] = fewer
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		elif cell > 0.0:
			var first := {}
			for i in points.size():
				var at := Vector3i((points[i] / cell).round())
				if not first.has(at):
					first[at] = i
			var joined := PackedInt32Array()
			var known := {}
			for i in range(0, indices.size(), 3):
				var a: int = first[Vector3i((points[indices[i]] / cell).round())]
				var b: int = first[Vector3i((points[indices[i + 1]] / cell).round())]
				var c: int = first[Vector3i((points[indices[i + 2]] / cell).round())]
				var corners := [a, b, c]
				corners.sort()
				var own := Vector3i(corners[0], corners[1], corners[2])
				if a != b and b != c and c != a and not known.has(own):
					known[own] = true
					joined.append_array([a, b, c])
			if joined.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = joined
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		else:
			var maker := ImporterMesh.new()
			maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
			maker.generate_lods(60.0, 25.0, [])
			var last := maker.get_surface_lod_count(0) - 1
			if last >= 0:
				arrays[Mesh.ARRAY_INDEX] = maker.get_surface_lod_indices(0, last)
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(result.get_surface_count() - 1, paint)
	return result
