# Tahap 1 — proyek game

Buka `phase0/game/project.godot` dengan Godot 4.8 stable. `res://game/main.tscn` tetap menjadi scene masuk. Di PC gunakan WASD dan tahan tombol kanan mouse sambil menggeser untuk memutar kamera. Di HP gunakan joystick kiri bawah untuk berjalan dan geser sisi kanan layar untuk memutar kamera. Arah gerak mengikuti pandangan kamera. Semua resource yang dibutuhkan saat ini berada di `res://game/`; material dan geometri placeholder bawaan tidak membutuhkan aset impor. Dunia tanpa musuh, serangan, XP, menu, atau audio.

Untuk **tes lokal saja**, buat PCK dengan `build_pack.gd` (direktori output harus ada; Godot dan launcher harus memakai versi engine yang sama):

```sh
mkdir -p build/phase1
GODOT=godot # atau path executable Godot 4.8
"$GODOT" --headless --path phase0/game --editor --quit
"$GODOT" --headless --path phase0/game --script res://build_pack.gd -- "$PWD/build/phase1/game.pck"
```

CI/release memakai ekspor resmi Godot dan preset Android, bukan `build_pack.gd`; lihat `phase0/CI.md`. PCKPacker lokal menyertakan semua file di `res://game/`, bukan `project.godot` atau launcher. Untuk aset baru yang membutuhkan pipeline impor Godot (mis. PNG, GLB, audio), PCKPacker mentah ini **belum** mengemas hasil impor dan remap `.godot/imported`; gunakan pipeline ekspor Godot yang sesuai atau tambahkan dukungan impor sebelum mendistribusikan aset tersebut. Tahap ini menggunakan tekstur yang dibuat saat runtime dan resource teks agar tidak memerlukan impor.

Uji asap headless dalam host kosong, untuk menghindari pembacaan resource langsung dari proyek game:

```sh
mkdir -p build/phase1/empty_host
printf "config_version=5\n" > build/phase1/empty_host/project.godot
"$GODOT" --headless --path "$PWD/build/phase1/empty_host" \
  --script "$PWD/phase0/game/tests/pck_smoke.gd" -- "$PWD/build/phase1/game.pck"
```

Tes ini menggunakan BootGuard palsu; tetap uji APK launcher dan perangkat Android sungguhan. Ikuti `phase0/launcher/README.md` untuk membuat manifest yang ditandatangani dan menerbitkan PCK.

## Kontrak siap

Asumsi: singleton launcher bernama `/root/BootGuard` memiliki sinyal tanpa argumen `game_ready`. Scene memancarkannya setelah satu frame fisika dan satu frame proses, bila pemain ada di tree dan kamera aktif. Tanpa launcher, scene tetap dapat dijalankan mandiri. Pengukuran waktu 10 detik, sentuhan, kompatibilitas Vulkan, frame pacing, dan 60 FPS tetap harus diverifikasi pada perangkat target.
