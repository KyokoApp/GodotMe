extends CharacterBody3D
## Lightweight arena enemy. Both enemy types telegraph an area attack before damage.
signal defeated(enemy: Node3D)

var target: CharacterBody3D
var is_boss := false
var max_hp := 20.0
var hp := 20.0
var speed := 1.75
var attack_radius := 1.3
var damage := 12.0
var state := "approach"
var timer := 0.0
var dead := false
var marker: MeshInstance3D
var body_mesh: MeshInstance3D
var bob := 0.0
var home := Vector3.ZERO

func configure(player: CharacterBody3D, boss: bool) -> void:
	target = player
	is_boss = boss
	max_hp = 120.0 if boss else 20.0
	hp = max_hp
	speed = 1.2 if boss else 1.75
	attack_radius = 2.2 if boss else 1.25
	damage = 24.0 if boss else 12.0
	collision_layer = 2
	collision_mask = 1
	add_to_group("arena_enemies")
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.35, 2.2, 1.35) if boss else Vector3(0.8, 1.25, 0.8)
	collision.shape = shape
	collision.position.y = shape.size.y * 0.5
	add_child(collision)
	body_mesh = MeshInstance3D.new()
	body_mesh.name = "BossBody" if boss else "EnemyBody"
	var body := BoxMesh.new()
	body.size = Vector3(1.15, 1.7, 0.95) if boss else Vector3(0.68, 0.85, 0.62)
	body_mesh.mesh = body
	body_mesh.position.y = body.size.y * 0.5 + 0.2
	body_mesh.rotation.z = deg_to_rad(7.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.26, 0.19, 0.21) if boss else Color(0.28, 0.30, 0.29)
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	material.roughness = 1.0
	body_mesh.material_override = material
	add_child(body_mesh)
	var eye_mat := StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(1.0, 0.27, 0.10) if boss else Color(1.0, 0.65, 0.25)
	var eyes := MeshInstance3D.new()
	var eye_mesh := BoxMesh.new()
	eye_mesh.size = Vector3(0.45, 0.06, 0.025) if boss else Vector3(0.30, 0.04, 0.025)
	eyes.mesh = eye_mesh
	eyes.material_override = eye_mat
	eyes.position = Vector3(0, body.size.y * 0.15, -body.size.z * 0.5 - 0.02)
	body_mesh.add_child(eyes)
	marker = MeshInstance3D.new()
	marker.name = "AttackWarning"
	var disk := CylinderMesh.new()
	disk.top_radius = attack_radius
	disk.bottom_radius = attack_radius
	disk.height = 0.015
	disk.radial_segments = 40
	marker.mesh = disk
	var warning := StandardMaterial3D.new()
	warning.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	warning.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	warning.albedo_color = Color(0.96, 0.22, 0.08, 0.34)
	warning.cull_mode = BaseMaterial3D.CULL_DISABLED
	marker.material_override = warning
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.position.y = 0.045
	marker.visible = false
	add_child(marker)

func _physics_process(delta: float) -> void:
	if dead or not is_instance_valid(target) or target.get("hp") <= 0.0:
		return
	bob += delta
	body_mesh.rotation.z = sin(bob * 3.0) * 0.06
	var toward := target.global_position - global_position
	toward.y = 0.0
	var distance := toward.length()
	if distance > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-toward.x, -toward.z), minf(1.0, delta * 6.0))
	if state == "approach":
		# Enemies guard their local section instead of swarming across the map.
		if distance > 6.0:
			if global_position.distance_to(home) > 0.15:
				global_position += (home - global_position).normalized() * speed * delta
			return
		if distance <= attack_radius * 0.78:
			state = "warning"
			timer = 1.15 if is_boss else 0.9
			marker.visible = true
		else:
			global_position += toward.normalized() * speed * delta
	elif state == "warning":
		timer -= delta
		if timer <= 0.0:
			marker.visible = false
			if distance <= attack_radius:
				target.call("receive_arena_damage", damage)
			state = "recovery"
			timer = 1.25 if is_boss else 1.0
	elif state == "recovery":
		timer -= delta
		if timer <= 0.0:
			state = "approach"

func receive_fireball_hit(amount: float, _source: Object, _point: Vector3, _direction: Vector3) -> void:
	if dead:
		return
	hp = maxf(0.0, hp - amount)
	var tween := create_tween()
	body_mesh.scale = Vector3.ONE * 1.12
	tween.tween_property(body_mesh, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_SINE)
	if hp <= 0.0:
		dead = true
		marker.visible = false
		remove_from_group("arena_enemies")
		defeated.emit(self)
		queue_free()
