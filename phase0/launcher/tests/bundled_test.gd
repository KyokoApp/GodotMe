extends Node


func _ready() -> void:
	call_deferred("run_test")

func run_test() -> void:
	var launcher = load("res://launcher/launcher.tscn").instantiate()
	launcher.set_script(load("res://tests/launcher_test_double.gd"))
	add_child(launcher)
	assert(launcher._install_bundled_if_newer())
	assert(FileAccess.file_exists(BootGuard.PACK))
	assert(FileAccess.file_exists(BootGuard.JOURNAL))
	assert(BootGuard.rollback())
	assert(not FileAccess.file_exists(BootGuard.PACK))
	# Metadata salah tidak boleh memasang file.
	var file = FileAccess.open("res://bundled/game.json", FileAccess.WRITE)
	file.store_string('{"version":1,"size":4,"sha256":"bad"}')
	file.close()
	assert(not launcher._install_bundled_if_newer())
	assert(not FileAccess.file_exists(BootGuard.PACK))
	# Paket dengan versi sama tidak menggantikan paket yang sudah terpasang.
	file = FileAccess.open(BootGuard.PACK, FileAccess.WRITE)
	file.store_string("old")
	file.close()
	assert(BootGuard._write_json(BootGuard.STATE, {"version": 1}))
	assert(not launcher._install_bundled_if_newer())
	assert(FileAccess.get_file_as_string(BootGuard.PACK) == "old")
	print("OK: bundel diverifikasi, journal dan rollback, hash salah ditolak")
	get_tree().quit()
