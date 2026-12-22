extends Node3D
## Web-only replacement: keeps MagicThunder's damage/timing unchanged while
## rendering a lightweight native Godot particle trail without GDExtension.
var projectile: Node3D

func configure(_effect_name: String, source_projectile: Node3D) -> void:
	projectile = source_projectile
	global_position = projectile.global_position
	var sparks := CPUParticles3D.new()
	sparks.name = "WebThunderSparks"
	sparks.amount = 22
	sparks.lifetime = 0.35
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.15
	sparks.direction = Vector3(0, 1, 0)
	sparks.spread = 180.0
	sparks.initial_velocity_min = 0.3
	sparks.initial_velocity_max = 1.5
	sparks.gravity = Vector3.ZERO
	sparks.scale_amount_min = 0.025
	sparks.scale_amount_max = 0.07
	var mesh := SphereMesh.new()
	mesh.radius = 0.06
	mesh.height = 0.12
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.55, 0.8, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.5, 1.0)
	mesh.material = mat
	sparks.mesh = mesh
	add_child(sparks)
	sparks.emitting = true
	get_tree().create_timer(12.0).timeout.connect(queue_free)

func _process(_delta: float) -> void:
	if is_instance_valid(projectile) and not projectile.is_queued_for_deletion():
		global_position = projectile.global_position
	else:
		queue_free()
