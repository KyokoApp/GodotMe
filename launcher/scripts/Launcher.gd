extends Control
## Launcher.gd — calm, mature RPG launcher and update screen.
##
## Pure presentation: renders Updater's state as a serene RPG screen with clean
## typography, mature icons, and calm loading feedback. Never displays raw
## package lists, .pck filenames, or manifest URLs.

@onready var _background: TextureRect = $Background
@onready var _scrim: ColorRect = $Scrim
@onready var _crest_stack: Control = $SafeArea/Columns/Left/CrestStack
@onready var _title: Control = $SafeArea/Columns/Left/TitleBlock/Title
@onready var _subtitle: Label = $SafeArea/Columns/Left/TitleBlock/Subtitle
@onready var _divider: TextureRect = $SafeArea/Columns/Left/Divider
@onready var _journal: PanelContainer = $SafeArea/Columns/Left/Journal
@onready var _log_lines: Label = $SafeArea/Columns/Left/Journal/Pad/Box/LogLines
@onready var _status_line: Label = $SafeArea/Columns/Left/Journal/Pad/Box/StatusLine
@onready var _quiet_status: Label = $SafeArea/Columns/Left/QuietFooter/QuietStatus
@onready var _right: PanelContainer = $SafeArea/Columns/Right
@onready var _heading: Label = $SafeArea/Columns/Right/Pad/Content/HeadRow/Heading
@onready var _version_pill: Label = $SafeArea/Columns/Right/Pad/Content/HeadRow/VersionPill
@onready var _state_title: Label = $SafeArea/Columns/Right/Pad/Content/StateTitle
@onready var _detail: Label = $SafeArea/Columns/Right/Pad/Content/Detail
@onready var _progress_block: VBoxContainer = $SafeArea/Columns/Right/Pad/Content/ProgressBlock
@onready var _bar: ProgressBar = $SafeArea/Columns/Right/Pad/Content/ProgressBlock/Bar
@onready var _pkg_label: Label = $SafeArea/Columns/Right/Pad/Content/ProgressBlock/BarMeta/PkgLabel
@onready var _speed_label: Label = $SafeArea/Columns/Right/Pad/Content/ProgressBlock/BarMeta/SpeedLabel
@onready var _divider2: TextureRect = $SafeArea/Columns/Right/Pad/Content/Divider2
@onready var _changelog: ScrollContainer = $SafeArea/Columns/Right/Pad/Content/Changelog
@onready var _changelog_text: RichTextLabel = $SafeArea/Columns/Right/Pad/Content/Changelog/ChangelogText
@onready var _pack_section: VBoxContainer = $SafeArea/Columns/Right/Pad/Content/PackSection
@onready var _pack_rows: GridContainer = $SafeArea/Columns/Right/Pad/Content/PackSection/PackRows
@onready var _pack_heading: Label = $SafeArea/Columns/Right/Pad/Content/PackSection/PackHeading
@onready var _retry_button: Button = $SafeArea/Columns/Right/Pad/Content/ButtonRow/RetryButton
@onready var _play_button: Button = $SafeArea/Columns/Right/Pad/Content/ButtonRow/PlayButton
@onready var _dust: CPUParticles2D = $Dust
@onready var _modal_layer: CanvasLayer = $ModalLayer
@onready var _dim: ColorRect = $ModalLayer/Dim
@onready var _modal: PanelContainer = $ModalLayer/Center/Modal
@onready var _modal_title: Label = $ModalLayer/Center/Modal/Pad/Box/ModalTitle
@onready var _modal_body: Label = $ModalLayer/Center/Modal/Pad/Box/ModalBody
@onready var _modal_ok: Button = $ModalLayer/Center/Modal/Pad/Box/ModalButtons/ModalOk

const ICON_RETRY := "res://ui/textures/icon_retry.png"
const ICON_PAUSE := "res://ui/textures/icon_pause.png"
var _retry_icon := ""
var _autoplay_done := false
var _bar_tween: Tween
var _kenburns_tween: Tween


func _ready() -> void:
	theme = UiTheme.get_theme()
	_modal.theme = theme
	_modal_layer.visible = false
	_modal.visible = false
	_modal_ok.pressed.connect(func(): _hide_modal())
	_retry_button.pressed.connect(_on_retry_pressed)
	_play_button.pressed.connect(_on_play_pressed)
	_play_button.disabled = true
	_retry_button.disabled = true

	# Never expose raw package list or debug journal in the calm RPG launcher.
	if _journal != null:
		_journal.visible = false
	if _pack_section != null:
		_pack_section.visible = false
	_hide_manifest_sources()

	Updater.state_changed.connect(_on_state_changed)
	Updater.progress_changed.connect(_on_progress)
	Updater.plan_ready.connect(_on_plan_ready)

	_refresh_status_line()
	_render_changelog({})
	_play_entrance()
	_start_ken_burns()

	# Crash recovery happens before checking for updates.
	var recovered := Guard.handle_startup_rollback()
	if recovered and Guard.pending_notice != "":
		_show_modal("Pemulihan Otomatis", _clean_user_text(Guard.pending_notice), "Mengerti")
		Guard.pending_notice = ""
		_on_state_changed(Updater.state, Updater.ctx)
		return

	_on_state_changed(Updater.State.CHECKING, {
		"message": "Menyiapkan perjalanan",
		"detail": "Memeriksa pembaruan dunia…",
		"can_retry": false,
		"can_play": Updater.has_playable_version(),
		"version": Store.active_version(),
	})
	await get_tree().create_timer(0.25).timeout
	Updater.start()


# ------------------------------------------------------------------ visuals --
func _play_entrance() -> void:
	var items: Array[Control] = [_crest_stack, _title, _subtitle, _divider, _right]
	for i in items.size():
		var node: Control = items[i]
		if node == null:
			continue
		node.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(node, "modulate:a", 1.0, 0.45).set_delay(0.06 * i).set_trans(Tween.TRANS_SINE)


func _start_ken_burns() -> void:
	_background.pivot_offset = _background.size * 0.5
	_background.scale = Vector2(1.02, 1.02)
	_kenburns_tween = create_tween().set_loops()
	_kenburns_tween.tween_property(_background, "scale", Vector2(1.055, 1.055), 48.0) \
		.set_trans(Tween.TRANS_SINE)
	_kenburns_tween.tween_property(_background, "scale", Vector2(1.02, 1.02), 48.0) \
		.set_trans(Tween.TRANS_SINE)


func _process(_delta: float) -> void:
	if _background.size != size:
		_background.size = size
		_background.pivot_offset = size * 0.5
	if has_node("Vignette"):
		$Vignette.size = size


# --------------------------------------------------------------- rendering ---
func _on_state_changed(state: int, ctx: Dictionary) -> void:
	var message := _clean_user_text(String(ctx.get("message", "")))
	var detail := _clean_user_text(String(ctx.get("detail", "")))
	var can_play := bool(ctx.get("can_play", false))
	var can_retry := bool(ctx.get("can_retry", false))
	var version := String(ctx.get("version", Store.active_version()))

	if message == "":
		message = "Menyiapkan perjalanan"
	_state_title.text = message
	_detail.text = detail
	_version_pill.text = ("v" + version) if version != "" else "v—"
	_play_button.disabled = not can_play
	_play_button.text = "Main"
	if state == Updater.State.DOWNLOADING:
		_retry_button.disabled = false
	else:
		_retry_button.disabled = not can_retry

	_state_title.remove_theme_color_override("font_color")
	match state:
		Updater.State.CHECKING:
			_heading.text = "MEMUAT"
			_state_title.add_theme_color_override("font_color", UiTheme.COL_CREAM)
			_show_progress(true, true)
			_retry_button.visible = false
		Updater.State.DOWNLOADING:
			_heading.text = "MEMPERBARUI"
			_show_progress(true, false)
			_retry_button.visible = true
			_set_retry_action("Jeda", ICON_PAUSE)
		Updater.State.VERIFYING:
			_heading.text = "MEMUAT"
			_show_progress(true, false)
			_retry_button.visible = false
		Updater.State.INSTALLING:
			_heading.text = "MENYIAPKAN"
			_show_progress(true, true)
			_retry_button.visible = false
		Updater.State.READY:
			_heading.text = "SIAP DIMAINKAN"
			_show_progress(false)
			_retry_button.visible = true
			_set_retry_action("Periksa Lagi", ICON_RETRY)
		Updater.State.OFFLINE_READY:
			_heading.text = "MODE LURING"
			_show_progress(false)
			_retry_button.visible = true
			_set_retry_action("Coba Lagi", ICON_RETRY)
			_state_title.add_theme_color_override("font_color", UiTheme.COL_BRASS)
		Updater.State.LAUNCHER_UPDATE_REQUIRED:
			_heading.text = "PEMBARUAN"
			_show_progress(false)
			_retry_button.visible = true
			_set_retry_action("Periksa Lagi", ICON_RETRY)
			_state_title.add_theme_color_override("font_color", UiTheme.COL_RUST)
		Updater.State.ERROR:
			_heading.text = "KENDALA"
			_show_progress(false)
			_retry_button.visible = true
			_set_retry_action("Coba Lagi", ICON_RETRY)
			_state_title.add_theme_color_override("font_color", UiTheme.COL_RUST)
		_:
			_heading.text = "DIJEDA"
			_show_progress(false)
			_retry_button.visible = true
			_set_retry_action("Lanjutkan", ICON_RETRY)

	_hide_manifest_sources()
	_render_changelog(ctx)
	_refresh_status_line()

	if Cfg.autoplay_enabled() and can_play and state == Updater.State.READY and not _autoplay_done:
		_autoplay_done = true
		Log.info("Autoplay: membuka game.")
		await get_tree().create_timer(0.4).timeout
		Updater.play()


func _show_progress(show_it: bool, indeterminate: bool = false) -> void:
	_progress_block.visible = show_it
	_bar.indeterminate = indeterminate
	if indeterminate:
		_pkg_label.text = "Menyiapkan dunia…"
		_speed_label.text = ""
	else:
		_pkg_label.text = "Memuat…"


func _on_progress(snap: Dictionary) -> void:
	if not _progress_block.visible:
		_progress_block.visible = true
	var pct := float(snap.get("percent", 0.0)) * 100.0
	_bar.indeterminate = false
	if _bar_tween != null and _bar_tween.is_valid():
		_bar_tween.kill()
	_bar_tween = create_tween()
	_bar_tween.tween_property(_bar, "value", clampf(pct, 0.0, 100.0), 0.22).set_trans(Tween.TRANS_SINE)
	var done_b := int(snap.get("bytes_done", 0))
	var total_b := int(snap.get("bytes_total", 0))
	if total_b > 0:
		_pkg_label.text = "Mengunduh  %s / %s" % [Util.human_size(done_b), Util.human_size(total_b)]
	else:
		_pkg_label.text = "Menyiapkan pembaruan…"
	var speed := float(snap.get("speed_bps", 0.0))
	var eta := float(snap.get("eta_s", -1.0))
	if speed > 0.0:
		var eta_str := Util.human_eta(eta)
		_speed_label.text = Util.human_speed(speed) + (("  ·  " + eta_str) if eta_str != "" else "")
	else:
		_speed_label.text = ""


func _on_plan_ready(_manifest: Dictionary, _plan: Array) -> void:
	_hide_manifest_sources()
	_refresh_status_line()


func _render_changelog(ctx: Dictionary) -> void:
	var lines: PackedStringArray = ctx.get("changelog", PackedStringArray())
	if lines.is_empty() and not Updater.manifest.is_empty():
		lines = Manifest.changelog_lines(Updater.manifest)
	var clean_lines := PackedStringArray()
	for raw_line in lines:
		var s := _clean_user_text(String(raw_line).strip_edges())
		if s != "":
			clean_lines.append(s)
	if clean_lines.is_empty():
		if _changelog != null:
			_changelog.visible = false
		if _divider2 != null:
			_divider2.visible = false
		return
	if _changelog != null:
		_changelog.visible = true
	if _divider2 != null:
		_divider2.visible = true
	var bb := ""
	for i in mini(clean_lines.size(), 5):
		bb += "[color=#d6be91]·[/color]  " + clean_lines[i]
		if i < mini(clean_lines.size(), 5) - 1:
			bb += "\n"
	_changelog_text.text = bb


func _refresh_status_line() -> void:
	var v := Store.active_version()
	var ver_text := ("Versi " + v) if v != "" else "Belum terpasang"
	if _quiet_status != null:
		_quiet_status.text = ver_text
	if _status_line != null:
		_status_line.text = ver_text


func _hide_manifest_sources() -> void:
	if _pack_section != null:
		_pack_section.visible = false
	if _journal != null:
		_journal.visible = false


## Removes any raw URLs, .pck filenames, or debug package identifiers from
## player-facing strings so the UI stays calm, clean, and spoiler-free.
func _clean_user_text(raw: String) -> String:
	if raw == "":
		return ""
	var out := raw
	var lower := out.to_lower()
	if "http://" in lower or "https://" in lower or "version.json" in lower or ".pck" in lower or "packs/" in lower:
		if "offline" in lower or "luring" in lower or "server" in lower or "gagal" in lower:
			return "Tidak dapat menghubungi server. Periksa koneksi internet Anda."
		if "unduh" in lower or "paket" in lower or "memperbarui" in lower:
			return "Menyiapkan pembaruan dunia…"
		if "siap" in lower or "selesai" in lower:
			return "Dunia siap dimainkan."
		return "Menyiapkan perjalanan…"
	return out


# ------------------------------------------------------------------ actions --
func _on_play_pressed() -> void:
	Log.info("Pemain menekan Main. Membuka dunia…")
	_play_button.disabled = true
	_play_button.text = "Memuat…"
	_state_title.text = "Membuka dunia"
	_detail.text = "Bersiap memulai perjalanan…"
	_show_progress(true, true)
	Updater.play()


func _set_retry_action(text: String, icon_path: String) -> void:
	_retry_button.text = text
	if _retry_icon == icon_path:
		return
	_retry_icon = icon_path
	_retry_button.icon = load(icon_path) as Texture2D


func _on_retry_pressed() -> void:
	if Updater.state == Updater.State.DOWNLOADING:
		Updater.cancel()
		return
	Updater.retry()


# -------------------------------------------------------------------- modal --
func _show_modal(title: String, body: String, ok_text: String = "Mengerti") -> void:
	_modal_title.text = title
	_modal_body.text = _clean_user_text(body)
	_modal_ok.text = ok_text
	_modal_layer.visible = true
	_dim.visible = true
	_modal.visible = true
	_dim.modulate.a = 0.0
	_modal.modulate.a = 0.0
	_modal.pivot_offset = _modal.size * 0.5
	_modal.scale = Vector2(0.96, 0.96)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_dim, "modulate:a", 1.0, 0.18)
	tw.tween_property(_modal, "modulate:a", 1.0, 0.22)
	tw.tween_property(_modal, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _hide_modal() -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_dim, "modulate:a", 0.0, 0.15)
	tw.tween_property(_modal, "modulate:a", 0.0, 0.15)
	tw.chain().tween_callback(func():
		_dim.visible = false
		_modal.visible = false
		_modal_layer.visible = false
	)
