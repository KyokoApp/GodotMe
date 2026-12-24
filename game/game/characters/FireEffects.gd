extends RefCounted
## Icy flight plume of the thrown skill.

static func add_flames(orb: Node3D, _direction: Vector3) -> void:
	var plume := Node3D.new()
	plume.name = "FirePlume"
	plume.set_script(load("res://game/characters/FirePlume.gd"))
	orb.add_child(plume)
	plume.call("configure", false, orb)
