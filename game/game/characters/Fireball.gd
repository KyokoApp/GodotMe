extends Node3D
## Physics-stepped ballistic projectile. The sweep prevents high-speed tunnelling.
## A target may implement receive_fireball_hit(damage, source, point, direction).
## No enemy or health system is implied by this optional callback.

signal hit(collider: Object, point: Vector3, normal: Vector3)

const SPEED := 24.0 # Twice the horizontal reach at the same gravity and flight time.
const GRAVITY := 9.8
const LIFETIME := 2.0
const DAMAGE := 10.0 # Prototype value; not balanced against enemies yet.

var velocity := Vector3.ZERO
var source: CollisionObject3D
var age := 0.0
var _hit := false
var fire_impact := true
var spear_mode := false
var spear_charge := 0.0
const SPEAR_VISUAL := preload("res://game/characters/SpearVisual.gd")
const SPEAR_MIN_SPEED := 10.0
const SPEAR_MAX_SPEED := 42.0
const SPEAR_GRAVITY := 3.0
const SPEAR_LIFETIME := 3.5

func launch(direction: Vector3, shooter: CollisionObject3D) -> void:
	source = shooter
	velocity = direction.normalized() * (lerpf(SPEAR_MIN_SPEED, SPEAR_MAX_SPEED, clampf(spear_charge, 0.0, 1.0)) if spear_mode else SPEED) + Vector3.UP * (1.3 if spear_mode else 0.7)
	_orient_spear()

func _physics_process(delta: float) -> void:
	if _hit:
		return
	age += delta
	if age >= (SPEAR_LIFETIME if spear_mode else LIFETIME):
		queue_free()
		return
	var start := global_position
	var gravity := SPEAR_GRAVITY if spear_mode else GRAVITY
	var end := start + velocity * delta + Vector3.DOWN * (0.5 * gravity * delta * delta)
	var tip_offset := velocity.normalized() * SPEAR_VISUAL.TIP_FROM_GRIP if spear_mode else Vector3.ZERO
	# On the first tick sweep from the hand through the tip, then sweep the tip.
	var ray_start := start + tip_offset if spear_mode and age > delta * 1.5 else start
	var query := PhysicsRayQueryParameters3D.create(ray_start, end + tip_offset)
	query.collision_mask = 0xffffffff
	query.collide_with_bodies = true
	query.collide_with_areas = true
	query.hit_from_inside = true
	if is_instance_valid(source):
		query.exclude = [source.get_rid()]
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if not result.is_empty():
		_hit = true
		var wind := get_node_or_null("SpearWind")
		if wind != null:
			wind.queue_free()
		global_position = result.position - tip_offset if spear_mode else result.position
		var collider: Object = result.collider
		hit.emit(collider, result.position, result.normal)
		var on_ground: bool = result.normal.y > 0.55
		if fire_impact:
			load("res://game/characters/FireEffects.gd").play_impact_sound(get_parent(), result.position, on_ground)
			if is_instance_valid(source) and source.has_method("on_skill_impact"):
				source.call("on_skill_impact", result.position, result.normal)
		if on_ground and is_instance_valid(source) and source.has_method("on_fireball_ground_hit"):
			source.call("on_fireball_ground_hit", result.position)
		var fresh: bool = not is_instance_valid(source) or not source.has_method("claim_skill_hit") or source.call("claim_skill_hit", collider)
		if fresh and is_instance_valid(collider) and collider.has_method("receive_fireball_hit"):
			if is_instance_valid(source):
				source.set("heavy_hit", true) # SKILL and ULT show the big number.
			collider.call("receive_fireball_hit", DAMAGE, source, result.position, velocity.normalized())
			if is_instance_valid(source):
				source.set("heavy_hit", false)
		if spear_mode:
			get_tree().create_timer(1.2).timeout.connect(queue_free)
		else:
			queue_free()
		return
	global_position = end
	velocity.y -= gravity * delta
	_orient_spear()

func _orient_spear() -> void:
	if spear_mode:
		var model := get_node_or_null("FlightSpear") as Node3D
		if model != null:
			model.basis = SPEAR_VISUAL.aim(velocity)
