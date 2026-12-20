extends Control

# Ganti dengan URL HTTPS manifest yang Anda kontrol sebelum membangun APK.
const VERSION_URL := "https://github.com/KyokoApp/GodotMe/releases/latest/download/version.json"
const RedirectPolicy = preload("res://launcher/redirect_policy.gd")
const UI = preload("res://launcher/ui_config.gd")
const MAX_REDIRECTS := 5
# Kunci publik contoh tidak memiliki private key. WAJIB ganti sebelum ekspor.
const PUBLIC_KEY_PEM := """-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAutoQ4umT9fcLHMSdMqgu
SeMTHibEMGGBmZx+zojSb4m7bxcSTQE/ffPe0q8CnHYaC6T1pMcpobT5ju2J5SnK
QGe1neC/4aX7Ha+Xl04gcuIaq/+hIBIMRS2TYlJYP/O57rKpa3XJlpTRyK1Jvo3l
Il5GICgCh0WRb+JYVjnKyJa2yasNEarmsMOKdHiN6W4hZVNHylroQ3ly+RUZqPy6
GkSINe8EDSV+D1nBS8fcxRmuabqK0EAbD7yo6SorObVHstWf2nWhwuUp4cv6MU0H
m5dgsiciiWQRT/rd0cfC7QrQ1Worfg2q1QpS+oQahrFLHQtZswyaRviFlqL1VIE1
gQIDAQAB
-----END PUBLIC KEY-----
"""
const PACK := "user://game.pck"
const TEMP := "user://game_tmp.pck"
const STATE := "user://game_version.json"
const ENTRY := "res://game/main.tscn"
const BUNDLED_PACK := "res://bundled/game.pck"
const BUNDLED_META := "res://bundled/game.json"

@onready var progress: ProgressBar = $Center/Content/Progress
@onready var status: Label = $Center/Content/Status
@onready var retry: Button = $Center/Content/Retry
@onready var version_label: Label = $Center/Content/Panel/Body/Version
@onready var message: Label = $Center/Content/Panel/Body/Message
@onready var quota: Label = $Center/Content/Panel/Body/Quota
@onready var update_button: Button = $Center/Content/Panel/Body/Actions/Update
@onready var later_button: Button = $Center/Content/Panel/Body/Actions/Later
@onready var detail: Label = $Center/Content/Detail
@onready var tip: Label = $Center/Content/Tip
var download: HTTPRequest
var expected_size: int = 0
var busy := false
var pending_manifest: Dictionary = {}
var update_attempt := false
var download_started := 0
var target_progress := 0.0
var tip_elapsed := 0.0
var tip_index := 0
var verifying := false
var spinner_time := 0.0

func _ready() -> void:
	$Center/Content/Title.text = UI.TITLE
	$Center/Content/Subtitle.text = UI.SUBTITLE
	retry.text = UI.RETRY
	update_button.text = UI.UPDATE
	later_button.text = UI.LATER
	tip.text = UI.TIP_PREFIX + UI.TIPS[0]
	version_label.text = UI.VERSION % [str(BootGuard.local_version()), UI.UNKNOWN]
	retry.pressed.connect(_check)
	update_button.pressed.connect(_on_update_pressed)
	later_button.pressed.connect(_on_later_pressed)
	_check()

func _process(delta: float) -> void:
	tip_elapsed += delta
	if tip_elapsed >= 5.0:
		tip_elapsed = fmod(tip_elapsed, 5.0)
		tip_index = (tip_index + 1) % UI.TIPS.size()
		tip.text = UI.TIP_PREFIX + UI.TIPS[tip_index]
	if download != null and expected_size > 0:
		var received := download.get_downloaded_bytes()
		var elapsed := maxf((Time.get_ticks_msec() - download_started) / 1000.0, 0.001)
		var speed := received / elapsed
		var remaining := (expected_size - received) / speed if speed > 0.0 else -1.0
		target_progress = clampf(received * 100.0 / expected_size, 0.0, 100.0)
		status.text = UI.DOWNLOADING
		detail.text = UI.DETAIL % [UI.bytes(received), UI.bytes(expected_size), UI.bytes(speed), UI.eta(remaining)]
	if verifying:
		spinner_time += delta
		status.text = UI.VERIFYING + "  " + ["|", "/", "-", "\\"][int(spinner_time * 6.0) % 4]
	progress.value = move_toward(progress.value, target_progress, delta * 55.0)

func _on_update_pressed() -> void:
	if pending_manifest.is_empty():
		return
	var manifest := pending_manifest
	pending_manifest = {}
	update_button.hide()
	later_button.hide()
	quota.hide()
	message.text = ""
	update_attempt = true
	await _download_pack(manifest)

func _on_later_pressed() -> void:
	pending_manifest = {}
	if FileAccess.file_exists(PACK):
		_start_game()

func _check() -> void:
	if busy:
		return
	busy = true
	retry.hide()
	progress.value = 0
	target_progress = 0
	update_attempt = false
	message.text = ""
	detail.text = ""
	quota.hide()
	update_button.hide()
	later_button.hide()
	version_label.text = UI.VERSION % [str(BootGuard.local_version()), UI.UNKNOWN]
	if BootGuard.recovery_failed:
		BootGuard.recovery_failed = not BootGuard.rollback()
		if not BootGuard.recovery_failed:
			BootGuard.recovered = true
			busy = false
			_check()
			return
		busy = false
		status.text = UI.FAILED_RECOVERY
		retry.show()
		return
	if BootGuard.recovered:
		# Do not immediately reinstall the failed version during the same launch.
		BootGuard.recovered = false
		_fallback(UI.RECOVERED)
		return
	# Paket bawaan selalu dipasang lewat journal yang sama seperti update jaringan.
	if _install_bundled_if_newer():
		_start_game(true)
		return
	if FileAccess.file_exists(BootGuard.JOURNAL):
		busy = false
		status.text = UI.RESTART_RECOVERY
		retry.show()
		return
	status.text = UI.CHECKING
	if not VERSION_URL.begins_with("https://"):
		_fallback(UI.BAD_URL)
		return
	var response: Array = await _get_bytes(VERSION_URL, 65536)
	if response.is_empty() or response[0] != HTTPRequest.RESULT_SUCCESS or response[1] != 200:
		_fallback(UI.OFFLINE)
		return
	var bytes: PackedByteArray = response[3]
	var signature: Array = await _get_bytes(VERSION_URL + ".sig", 8192)
	if signature.is_empty() or signature[0] != HTTPRequest.RESULT_SUCCESS or signature[1] != 200:
		_fallback(UI.NO_SIGNATURE)
		return
	if not _verify_manifest(bytes, signature[3]):
		_fallback(UI.BAD_SIGNATURE)
		return
	# Parse only after authenticating the exact bytes received.
	var manifest: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if not _valid_manifest(manifest):
		_fallback(UI.BAD_MANIFEST)
		return
	version_label.text = UI.VERSION % [str(BootGuard.local_version()), str(int(manifest.version))]
	if FileAccess.file_exists(PACK) and int(manifest.version) <= BootGuard.local_version():
		_start_game()
		return
	pending_manifest = manifest
	status.text = UI.READY
	message.text = UI.SIZE % UI.bytes(float(manifest.size))
	quota.text = UI.QUOTA
	quota.visible = int(manifest.size) > 50 * 1024 * 1024
	update_button.show()
	later_button.text = UI.LATER
	later_button.visible = FileAccess.file_exists(PACK)

func _install_bundled_if_newer() -> bool:
	if not FileAccess.file_exists(BUNDLED_PACK) or not FileAccess.file_exists(BUNDLED_META):
		return false
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(BUNDLED_META))
	if not meta is Dictionary or not meta.has_all(["version", "size", "sha256"]):
		return false
	if typeof(meta.version) not in [TYPE_INT, TYPE_FLOAT] or typeof(meta.size) not in [TYPE_INT, TYPE_FLOAT] or not meta.sha256 is String:
		return false
	if meta.version < 1 or meta.version > 2147483647 or meta.version != floor(meta.version) or meta.size < 1 or meta.size > 2147483647 or meta.size != floor(meta.size):
		return false
	if FileAccess.file_exists(PACK) and int(meta.version) <= BootGuard.local_version():
		return false
	var source := FileAccess.open(BUNDLED_PACK, FileAccess.READ)
	if source == null or source.get_length() != int(meta.size):
		return false
	_remove_temp()
	var dest := FileAccess.open(TEMP, FileAccess.WRITE)
	if dest == null:
		return false
	while source.get_position() < source.get_length():
		var chunk := source.get_buffer(mini(1048576, source.get_length() - source.get_position()))
		if chunk.is_empty():
			dest.close()
			_remove_temp()
			return false
		dest.store_buffer(chunk)
		if dest.get_error() != OK:
			dest.close()
			_remove_temp()
			return false
	dest.flush()
	var error := dest.get_error()
	dest.close()
	source.close()
	if error != OK or FileAccess.get_sha256(TEMP).to_lower() != meta.sha256.to_lower():
		_remove_temp()
		return false
	if not BootGuard.install(int(meta.version)):
		_remove_temp()
		return false
	return true

func _get_bytes(url: String, limit: int) -> Array:
	return await _request_following_redirects(url, limit, false)

func _request_following_redirects(url: String, limit: int, to_file: bool) -> Array:
	var current := url
	for redirect_count in range(MAX_REDIRECTS + 1):
		# Tidak pernah menyerahkan URL non-HTTPS kepada HTTPRequest.
		current = RedirectPolicy.normalize(current)
		if current.is_empty():
			return []
		var request := HTTPRequest.new()
		request.timeout = 120.0 if to_file else 30.0
		# Godot mengembalikan RESULT_REDIRECT_LIMIT_REACHED untuk 3xx di sini.
		request.max_redirects = 0
		if to_file:
			_remove_temp()
			request.download_file = TEMP
			download = request
		else:
			request.body_size_limit = limit
		add_child(request)
		if request.request(current) != OK:
			request.queue_free()
			if to_file:
				download = null
			return []
		var response: Array = await request.request_completed
		request.queue_free()
		if to_file:
			download = null
		if response[0] == HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED and response[1] in [301, 302, 303, 307, 308]:
			if redirect_count == MAX_REDIRECTS:
				return []
			var location := RedirectPolicy.location_header(response[2])
			current = RedirectPolicy.resolve(current, location)
			if current.is_empty():
				return []
			continue
		return response
	return []

func _verify_manifest(bytes: PackedByteArray, signature: PackedByteArray) -> bool:
	var key := CryptoKey.new()
	if key.load_from_string(PUBLIC_KEY_PEM, true) != OK:
		return false
	var hash := HashingContext.new()
	if hash.start(HashingContext.HASH_SHA256) != OK or hash.update(bytes) != OK:
		return false
	return Crypto.new().verify(HashingContext.HASH_SHA256, hash.finish(), signature, key)

func _valid_manifest(m: Variant) -> bool:
	if not m is Dictionary:
		return false
	if not m.has_all(["version", "url", "size", "sha256"]):
		return false
	if not (typeof(m.version) in [TYPE_INT, TYPE_FLOAT] and typeof(m.size) in [TYPE_INT, TYPE_FLOAT]):
		return false
	if m.version < 1 or m.version != floor(m.version) or m.version > 2147483647:
		return false
	if m.size < 1 or m.size != floor(m.size) or m.size > 2147483647:
		return false
	if not m.url is String or not RedirectPolicy.is_https(m.url):
		return false
	if not m.sha256 is String or m.sha256.length() != 64:
		return false
	for c in m.sha256.to_lower():
		if not c in "0123456789abcdef":
			return false
	return true

func _download_pack(m: Dictionary) -> void:
	# HTTPRequest.download_file memulai ulang unduhan; file parsial lama dibuang.
	_remove_temp()
	expected_size = int(m.size)
	download_started = Time.get_ticks_msec()
	status.text = UI.DOWNLOADING
	var response: Array = await _request_following_redirects(m.url, 0, true)
	if response.is_empty() or response[0] != HTTPRequest.RESULT_SUCCESS or response[1] != 200:
		_remove_temp()
		_fallback(UI.DOWNLOAD_FAILED)
		return
	status.text = UI.VERIFYING
	verifying = true
	await get_tree().process_frame
	var file := FileAccess.open(TEMP, FileAccess.READ)
	if file == null:
		verifying = false
		_remove_temp()
		_fallback(UI.READ_FAILED)
		return
	var actual_size := file.get_length()
	var hash := HashingContext.new()
	var hash_ok := hash.start(HashingContext.HASH_SHA256) == OK
	while hash_ok and file.get_position() < actual_size:
		var chunk := file.get_buffer(mini(1048576, actual_size - file.get_position()))
		if chunk.is_empty() or hash.update(chunk) != OK:
			hash_ok = false
			break
		await get_tree().process_frame
	file.close()
	var digest := hash.finish().hex_encode() if hash_ok else ""
	verifying = false
	if actual_size != int(m.size) or digest.to_lower() != m.sha256.to_lower():
		_remove_temp()
		_fallback(UI.BAD_PACK)
		return
	if not BootGuard.install(int(m.version)):
		_remove_temp()
		if FileAccess.file_exists(BootGuard.JOURNAL):
			busy = false
			status.text = UI.RESTART_RECOVERY
			return
		_fallback(UI.INSTALL_FAILED)
		return
	_start_game(true)

func _remove_temp() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))

func _fallback(reason: String) -> void:
	if FileAccess.file_exists(PACK) and not update_attempt:
		_start_game()
		return
	busy = false
	status.text = UI.FAILURE
	message.text = reason if FileAccess.file_exists(PACK) else reason + UI.NO_GAME
	retry.show()
	later_button.text = UI.OLD
	later_button.visible = FileAccess.file_exists(PACK)

func _start_game(is_update := false) -> void:
	status.text = UI.STARTING
	target_progress = 100
	await get_tree().process_frame
	var scene := _load_scene(PACK, false)
	if scene == null and is_update:
		if BootGuard.rollback() and FileAccess.file_exists(PACK):
			# The failed pack is already mounted. Replacement is necessary because
			# Godot has no API to unmount it in this process.
			scene = _load_scene(PACK, true)
	if scene == null:
		busy = false
		status.text = UI.LOAD_FAILED
		retry.show()
		return
	if is_update and FileAccess.file_exists(BootGuard.JOURNAL):
		BootGuard.watch_first_boot()
	var err := get_tree().change_scene_to_packed(scene)
	if err != OK:
		if is_update and FileAccess.file_exists(BootGuard.JOURNAL):
			if BootGuard.rollback() and FileAccess.file_exists(PACK):
				var previous := _load_scene(PACK, true)
				if previous != null and get_tree().change_scene_to_packed(previous) == OK:
					return
		busy = false
		status.text = UI.SCENE_FAILED
		retry.show()

func _load_scene(path: String, replace: bool) -> PackedScene:
	if not ProjectSettings.load_resource_pack(path, replace):
		return null
	if not ResourceLoader.exists(ENTRY, "PackedScene"):
		return null
	var resource := ResourceLoader.load(ENTRY, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	return resource as PackedScene
