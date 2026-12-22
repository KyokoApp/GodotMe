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
	_add_toon_flash(impact)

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

# Small camera-independent, four-point toon flash; no concentric shockwave.
static func _add_toon_flash(parent: Node3D) -> void:
	var flash := MeshInstance3D.new()
	flash.name = "ToonImpactFlash"
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(8):
		var a := TAU * float(i) / 8.0
		var b := TAU * float(i + 1) / 8.0
		var ra := 0.34 if i % 2 == 0 else 0.08
		var rb := 0.34 if (i + 1) % 2 == 0 else 0.08
		mesh.add_vertex(Vector3.ZERO)
		mesh.add_vertex(Vector3(cos(a) * ra, sin(a) * ra, 0.0))
		mesh.add_vertex(Vector3(cos(b) * rb, sin(b) * rb, 0.0))
	flash.mesh = mesh.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.77, 0.35, 0.85)
	flash.material_override = mat
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(flash)
	flash.scale = Vector3.ONE * 0.35
	var tw := flash.create_tween().set_parallel(true)
	tw.tween_property(flash, "scale", Vector3.ONE * 1.1, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.12)
	tw.chain().tween_callback(flash.queue_free)

static func spawn_contact_impact(parent: Node, point: Vector3, normal: Vector3) -> Node3D:
	var impact := Node3D.new()
	impact.name = "FireContactImpact"
	parent.add_child(impact)
	impact.global_position = point + normal * 0.025
	_add_toon_flash(impact)
	var audio := AudioStreamPlayer3D.new()
	audio.name = "FireImpactAudio"
	audio.stream = _impact_sound()
	audio.volume_db = -6.0
	audio.max_distance = 30.0
	impact.add_child(audio)
	if audio.stream != null:
		audio.play()
	var cleanup := impact.create_tween()
	cleanup.tween_interval(0.75)
	cleanup.tween_callback(impact.queue_free)
	return impact

static func _particles(node_name: String, count: int, lifetime: float, color: Color, radius: float) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.name = node_name
	particles.amount = count
	particles.lifetime = lifetime
	particles.emitting = false
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
