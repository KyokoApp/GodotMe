# Plugin Effekseer untuk Godot 4 — panduan pasang

Efek skill asli dari paket Drive (MagicCold, MagicThunder, MagicWater)
berformat proyek Effekseer (.efkproj). Agar bisa diputar di Godot:

1. Export .efkproj menjadi .efkefc memakai Effekseer editor
   (File > Export, atau CLI Effekseer). File .efkefc + tekstur/suara
   pendukung disalin ke res:// proyek.
2. Pasang plugin resmi EffekseerForGodot4 (MIT):
   - Unduh pre-built plugin dari halaman rilis:
     https://github.com/effekseer/EffekseerForGodot4/releases
   - Salin folder `addons/effekseer` dari zip ke folder proyek Godot
     (di repo ini proyeknya di `game/`, jadi `game/addons/effekseer`).
   - Aktifkan di Project Settings > Plugins > Effekseer for Godot.
   - Dokumentasi: https://effekseer.github.io/Help_Godot/v4/en/how-to-use.html
3. Di scene, tambahkan node EffekseerEmitter3D, isi effect file
   (.efkefc), lalu panggil play() pada momen skill dilepas.

## Catatan penting (terverifikasi Des 2026)
- Binary plugin versi 1.80.7 dibangun untuk Godot 4.6+ walaupun
  .gdextension menulis compatibility_minimum=4.2; di Godot 4.5 plugin
  gagal dimuat. Pastikan versi Godot proyek >= versi binary plugin.
- Folder addons semua platform ~161 MB; pangkas platform yang tidak
  dipakai (mis. sisakan Android + Windows) sebelum rilis.
- Plugin MIT; aset Demo di dalam zip ada yang CC-BY, cek sebelum dipakai.
- Jangan ganti efek asli dengan tekstur/efek buatan; yang diminta
  pemilik adalah skill asli dari paket Drive.

## Status integrasi

- Addon resmi 1.80.7 tersedia di proyek game dan launcher; binary yang
  disimpan hanya Linux x86_64 (pemeriksaan CI) dan Android arm64 (APK).
  Keduanya memakai Godot 4.7.2; versi minimal binary disetel 4.6.
- Proyek asli MagicCold, MagicThunder, dan MagicWater beserta teksturnya
  disimpan di `assets_src/effekseer/`. Berkas `.efkefc` diekspor dengan
  editor 1.80.8 dan dimuat dari PCK oleh `EffekseerSkill.gd`.
- Paket Drive tidak berisi `Sound/effects_35.wav` dan `Sound/effects_36.wav`,
  yang dirujuk MagicWater. Stream pengganti senyap hanya mencegah kegagalan
  pemuatan; suara asli tidak tersedia.
- Runtime addon dimuat oleh GDExtension. Plugin editor sengaja tidak diaktifkan:
  impor paralel headless di Godot 4.7.2 sempat crash (double free), sedangkan
  pengujian pemutaran runtime dan PCK tanpa importer lulus.
- Launcher versi 3 memakai package ID `app.retraveller.effekseer` agar APK
  baru dapat dipasang berdampingan tanpa menimpa launcher atau data lama.
  Launcher lama tetap pada v2 dan tidak dapat memuat konten ini; manifest
  mensyaratkan launcher v3. Pembaruan konten berikutnya harus menyertakan APK
  v3 yang sama, bukan membangun ulang dengan keystore sementara yang berbeda.
  APK CI ini ditandatangani dengan keystore sementara untuk pengujian; untuk
  pembaruan APK di masa depan diperlukan identitas penandatanganan yang stabil.
