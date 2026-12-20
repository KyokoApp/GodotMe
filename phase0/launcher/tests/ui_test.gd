extends Node

const UI = preload("res://launcher/ui_config.gd")

func _ready() -> void:
	assert(UI.bytes(1048576.0) == "1.0 MB")
	assert(UI.bytes(1024.0) == "1.0 KB")
	assert(UI.eta(-1.0) == "—")
	assert(UI.eta(61.0) == "1 m 01 d")
	var launcher = load("res://launcher/launcher.tscn").instantiate()
	launcher.set_script(load("res://tests/launcher_test_double.gd"))
	add_child(launcher)
	assert(launcher.get_node("BackgroundImage") is TextureRect)
	assert(launcher.get_node("Center/Content/Panel/Body/Actions/Update") is Button)
	print("OK: format UI dan node launcher")
	get_tree().quit()
