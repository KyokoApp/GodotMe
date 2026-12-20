# Autentikasi dan pemulihan launcher

## Kunci manifest dan publikasi

Kunci publik contoh di `launcher/launcher.gd` **tidak siap produksi**: private key-nya tidak tersedia. Buat keypair sekali menggunakan OpenSSL; simpan private key terenkripsi di luar repo dan cadangkan secara aman. Jangan masukkan private key atau password ke APK/repo.

```sh
# Dari root repo; OpenSSL meminta password secara interaktif.
python3 phase0/tools/manifest.py keygen ~/yuka_manifest_private.pem ~/yuka_manifest_public.pem
```

Salin seluruh isi public PEM, termasuk baris BEGIN/END, ke konstanta `PUBLIC_KEY_PEM` di `phase0/launcher/launcher/launcher.gd`. `VERSION_URL` menggunakan `https://github.com/KyokoApp/GodotMe/releases/latest/download/version.json`; ganti `USER/REPO` bila memakai repository lain. Ekspor APK ulang dengan public key tersebut. Penggantian kunci publik nantinya memerlukan APK baru. Launcher mengikuti paling banyak lima redirect, hanya jika setiap tujuannya HTTPS; redirect HTTP ditolak.

Buat paket dengan langkah PCK di `phase0/README.md`, lalu buat dan tanda tangani manifest (subperintah `create` menggantikan sintaks lama di panduan tersebut):

```sh
python3 phase0/tools/manifest.py create build/phase0/v1/game.pck 1 https://github.com/KyokoApp/GodotMe/releases/download/v1/game.pck > build/phase0/v1/version.json
python3 phase0/tools/manifest.py sign ~/yuka_manifest_private.pem build/phase0/v1/version.json build/phase0/v1/version.json.sig
openssl dgst -sha256 -verify ~/yuka_manifest_public.pem -signature build/phase0/v1/version.json.sig build/phase0/v1/version.json
```

Unggah PCK, lalu `version.json` dan **tanda tangan biner** `version.json.sig` di URL manifest ditambah `.sig`. Tanda tangan mencakup byte manifest persis seperti disajikan: perubahan spasi, newline, atau encoding setelah tanda tangan membuatnya tidak valid. Upload kedua file manifest dapat sementara tidak sinkron; launcher akan menggunakan paket lokal, bukan menerima manifest yang tidak valid. Publikasikan PCK versi baru pada URL baru dan naikkan integer version. SHA-256 dan ukuran masih diperiksa setelah autentikasi manifest.

## Kontrak siap untuk game

Paket baru hanya dikonfirmasi jika game mengirim sinyal berikut dalam 10 detik setelah scene dimulai:

```gdscript
# Di game, setelah inisialisasi yang diperlukan selesai:
get_node("/root/BootGuard").game_ready.emit()
```

Scene game Tahap 1 mengirim sinyal ini setelah karakter dan kamera aktif. Validasi integrasi pada perangkat tetap diperlukan. Sinyal setelah timeout diabaikan. Jika aplikasi berhenti sebelum siap, termasuk sebelum 10 detik, peluncuran berikutnya juga menganggap boot gagal.

Sebelum memasang paket, launcher mencatat transaksi lalu menyimpan paket lama sebagai `user://game_prev.pck`. Jika load scene gagal, launcher mencoba mengembalikannya segera. Setelah scene diluncurkan, jika siap tidak diterima, journal dibiarkan untuk dipulihkan pada peluncuran selanjutnya; peluncuran pemulihan tidak langsung memasang ulang versi yang gagal. Pada peluncuran berikutnya server yang masih menerbitkan versi gagal dapat dicoba lagi. Pada instalasi pertama tidak ada paket lama untuk dipulihkan.

Godot tidak menyediakan unmount resource pack. Karena itu pemulihan **langsung pada proses yang sama** memuat ulang paket lama dengan `replace_files=true` dan cache scene diabaikan. Resource dari paket baru yang tidak ada di paket lama dapat tetap ter-mount sampai proses berhenti; ini bukan isolasi sempurna. Uji dependensi antarversi dan mulai ulang aplikasi bila membutuhkan pemulihan yang benar-benar bersih. Paket harus dipercaya dan tidak boleh berisi resource di luar `res://game/`.

## Pengujian yang masih wajib

Uji redirect lokal dapat dijalankan dengan `GODOT=/path/ke/godot python3 phase0/launcher/tests/test_redirects.py`. Tes memakai CA sementara yang hanya dipercaya proyek uji, bukan launcher produksi. Uji pada Android sebenarnya: signature benar dan salah, manifest dimodifikasi, redirect/non-HTTPS, offline, v1 → v2 dengan sinyal siap, paket scene rusak, timeout, proses dimatikan pada tiap langkah rename/journal, ruang habis, dan APK release. Simulasi validasi sintaks atau OpenSSL di host bukan pengganti pengujian ini.
