# Tahap 0 — launcher dan paket contoh

Folder ini berisi launcher Tahap 0 dan proyek game yang dikembangkan terpisah dari proyek lama di root repositori. Launcher dan game adalah dua proyek Godot. Target: Godot **4.8 stable**, renderer Mobile, Android landscape. Versi stabil terbaru dikonfirmasi pada 20 Desember 2026. Kedua proyek dan template ekspor harus memakai versi Godot yang sama. Renderer Mobile memerlukan perangkat Android yang mendukung Vulkan.

## Konfigurasi

1. `VERSION_URL` di `launcher/launcher/launcher.gd` menunjuk `https://github.com/KyokoApp/GodotMe/releases/latest/download/version.json`; ganti nama repository jika diperlukan. Release harus publik dan berisi manifest yang ditandatangani.
2. Ganti `package/unique_name` di `launcher/export_presets.cfg` sebelum distribusi pertama, misalnya `com.yuka.petualangan`. `com.yuka.namagame` hanya pengganti nama; setelah APK didistribusikan, jangan ubah package ID. Ganti nama pada scene dan preset jika diperlukan.
3. Siapkan Godot 4.8 stable, Android export templates versi yang sama, Android SDK dan JDK sesuai instruksi Godot. Buka proyek `phase0/launcher/project.godot`, atur Editor Settings Android SDK/JDK, lalu ekspor preset Android. Permission internet sudah diaktifkan. Template dan keystore tidak disimpan dalam repo.

`res://launcher/` disediakan untuk launcher dan `res://game/` untuk game. `load_resource_pack(..., false)` mencegah paket mengganti resource yang sudah ada, tetapi bukan sandbox untuk PCK dari sumber tidak terpercaya.

## Membuat dan menerbitkan paket

Lihat `phase0/CI.md` untuk ekspor PCK resmi, URL GitHub Release, penandatanganan manifest, dan batas workflow saat ini. `phase0/game/README.md` menjelaskan tes PCK lokal; `build_pack.gd` hanya untuk tes lokal dan tidak mengemas aset yang memerlukan impor. Proyek game sekarang berisi scene 3D Tahap 1, bukan lagi teks `Game v1`.

## Penandatanganan APK sekali saja

1. Jalankan **sekali** di mesin aman yang memiliki JDK/keytool. Simpan keystore dan password di tempat aman, dicadangkan secara privat. Jangan commit atau membagikannya:

   ```sh
   keytool -genkeypair -v -keystore ~/yuka-release.keystore -alias yuka \
     -keyalg RSA -keysize 3072 -validity 10000
   ```

   Isi pertanyaan dan password secara interaktif. Kehilangan kunci dapat menghalangi pembaruan APK; jangan buat keystore baru setiap build.
2. Di Godot Editor Settings > Export > Android, atur **Debug Keystore**, **Debug Keystore User**, dan **Debug Keystore Pass** ke file, alias dan password yang sama. Di Project > Export > Android > Keystore atur **Release**, **Release User**, **Release Password** dengan nilai yang sama. Jika versi editor menampilkan opsi debug pada preset, isi opsi debug tersebut juga. Jangan menyimpan password dalam preset yang dikomit; gunakan konfigurasi lokal yang tidak dikomit. Bila tooling memerlukan password key terpisah, samakan dengan password keystore. Ekspor signed debug dan signed release.
3. Bukti di perangkat uji (Android SDK `adb` dan `apksigner`):

   ```sh
   apksigner verify --print-certs launcher-debug.apk
   apksigner verify --print-certs launcher-release.apk
   # Bandingkan SHA-256 certificate digest: harus identik.
   adb install launcher-debug.apk
   adb install -r launcher-release.apk
   adb shell dumpsys package com.yuka.namagame
   ```

   Keduanya harus memiliki package ID sama dan `versionCode` APK kedua tidak lebih rendah; naikkan `version/code` jika perlu. Instalasi kedua harus berhasil tanpa uninstall dan data `user://` tetap ada. Gunakan perangkat bersih atau pastikan APK yang sudah terpasang ditandatangani sertifikat yang sama. Ini tidak menguji kebijakan penandatanganan layanan distribusi pihak ketiga.

## Verifikasi manual yang wajib dilakukan

- Instal launcher sekali dengan release game bertanda tangan yang valid; terbitkan versi lebih tinggi, lalu buka kembali dan pastikan game terbarui tanpa APK baru.
- Matikan internet setelah paket terpasang: game tetap mulai. Pada instalasi baru tanpa internet: pesan dan tombol **Coba lagi** muncul; nyalakan internet dan tekan tombol.
- Uji ukuran dan hash salah, server 404, serta koneksi terputus: file sementara dibuang, paket lama tetap berjalan. Unduhan **dimulai ulang** setelah gangguan; HTTPRequest `download_file` di sini tidak mendukung resume parsial.
- Uji APK debug lalu release dengan sertifikat yang sama dan `adb install -r` seperti di atas.

## Batasan dan risiko

Redirect HTTPS, penolakan downgrade HTTP, signature dan hash telah diuji secara lokal; pengujian APK dan pembaruan lengkap pada perangkat Android masih diperlukan. Public key contoh harus diganti sebelum distribusi. Unduhan terputus dimulai ulang, bukan dilanjutkan. File sementara dan backup memerlukan ruang tambahan. Paket rusak dapat memicu rollback, tetapi Godot tidak dapat melepas resource pack dalam proses yang sama secara sempurna. Lihat `phase0/launcher/README.md` untuk detail pemulihan dan `phase0/CI.md` untuk keterbatasan workflow release.
