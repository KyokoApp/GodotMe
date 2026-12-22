extends Node3D
## Brief, tapered wind streaks surrounding the spear, never a ring or impact.
## Follows actual flight direction; magnitude responds to charge.
var power := 0.0
var age := 0.0
var lifetime := 0.0
var streaks: Array[MeshInstance3D] = []
var materials: Array[StandardMaterial3D] = []

func configure(charge: float, direction: Vector3) -> void:
	power = clampf(charge, 0.0, 1.0)
	lifetime = lerpf(0.20, 0.65, power)
	_orient(direction)
	# Slim tapered blades spaced around, not on top of, the existing fire plume.
	var count := 3 + int(round(power * 4.0))
	for i in range(count):
		var angle := TAU * float(i) / float(count) + 0.45
		var radius := lerpf(0.27, 0.60, power) + 0.06 * float(i % 2)
		var length := lerpf(0.32, 1.5, power) * (0.7 + 0.15 * float(i % 3))
		var width := lerpf(0.018, 0.055, power)
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_uv(Vector2(0.5, 0))
		surface.add_vertex(Vector3(0, 0, -length * 0.25))
		surface.set_uv(Vector2(0, 0.25))
		surface.add_vertex(Vector3(-width, 0, 0))
		surface.set_uv(Vector2(0.5, 1))
		surface.add_vertex(Vector3(0, 0, length))
		surface.set_uv(Vector2(0.5, 0))
		surface.add_vertex(Vector3(0, 0, -length * 0.25))
		surface.set_uv(Vector2(0.5, 1))
		surface.add_vertex(Vector3(0, 0, length))
		surface.set_uv(Vector2(1, 0.25))
		surface.add_vertex(Vector3(width, 0, 0))
		var blade := MeshInstance3D.new()
		blade.mesh = surface.commit()
		blade.position = Vector3(cos(angle) * radius, sin(angle) * radius, 0.1 + float(i % 3) * 0.14)
		blade.rotation.z = angle
		blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(0.74, 0.94, 1.0, 0.0)
		blade.material_override = material
		add_child(blade)
		streaks.append(blade)
		materials.append(material)

func _process(delta: float) -> void:
	age += delta
	if age >= lifetime:
		queue_free()
		return
	var phase := age / lifetime
	var fade := smoothstep(0.0, 0.12, phase) * (1.0 - smoothstep(0.45, 1.0, phase))
	for i in range(streaks.size()):
		materials[i].albedo_color.a = fade * lerpf(0.24, 0.70, power)
		streaks[i].position.z += delta * lerpf(0.7, 2.4, power)
	var projectile := get_parent()
	if projectile != null:
		_orient(projectile.get("velocity"))

func _orient(direction: Vector3) -> void:
	if direction.length_squared() > 0.001:
		var up := Vector3.RIGHT if absf(direction.normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP
		global_basis = Basis.looking_at(direction.normalized(), up)
