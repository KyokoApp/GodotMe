extends Node

const Policy = preload("res://launcher/redirect_policy.gd")
var launcher
var base := ""

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		_fail("URL server uji tidak ada")
		return
	base = args[0]
	if not _policy_cases():
		return
	launcher = load("res://launcher/launcher.tscn").instantiate()
	launcher.set_script(load("res://tests/launcher_test_double.gd"))
	add_child(launcher)
	await _network_cases()

func _policy_cases() -> bool:
	var current := "https://example.org/a/b/file.json?old=1"
	var cases := [
		["../next?x=1", "https://example.org/a/next?x=1"],
		["/one//two?q=abc%2F123", "https://example.org/one//two?q=abc%2F123"],
		["?x=2", "https://example.org/a/b/file.json?x=2"],
		["//cdn.example.org/file", "https://cdn.example.org/file"],
		["HTTPS://cdn.example.org/file", "https://cdn.example.org/file"],
		["http://cdn.example.org/file", ""],
		["hTtP://cdn.example.org/file", ""],
		["ftp://cdn.example.org/file", ""],
		["https://good.example@bad.example/file", ""],
		["https://good.example\\@bad.example/file", ""],
		["https://cdn.example.org:99999/file", ""],
	]
	for test in cases:
		if Policy.resolve(current, test[0]) != test[1]:
			_fail("Resolusi redirect salah: %s" % test[0])
			return false
	if Policy.resolve("https://example.org?old=1", "?x=2") != "https://example.org/?x=2":
		_fail("Query pada URL tanpa path salah")
		return false
	if not Policy.location_header(PackedStringArray(["LOCATION: /x", "location: /y"])).is_empty():
		_fail("Header Location ganda tidak ditolak")
		return false
	return true

func _network_cases() -> void:
	for name in ["version.json", "version.json.sig"]:
		var result: Array = await launcher._get_bytes(base + "/r/5/" + name, 65536)
		if result.is_empty() or result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
			_fail("Lima redirect HTTPS gagal untuk " + name)
			return
	for status in [301, 302, 303, 307, 308]:
		var result: Array = await launcher._get_bytes(base + "/status/" + str(status), 65536)
		if result.is_empty() or result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
			_fail("Redirect HTTPS gagal untuk status " + str(status))
			return
	var manifest: Array = await launcher._get_bytes(base + "/r/5/version.json", 65536)
	var signature: Array = await launcher._get_bytes(base + "/r/5/version.json.sig", 8192)
	if not launcher._verify_manifest(manifest[3], signature[3]):
		_fail("Signature valid tidak diterima")
		return
	var tampered: PackedByteArray = manifest[3].duplicate()
	tampered[0] = tampered[0] ^ 1
	if launcher._verify_manifest(tampered, signature[3]):
		_fail("Manifest yang diubah diterima")
		return
	var six: Array = await launcher._get_bytes(base + "/r/6/version.json", 65536)
	if not six.is_empty():
		_fail("Lebih dari lima redirect diterima")
		return
	var insecure: Array = await launcher._get_bytes(base + "/downgrade", 65536)
	if not insecure.is_empty():
		_fail("Redirect HTTP diterima")
		return
	var missing: Array = await launcher._get_bytes(base + "/missing-location", 65536)
	if not missing.is_empty():
		_fail("Redirect tanpa Location diterima")
		return
	var fetched: Array = await launcher._request_following_redirects(base + "/r/5/game.pck", 0, true)
	if fetched.is_empty() or fetched[0] != HTTPRequest.RESULT_SUCCESS or FileAccess.get_file_as_string("user://game_tmp.pck") != "test pack payload":
		_fail("Redirect unduhan PCK gagal")
		return
	# Hash yang salah dan downgrade tidak boleh menimpa paket lama.
	var old := FileAccess.open("user://game.pck", FileAccess.WRITE)
	old.store_string("paket lama")
	old.close()
	launcher.last_failure = ""
	await launcher._download_pack({"url": base + "/r/5/game.pck", "size": 17, "sha256": "0".repeat(64), "version": 2})
	if launcher.last_failure.is_empty() or FileAccess.file_exists("user://game_tmp.pck") or FileAccess.get_file_as_string("user://game.pck") != "paket lama":
		_fail("Hash salah tidak mempertahankan PCK lama")
		return
	launcher.last_failure = ""
	await launcher._download_pack({"url": base + "/downgrade", "size": 17, "sha256": "0".repeat(64), "version": 2})
	if launcher.last_failure.is_empty() or FileAccess.get_file_as_string("user://game.pck") != "paket lama":
		_fail("Downgrade tidak mempertahankan PCK lama")
		return
	print("OK: HTTPS redirects, batas hop, signature, SHA-256 dan PCK lama")
	get_tree().quit(0)

func _fail(message: String) -> void:
	printerr("GAGAL: ", message)
	get_tree().quit(1)
