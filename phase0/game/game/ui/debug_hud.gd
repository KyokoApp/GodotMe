extends Label

var elapsed := 0.0

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= 0.5:
		elapsed = 0.0
		text = "FPS: %d\nNode: %d" % [Engine.get_frames_per_second(), get_tree().get_node_count()]
