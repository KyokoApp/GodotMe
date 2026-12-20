extends RefCounted

# Semua teks dan format layar launcher ada di sini.
const TITLE := "YUKA GAME"
const SUBTITLE := "PETUALANGAN MENANTIMU"
const CHECKING := "Memeriksa pembaruan..."
const VERIFYING := "Memverifikasi paket..."
const STARTING := "Memulai game..."
const DOWNLOADING := "Mengunduh pembaruan..."
const READY := "Pembaruan tersedia"
const VERSION := "Terpasang: %s    •    Server: %s"
const UNKNOWN := "—"
const SIZE := "Ukuran unduhan: %s"
const DETAIL := "%s / %s   •   %s/dtk   •   Sisa %s"
const QUOTA := "Unduhan di atas 50 MB. Jenis koneksi tidak diketahui; periksa Wi-Fi dan kuota Anda."
const UPDATE := "Perbarui"
const LATER := "Nanti"
const RETRY := "Coba lagi"
const OLD := "Main dengan versi lama"
const FAILURE := "Pembaruan gagal"
const TIP_PREFIX := "TIPS  •  "
const TIPS := ["Dunia baru sedang disiapkan.", "Petualangan dimulai dari langkah kecil.", "Konten game disimpan terpisah dari launcher.", "Pembaruan akan diperiksa sebelum masuk game."]
const FAILED_RECOVERY := "Pemulihan paket gagal. Periksa ruang penyimpanan lalu coba lagi."
const RESTART_RECOVERY := "Pemulihan paket gagal. Mulai ulang aplikasi."
const RECOVERED := "Paket baru gagal; paket sebelumnya dipulihkan."
const BAD_URL := "URL manifest harus HTTPS."
const OFFLINE := "Tidak dapat memeriksa pembaruan."
const NO_SIGNATURE := "Tanda tangan manifest tidak tersedia."
const BAD_SIGNATURE := "Tanda tangan manifest tidak valid."
const BAD_MANIFEST := "Data pembaruan tidak valid."
const DOWNLOAD_FAILED := "Unduhan terputus, redirect tidak aman, atau gagal."
const READ_FAILED := "File unduhan tidak dapat dibaca."
const BAD_PACK := "Verifikasi gagal; paket lama dipertahankan."
const INSTALL_FAILED := "Paket tidak dapat dipasang; paket lama dipertahankan."
const NO_GAME := " Periksa koneksi, lalu coba lagi."
const LOAD_FAILED := "Paket game tidak dapat dimuat. Periksa pembaruan dan coba lagi."
const SCENE_FAILED := "Scene game tidak dapat dibuka. Mulai ulang aplikasi."

static func bytes(value: float) -> String:
	if value >= 1048576.0:
		return "%.1f MB" % (value / 1048576.0)
	if value >= 1024.0:
		return "%.1f KB" % (value / 1024.0)
	return "%d B" % int(value)

static func eta(seconds: float) -> String:
	if seconds < 0.0:
		return "—"
	var total := int(ceil(seconds))
	if total >= 3600:
		return "%d j %02d m" % [int(total / 3600), int(total / 60) % 60]
	return "%d m %02d d" % [int(total / 60), total % 60]
