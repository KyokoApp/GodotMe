extends RefCounted
## The combat reviews measure one enemy on open, flat ground. This clears the
## middle of the island for them: the other residents and solid props go, the
## large enemy and the arena's artifact move there.

static func open_ground(scene: Node) -> void:
	var world := scene.find_child("Diorama", true, false)
	for enemy in world.get_children():
		if enemy.name.begins_with("WaterMonster"):
			enemy.free()
	world.get_node("Dullahan").free()
	world.get_node("Solids").free()
	world.get_node("Nature").free()
	world.get_node("Grass").free()
	var guard := world.get_node_or_null("ComplexCorrupted")
	if guard != null:
		guard.global_position = Vector3(13.0, 0.0, -5.0)
		guard.home = guard.global_position
		guard.look_at_from_position(guard.home, Vector3(4.0, 0.0, 8.0), Vector3.UP, true)
	world.get_node("HologramArtifact").position = Vector3.ZERO
	world.player.home = Vector3(4.0, 0.05, 8.0)
	world.player.global_position = world.player.home
	world.player._pivot.global_position = world.player._camera_anchor()
