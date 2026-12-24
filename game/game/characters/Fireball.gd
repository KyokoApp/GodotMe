extends Node3D
## Physics-stepped ballistic projectile. The sweep prevents high-speed tunnelling.
## A target may implement receive_fireball_hit(damage, source, point, direction).
## No enemy or health system is implied by this optional callback.

signal hit(collider: Object, point: Vector3, normal: Vector3)

const SPEED := 10.0
const LIFT := 1.3
const GRAVITY := 3.0
const LIFETIME := 3.5
const DAMAGE := 10.0 # Prototype value; not balanced against enemies yet.

var velocity := Vector3.ZERO
var source: CollisionObject3D
var age := 0.0
var _hit := false
var fire_impact := true

func launch(direction: Vector3, shooter: CollisionObject3D) -> void:
	source = shooter
	velocity = direction.normalized() * SPEED + Vector3.UP * LIFT

func _physics_process(delta: float) -> void:
	if _hit:
		return
	delta /= Engine.time_scale # Hers, so it does not slow down with the world.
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
		var on_ground: bool = result.normal.y > 0.55
		if fire_impact:
			if is_instance_valid(source) and source.has_method("on_skill_impact"):
				source.call("on_skill_impact", result.position, result.normal)
		if on_ground and is_instance_valid(source) and source.has_method("on_fireball_ground_hit"):
			source.call("on_fireball_ground_hit", result.position)
		if is_instance_valid(collider) and collider.has_method("receive_fireball_hit"):
			# The caster knows whether a slash of this cast was there first.
			var amount: float = source.call("skill_damage", collider) if is_instance_valid(source) and source.has_method("skill_damage") else DAMAGE
			collider.call("receive_fireball_hit", amount, source, result.position, velocity.normalized())
			if is_instance_valid(source):
				source.set("heavy_hit", false)
		queue_free()
		return
	global_position = end
	velocity.y -= GRAVITY * delta
