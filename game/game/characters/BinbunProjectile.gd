extends Node3D
## Binbun's CC0 projectile scene, attached to the existing ballistic projectile.
const EFFECT := "res://game/characters/vfx/binbun/projectile.tscn"
var projectile: Node3D
var visual: Node3D

func configure(owner_projectile: Node3D) -> void:
	projectile = owner_projectile
	var packed := load(EFFECT) as PackedScene
	if packed == null:
		push_error("Binbun projectile effect failed to load")
		return
	visual = packed.instantiate() as Node3D
	visual.name = "BinbunFireVisual"
	add_child(visual)
	_update_visual()

func _process(_delta: float) -> void:
	_update_visual()

func _update_visual() -> void:
	if not is_instance_valid(projectile) or not is_instance_valid(visual):
		return
	var v: Vector3 = projectile.get("velocity")
	if v.length_squared() > 0.001:
		var x := v.normalized()
		var y := (Vector3.UP - x * x.dot(Vector3.UP)).normalized()
		if y.length_squared() > 0.001:
			visual.basis = Basis(x, y, x.cross(y).normalized())
	var age: float = projectile.get("age")
	visual.scale = Vector3.ONE * 0.45 * lerpf(0.18, 1.0, smoothstep(0.0, 0.25, age))
