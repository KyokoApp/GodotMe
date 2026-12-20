extends Node

# Game calls /root/BootGuard.game_ready.emit() when its first scene is ready.
signal game_ready

const PACK := "user://game.pck"
const PREV := "user://game_prev.pck"
const TEMP := "user://game_tmp.pck"
const STATE := "user://game_version.json"
const JOURNAL := "user://game_pending.json"
var recovered := false
var recovery_failed := false
var watching := false

func _ready() -> void:
	game_ready.connect(_on_game_ready)
	if FileAccess.file_exists(JOURNAL):
		recovered = true
		recovery_failed = not rollback()

func _rename(from: String, to: String) -> Error:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to))

func _remove(path: String) -> bool:
	return not FileAccess.file_exists(path) or DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK

func _write_json(path: String, data: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	var err := file.get_error()
	file.close()
	if err != OK:
		_remove(tmp)
		return false
	return _rename(tmp, path) == OK

func _journal() -> Variant:
	if not FileAccess.file_exists(JOURNAL):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(JOURNAL))

func local_version() -> int:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(STATE)) if FileAccess.file_exists(STATE) else null
	if data is Dictionary and typeof(data.get("version")) in [TYPE_INT, TYPE_FLOAT]:
		return int(data.version)
	return 0

func install(version: int) -> bool:
	# Journal is written BEFORE moving either file, so interruption is recoverable.
	if FileAccess.file_exists(JOURNAL) or not _remove(PREV):
		return false
	var journal := {"phase": "installing", "had_previous": FileAccess.file_exists(PACK),
		"previous_version": local_version(), "version": version}
	if not _write_json(JOURNAL, journal):
		return false
	if journal.had_previous and _rename(PACK, PREV) != OK:
		rollback()
		return false
	if _rename(TEMP, PACK) != OK:
		rollback()
		return false
	journal.phase = "awaiting_ready"
	if not _write_json(JOURNAL, journal):
		rollback()
		return false
	return true

func rollback() -> bool:
	watching = false
	var journal: Variant = _journal()
	if not journal is Dictionary or not journal.has_all(["phase", "had_previous", "previous_version", "version"]):
		return false # Never guess which PCK is safe if metadata is damaged.
	if journal.had_previous:
		if FileAccess.file_exists(PREV):
			# Record recovery before rename so a crash during recovery can resume.
			journal.phase = "restoring"
			if not _write_json(JOURNAL, journal) or _rename(PREV, PACK) != OK:
				return false
		elif journal.phase not in ["installing", "restoring"] or not FileAccess.file_exists(PACK):
			return false
	else:
		if not _remove(PACK):
			return false
	if not _write_json(STATE, {"version": int(journal.previous_version)}):
		return false
	return _remove(JOURNAL)

func watch_first_boot() -> void:
	watching = true
	var timer := get_tree().create_timer(10.0, true, false, true)
	timer.timeout.connect(_on_timeout)

func _on_timeout() -> void:
	if watching:
		watching = false
		# Leave the journal intact: recovery happens on the next process launch.
		push_warning("Game tidak mengirim sinyal siap dalam 10 detik; rollback pada peluncuran berikutnya.")

func _on_game_ready() -> void:
	if not watching:
		return
	watching = false
	var journal: Variant = _journal()
	if journal is Dictionary and journal.get("phase") == "awaiting_ready":
		if _write_json(STATE, {"version": int(journal.version)}):
			_remove(JOURNAL)
