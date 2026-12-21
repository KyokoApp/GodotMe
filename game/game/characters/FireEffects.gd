extends RefCounted
## Small self-contained Compatibility effects. Impact is spawned only after the
## projectile's physics sweep actually hits an upward-facing surface.

const FLAME_SHADER := "res://game/characters/fire_flame.gdshader"
const IMPACT_AUDIO := "res://game/audio/sfx/fire_impact.wav"

static func add_flames(orb: Node3D, direction: Vector3) -> void:
	var shader := load(FLAME_SHADER) as Shader
	if shader == null:
		return
	# Independent flickering silhouettes rather than a single transparent sphere.
	for i in range(3):
		var flame := MeshInstance3D.new()
		flame.name = "FireFlame%d" % i
		var quad := QuadMesh.new()
		quad.size = Vector2(1.0 - i * 0.13, 1.35 - i * 0.1)
		flame.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("phase_offset", float(i) * 3.7)
		mat.set_shader_parameter("opacity", 0.72 - i * 0.16)
		flame.material_override = mat
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var side := direction.cross(Vector3.UP).normalized()
		flame.position = -direction * (float(i) * 0.27) + Vector3.UP * (0.19 + float(i) * 0.04) + side * (float(i) - 1.0) * 0.12
		orb.add_child(flame)
	var embers := _particles("FireEmbers", 18, 0.45, Color(1.0, 0.55, 0.09), 0.035)
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = 0.25
	embers.direction = Vector3.UP
	embers.spread = 65.0
	embers.initial_velocity_min = 0.4
	embers.initial_velocity_max = 1.8
	embers.gravity = Vector3(0, 0.5, 0)
	orb.add_child(embers)
	embers.emitting = true

static func spawn_ground_impact(parent: Node, point: Vector3, normal: Vector3) -> Node3D:
	var impact := Node3D.new()
	impact.name = "FireGroundImpact"
	parent.add_child(impact)
	impact.global_position = point + normal * 0.025

	var flash := MeshInstance3D.new()
	flash.name = "ImpactFlash"
	var sphere := SphereMesh.new()
	sphere.radius = 0.32
	sphere.height = 0.64
	flash.mesh = sphere
	var flash_mat := StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.albedo_color = Color(1.0, 0.71, 0.23)
	flash.material_override = flash_mat
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	impact.add_child(flash)
	flash.position.y = 0.22
	flash.scale = Vector3.ONE * 0.4
	var flash_tween := impact.create_tween()
	flash_tween.tween_property(flash, "scale", Vector3(2.0, 1.0, 2.0), 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	flash_tween.tween_property(flash, "scale", Vector3.ZERO, 0.16)

	# Short upward tongues make the actual impact read as fire rather than a ball.
	var shader := load(FLAME_SHADER) as Shader
	if shader != null:
		for i in range(3):
			var flame := MeshInstance3D.new()
			flame.name = "ImpactFlame%d" % i
			var quad := QuadMesh.new()
			quad.size = Vector2(0.95, 1.5)
			flame.mesh = quad
			var mat := ShaderMaterial.new()
			mat.shader = shader
			mat.set_shader_parameter("phase_offset", float(i) * 4.9)
			mat.set_shader_parameter("opacity", 0.76)
			flame.material_override = mat
			flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			impact.add_child(flame)
			flame.position = Vector3((float(i) - 1.0) * 0.36, 0.57, 0)
			var fade := impact.create_tween()
			fade.tween_interval(0.12)
			fade.tween_property(mat, "shader_parameter/opacity", 0.0, 0.35)

	# Ground-only shock wave; this is never spawned beneath the player on cast.
	var ring := MeshInstance3D.new()
	ring.name = "ImpactShockwave"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.47
	torus.outer_radius = 0.53
	torus.rings = 24
	torus.ring_segments = 6
	ring.mesh = torus
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1.0, 0.40, 0.07)
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	impact.add_child(ring)
	ring.scale = Vector3.ONE * 0.2
	var ring_tween := impact.create_tween()
	ring_tween.tween_property(ring, "scale", Vector3(3.2, 0.3, 3.2), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ring_tween.tween_property(ring, "scale", Vector3.ZERO, 0.12)

	var sparks := _particles("ImpactEmbers", 24, 0.55, Color(1.0, 0.48, 0.06), 0.055)
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.direction = Vector3.UP
	sparks.spread = 75.0
	sparks.initial_velocity_min = 2.0
	sparks.initial_velocity_max = 5.5
	sparks.gravity = Vector3(0, -7.0, 0)
	impact.add_child(sparks)
	sparks.emitting = true

	var smoke := _particles("ImpactSmoke", 10, 0.65, Color(0.25, 0.23, 0.22, 0.45), 0.16)
	smoke.one_shot = true
	smoke.explosiveness = 1.0
	smoke.direction = Vector3.UP
	smoke.spread = 70.0
	smoke.initial_velocity_min = 0.5
	smoke.initial_velocity_max = 2.2
	smoke.gravity = Vector3(0, 0.7, 0)
	impact.add_child(smoke)
	smoke.emitting = true

	var audio := AudioStreamPlayer3D.new()
	audio.name = "FireImpactAudio"
	audio.stream = _impact_sound()
	audio.volume_db = -4.0
	audio.max_distance = 30.0
	impact.add_child(audio)
	if audio.stream != null:
		audio.play()
	var cleanup := impact.create_tween()
	cleanup.tween_interval(1.0)
	cleanup.tween_callback(impact.queue_free)
	return impact

static func _particles(node_name: String, count: int, lifetime: float, color: Color, radius: float) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.name = node_name
	particles.amount = count
	particles.lifetime = lifetime
	particles.emitting = false
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 6
	mesh.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	particles.mesh = mesh
	return particles

static func _impact_sound() -> AudioStreamWAV:
	if not FileAccess.file_exists(IMPACT_AUDIO):
		return null
	var bytes := FileAccess.get_file_as_bytes(IMPACT_AUDIO)
	if bytes.size() < 44 or bytes.slice(36, 40).get_string_from_ascii() != "data":
		return null
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	stream.stereo = false
	stream.data = bytes.slice(44)
	return stream
