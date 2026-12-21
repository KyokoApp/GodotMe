extends RefCounted
## Small self-contained Compatibility effects. Impact is spawned only after the
## projectile's physics sweep actually hits an upward-facing surface.

const IMPACT_AUDIO := "res://game/audio/sfx/fire_impact.wav"

static func add_flames(orb: Node3D, _direction: Vector3) -> void:
	var plume := Node3D.new()
	plume.name = "FirePlume"
	plume.set_script(load("res://game/characters/FirePlume.gd"))
	orb.add_child(plume)
	plume.call("configure", false, orb)

static func spawn_ground_impact(parent: Node, point: Vector3, normal: Vector3) -> Node3D:
	var impact := Node3D.new()
	impact.name = "FireGroundImpact"
	parent.add_child(impact)
	impact.global_position = point + normal * 0.025
	impact.scale = Vector3.ONE * 0.68

	var plume := Node3D.new()
	plume.name = "GroundFirePlume"
	plume.set_script(load("res://game/characters/FirePlume.gd"))
	impact.add_child(plume)
	plume.call("configure", true)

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
