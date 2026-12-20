extends "res://launcher/launcher.gd"

var last_failure := ""
var started := false

func _ready() -> void:
	pass

func _fallback(message: String) -> void:
	last_failure = message

func _start_game(_is_update := false) -> void:
	started = true
