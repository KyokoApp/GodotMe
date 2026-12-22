extends Node3D
## Small adapter for PYROLUX Lite's MIT-licensed billboard-puff shader.
## One mesh/draw call; no shockwave, torus, decal, or light stacking.

const SHADER_PATH := "res://game/characters/vfx/pyrolux/puff.gdshader"
var _material: ShaderMaterial
var _mesh_node: MeshInstance3D
var _age := 0.0
var _burst := false
var _projectile: Node3D

func configure(burst: bool, projectile: Node3D = null) -> void:
	_burst = burst
	_projectile = projectile
	var shader := load(SHADER_PATH) as Shader
	if shader == null:
		push_warning("PYROLUX fire shader missing")
		return
	_material = ShaderMaterial.new()
	_material.shader = shader
	var params := {
		"mode": 1 if burst else 0,
		"kind": 2 if burst else 0,
		"shape": 5,
		"shape_size": Vector3(0.15 if burst else 0.065, 0, 0),
		"spawn_offset": Vector3(0, 0.10, 0) if burst else Vector3.ZERO,
		"spread_mode": 1 if burst else 0,
		"spread": 0.8 if burst else 0.35,
		"velocity": Vector3(0, 2.4 if burst else 0.25, 0),
		"drag": 3.4 if burst else 0.0,
		"buoyancy": 0.35 if burst else 0.0,
		"turbulence": 0.10 if burst else 0.015,
		"lifetime": 0.85 if burst else 0.22,
		"lifetime_var": 0.16,
		"spawn_window": 0.04,
		"size_start": 0.16 if burst else 0.19,
		"size_end": 0.33 if burst else 0.075,
		"size_curve": 0.5,
		"heat": 1.2,
		"cool_rate": 1.6 if burst else 0.6,
		"flame_opacity": 0.62 if burst else 0.5,
		"smoke_opacity": 0.12,
		"col_cool": Color(0.65, 0.035, 0.002),
		"col_hot": Color(1.0, 0.22, 0.012),
		"col_core": Color(1.0, 0.52, 0.06),
		"col_smoke": Color(0.12, 0.08, 0.06, 0.4),
		"col_glow": Color(1.0, 0.25, 0.02),
		"emission": 0.45,
		"fade_in": 0.02,
		"fade_out": 0.5,
		"inherit": 0.9,
		"octaves": 2,
		"near_fade": 0.05,
		"stretch": 0.0,
	}
	for key in params:
		_material.set_shader_parameter(key, params[key])
	var mesh_node := MeshInstance3D.new()
	_mesh_node = mesh_node
	mesh_node.name = "ImpactFlameBurst" if burst else "FireCore"
	mesh_node.mesh = _quads(18 if burst else 12)
	mesh_node.material_override = _material
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader places vertices in world coordinates.
	mesh_node.top_level = true
	mesh_node.custom_aabb = AABB(global_position - Vector3.ONE * 5.0, Vector3.ONE * 10.0)
	add_child(mesh_node)
	mesh_node.global_transform = Transform3D.IDENTITY
	_update_shader()

func _process(delta: float) -> void:
	_age += delta
	_update_shader()

func _update_shader() -> void:
	if _material == null:
		return
	_material.set_shader_parameter("time", _age)
	_material.set_shader_parameter("age", _age if _burst else -1.0)
	_material.set_shader_parameter("em_origin", global_position)
	if _mesh_node != null:
		_mesh_node.custom_aabb = AABB(global_position - Vector3.ONE * 5.0, Vector3.ONE * 10.0)
	if not _burst and is_instance_valid(_projectile):
		# Shader puffs are positioned in world space, so scaling the Node3D
		# would not scale them. Grow their actual shader sizes instead.
		var projectile_age: float = _projectile.get("age")
		var growth := lerpf(0.18, 1.0, smoothstep(0.0, 0.25, projectile_age))
		_material.set_shader_parameter("size_start", 0.19 * growth)
		_material.set_shader_parameter("size_end", 0.075 * growth)
		_material.set_shader_parameter("shape_size", Vector3(0.065 * growth, 0.0, 0.0))
		_material.set_shader_parameter("inherit", 0.9 * growth)
		_material.set_shader_parameter("turbulence", 0.015 * growth)
		_material.set_shader_parameter("velocity", Vector3(0.0, 0.25 * growth, 0.0))
		_material.set_shader_parameter("em_velocity", _projectile.get("velocity"))

# PYROLUX's shader consumes an element index in vertex.x and corners in UV.
static func _quads(count: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in range(count):
		for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			verts.append(Vector3(float(i), corner.y, 0))
			uvs.append(corner)
		var b := i * 4
		indices.append_array(PackedInt32Array([b, b + 1, b + 3, b, b + 3, b + 2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
