extends Node3D
## The puffs are emitted at prior world positions, not parented to the moving
## projectile. Direction, gravity and turns therefore define the tail path.

const SPACING := 0.20
const PUFF_LIFETIME := 0.24
const MAX_PER_TICK := 8

var projectile: Node3D
var fire_texture: Texture2D
var fire_shader: Shader
var _last_sample := Vector3.ZERO
var _ready_to_sample := false
var _serial := 0

func configure(ball: Node3D, texture: Texture2D, shader: Shader) -> void:
	projectile = ball
	fire_texture = texture
	fire_shader = shader
	_last_sample = ball.global_position
	_ready_to_sample = true

func _physics_process(_delta: float) -> void:
	if not _ready_to_sample:
		return
	if not is_instance_valid(projectile) or projectile.is_queued_for_deletion():
		if get_child_count() == 0:
			queue_free()
		return
	var displacement := projectile.global_position - _last_sample
	var distance := displacement.length()
	if distance < SPACING:
		return
	var step := displacement / distance
	var count := mini(int(distance / SPACING), MAX_PER_TICK)
	for i in range(count):
		_last_sample += step * SPACING
		_add_puff(_last_sample)
	# Large teleport/reposition events must not create an unbounded trail.
	if distance > SPACING * MAX_PER_TICK:
		_last_sample = projectile.global_position

func _add_puff(world_position: Vector3) -> void:
	if fire_texture == null or fire_shader == null:
		return
	var puff := MeshInstance3D.new()
	puff.name = "FireTrailPuff%d" % _serial
	_serial += 1
	var quad := QuadMesh.new()
	quad.size = Vector2(0.32, 0.32)
	puff.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = fire_shader
	material.set_shader_parameter("fire_texture", fire_texture)
	material.set_shader_parameter("phase_offset", float(_serial * 7))
	material.set_shader_parameter("opacity", 0.55)
	puff.material_override = material
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puff)
	puff.global_position = world_position
	var tween := puff.create_tween().set_parallel(true)
	tween.tween_property(puff, "position:y", puff.position.y + 0.035, PUFF_LIFETIME)
	tween.tween_property(puff, "scale", Vector3.ONE * 0.45, PUFF_LIFETIME)
	tween.tween_property(material, "shader_parameter/opacity", 0.0, PUFF_LIFETIME)
	tween.chain().tween_callback(puff.queue_free)
