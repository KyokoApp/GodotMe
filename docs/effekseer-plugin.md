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
