extends Node3D
## Physics-stepped ballistic projectile. The sweep prevents high-speed tunnelling.
## A target may implement receive_fireball_hit(damage, source, point, direction).
## No enemy or health system is implied by this optional callback.

signal hit(collider: Object, point: Vector3, normal: Vector3)

const SPEED := 12.0
const GRAVITY := 9.8
const LIFETIME := 2.0
const DAMAGE := 10.0 # Prototype value; not balanced against enemies yet.

var velocity := Vector3.ZERO
var source: CollisionObject3D
var age := 0.0
var _hit := false

func launch(direction: Vector3, shooter: CollisionObject3D) -> void:
	source = shooter
	velocity = direction.normalized() * SPEED + Vector3.UP * 0.7

func _physics_process(delta: float) -> void:
	if _hit:
		return
	age += delta
	if age >= LIFETIME:
		queue_free()
		return
	var start := global_position
	var end := start + velocity * delta + Vector3.DOWN * (0.5 * GRAVITY * delta * delta)
	var query := PhysicsRayQueryParameters3D.create(start, end)
	query.collision_mask = 0xffffffff
	query.collide_with_bodies = true
	query.collide_with_areas = true
	query.hit_from_inside = true
	if is_instance_valid(source):
		query.exclude = [source.get_rid()]
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if not result.is_empty():
		_hit = true
		global_position = result.position
		var collider: Object = result.collider
		hit.emit(collider, result.position, result.normal)
		if result.normal.y > 0.55:
			var effects = load("res://game/characters/FireEffects.gd")
			if effects != null:
				effects.spawn_ground_impact(get_parent(), result.position, result.normal)
			if is_instance_valid(source) and source.has_method("on_fireball_ground_hit"):
				source.call("on_fireball_ground_hit", result.position)
		if is_instance_valid(collider) and collider.has_method("receive_fireball_hit"):
			collider.call("receive_fireball_hit", DAMAGE, source, result.position, velocity.normalized())
		queue_free()
		return
	global_position = end
	velocity.y -= GRAVITY * delta
	var streak := get_node_or_null("MagicTrail") as MeshInstance3D
	if streak != null and velocity.length_squared() > 0.0001:
		var forward := velocity.normalized()
		streak.position = -forward * 0.48
		streak.look_at(streak.global_position + forward, Vector3.UP if absf(forward.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT)
