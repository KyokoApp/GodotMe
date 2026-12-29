# DESIGN NOTES — Re - Traveller

Catatan keputusan desain, termasuk hal-hal yang **tidak** boleh dilanggar di
fase berikutnya. Dibaca bersama `docs/CREDITS.md` dan `docs/GAME_CONTRACT.md`.

---

## 0. Versi engine (dikunci)

| Item | Nilai |
| --- | --- |
| Engine | **Godot 4.7.2-stable** (`4.7.2.stable.official`) |
| Renderer | `gl_compatibility` (OpenGL 3 / ES 3) — target Android menengah luas |
| Bahasa | GDScript saja. **Tanpa** GDExtension, plugin native, atau `.so`. |
| Launcher | Proyek A, `launcher/` → APK |
| Game | Proyek B, `game/` → `.pck` (nama modul: core, characters, enemies, world, ui, audio) |

Alasan memilih Compatibility renderer: HD-2D di chibi 48×64 tidak butuh
deferred/SSAO, tetapi butuh jalan lancar di GPU Android kelas menengah. Efek
"modern" (bloom lembut, DOF/tilt-shift, god rays) akan dibuat dengan post-process
2D/3D kustom yang aman di Compatibility, bukan dengan fitur Forward+.

**Kenaikan versi engine = APK baru.** Itu satu-satunya alasan selain perubahan
kode launcher. Manifest punya `min_launcher_version` untuk memberi tahu pemain
lama.

---

## 1. Nada visual: fantasi klasik bergaya dongeng

Yang dipakai:

* palet hangat seperti cat air — oker, jingga senja, hijau lumut, terakota,
  teal gelap sebagai bayangan;
* bahan: perkamen, kayu walnut, kuningan tua, besi, sulaman krem;
* bentuk: sudut membulat kecil, bingkai bertepi 1px, ornamen daun dan bintang;
* tipografi piksel yang tetap terbaca di layar 5–6 inci.

Yang **dilarang** (aturan mutlak dari brief):

* cyberpunk, neon, glow biru/ungu, hologram, garis-garis sci-fi, HUD futuristik,
  grid digital, glitch, font teknologi;
* abu-abu kusam dan palet desaturasi;
* placeholder: kotak, lingkaran, stick figure, warna polos, teks default Godot.

Uji cepat: kalau sebuah layar bisa muncul di game sci-fi tanpa diubah, berarti
desainnya salah.

---

## 2. Tipografi

* **Satu keluarga: Pixelify Sans (OFL).** Regular untuk isi, SemiBold untuk
  wordmark dan tombol aksi.
* Ukuran minimum 16 px pada kanvas 1280×720 (≈ 9 pt di layar 6 inci). Judul
  status 34 px, detail 19 px, log 16 px.
* Font blackletter (Jacquard 12) **dibuang**. Pada uji baca 720p, "TRAVELLER"
  terbaca "TKAVELLEK". Blackletter tidak dipakai untuk kata apa pun di UI.
* Wordmark "RE - TRAVELLER" adalah **bitmap** (`logo_wordmark.png`) yang
  dirender sekali dari Pixelify SemiBold dengan tracking 18%. Alasannya:
  bentuknya selalu sama, tidak bergantung pada pembulatan font runtime, dan
  bisa dipakai di splash/ikon/Store nanti.
* Semua font disetel `antialiasing=none`, `hinting=none`,
  `subpixel_positioning=disabled` supaya tetap piksel murni.

---

## 3. Logo & ikon

* Lambang: kompas kuningan 8 arah + perisai dengan jalan berliku menuju bintang
  + dua tongkat pengembara bersilang + ranting oak + pita kosong (tanpa teks).
  Maknanya: "perjalanan menuju sesuatu yang dituju".
* Palet lambang dibatasi 32 warna hangat (kuningan, teal, krem, cokelat tua).
* `logo_crest.png` 256×256 adalah **master**; semua ukuran lain adalah
  pembagian integer (128, 64) supaya tetap tajam.
* Ikon aplikasi: adaptive icon (foreground 512 + background plate 512), crest
  dijaga di dalam safe zone 75%.

---

## 4. UI kit (bitmap, bukan gambar runtime)

Semua panel/tombol/ikon dibuat `tools/gen_ui_kit.py` lalu di-commit sebagai PNG:

| Aset | Ukuran | Aturan |
| --- | --- | --- |
| `panel_parchment.png` | 64×64, 9-slice margin 20 | bingkai kuningan + bidang perkamen polos |
| `panel_ink.png` | 48×48, margin 14 | kartu teal gelap untuk log/status |
| `button_wood_*` | 64×32, margin 14 | papan kayu, dua paku kuningan |
| `button_gold_*` | 96×40, margin 12 | tombol utama (MAIN) |
| `bar_track/fill/cap` | 64×20 / 64×20 / 10×20 | progress unduhan |
| ikon 24×24 | play, retry, check, warn, download, offline, gear, scroll | grid sama, outline 1px |
| `ornament_divider.png` | 128×16 | pembatas daun + berlian |

Pelajaran yang sudah dibayar mahal:

1. **Jangan menaruh noise di tengah 9-slice.** Bagian tengah diregangkan, jadi
   titik-titik berubah menjadi blok besar. Panel harus rata di tengah.
2. **StyleBox variation harus didaftarkan** (`set_type_variation("X",
   "PanelContainer")`). Tanpa itu tema diam-diam jatuh ke gaya default dan
   panel jadi kotak gelap.
3. **CanvasLayer tidak mewarisi tema.** Modal yang hidup di CanvasLayer harus
   diberi `theme` sendiri.
4. **Overlay halus pakai filter linear**, bukan nearest. Vignette/scrim/glow
   adalah gradien, bukan pixel art; kalau di-nearest 5× hasilnya bergaris.
5. **Kontainer mengatur posisi anak.** Animasi masuk tidak boleh menggeser
   `position` anak kontainer (bisa bertabrakan dengan layout). Pakai alpha +
   scale.

---

## 5. Tata letak launcher (1280×720, landscape)

```
┌───────────────────────────────────────────────────────────────┐
│ crest 124px            │  panel perkamen 560×…               │
│ RE - TRAVELLER         │  CATATAN PEMBARUAN           v2.0.0 │
│ Kisah Delapan Pengembara│  Judul status (34px)               │
│ ── divider ──          │  Detail (19px)                     │
│                        │  [progress bar]  ukuran/kecepatan   │
│                        │  ── divider ──                     │
│ (ruang untuk ilustrasi)│  catatan rilis (scroll)            │
│                        │  PAKET TERPASANG (6)               │
│                        │  [Coba Lagi]              [ MAIN ] │
│ jurnal 2 baris         │                                     │
└───────────────────────────────────────────────────────────────┘
```

* Kolom kiri 560 px minimum, kanan 540 px, jarak 28 px, margin aman 44 px
  (menghindari notch dan tepi gestur).
* Tombol utama 212×66 px — target sentuh besar, di kanan bawah (jempol kanan).
* Status selalu terlihat tanpa scroll. Changelog satu-satunya area yang scroll.

---

## 6. Bahasa

* Seluruh teks pemain: **Bahasa Indonesia** yang hangat dan sederhana
  ("Mencari kabar dari kerajaan…", "Mode luring").
* Angka: pemisah desimal koma, ribuan titik (`1,1 MB`, `312 KB/s`).
* Nama paket dan istilah teknis tidak diterjemahkan (core, characters, …).
* Kode, komentar, dan dokumentasi internal: Inggris untuk kode, Indonesia untuk
  dokumen pemain/kerja.

---

## 7. Yang berlaku untuk fase game (2+)

Sudah dicatat supaya fase berikutnya tidak mengulang kesalahan:

* Renderer `gl_compatibility`; kamera 35–45°, FOV sempit (≈ 30–35).
* Sprite karakter 48×64 kanvas, pivot di kaki, billboard, filter nearest,
  posisi snap ke piksel, bayangan oval terpisah di tanah.
* Tilt-shift dibuat sebagai post-process layar penuh (dua blur band), punya
  saklar di pengaturan.
* Semua aset tekstur piksel: nearest + kompresi ETC2/ASTC saat ekspor Android
  (`rendering/textures/vram_compression/import_etc2_astc=true` — sudah aktif).
* Dunia wajib diisi: rumput, bunga, batu, ranting bervariasi; tidak boleh ada
  bidang kosong.
* Partikel "debu" memakai sprite kecil (4×4), jangan kotak.

---

## 8. Fase 2 — mesin diorama HD-2D (tahap 1)

Tambahan pada 24 Okt 2026. Tujuannya: membuktikan "HD-2D" di atas renderer yang
dipaksa APK (`gl_compatibility`), tanpa satu pun sprite karakter.

**Yang membentuk tampilan**

| Unsur | Keputusan | Alasan |
| --- | --- | --- |
| Kamera | rig sudut tetap: pitch −38°, yaw −22°, FOV 30°, zoom awal 19 | Sudut miring rendah = kesan miniatur/diorama. Kamera tidak pernah tilt supaya ilusi tidak pecah. |
| Pergerakan kamera | geser satu jari/mouse, cubit dua jari atau gulir untuk zoom (11–32) | Semua lewat sentuhan; tidak ada joystick di layar. |
| Sprite properti | `QuadMesh` billboard, `alpha_scissor` 0,45, filter Nearest | Alpha-scissor (bukan transparan) supaya sinar matahari benar-benar mengenai sprite dan bayangannya jatuh di rumput. |
| Cahaya | satu `DirectionalLight3D` hangat-netral, bayangan ortho 60 m, bias 0,04/1,2, blur 1,4 | Bayangan panjang dari kiri atas adalah ciri khas diorama; bias dijaga agar tidak "peter-panning". |
| Udara | fog 0,0045 warna netral-hangat | Memberi kedalaman. Density 0,011 pernah membuat seluruh padang berwarna pasir — jangan dinaikkan tanpa cek tangkapan layar. |
| Warna | ACES, exposure 1,0, kontras 1,08, saturasi 1,12, glow 0,30 | Hijau harus tetap hijau; matahari terlalu kuning membuat rumput tampak jerami. |
| Depth of field | **tidak ada di Compatibility** → shader tilt-shift layar penuh (`tiltshift.gdshader`) | Blur vertikal bertahap dari garis fokus; inilah yang membuat tampilan terasa miniatur. |
| Jalan setapak | quad per segmen + `path.gdshader` (decal) | Dekal mencampur tekstur tanah dengan tekstur rumput yang sama dengan lantai, tepinya diberi noise, jadi tidak terlihat seperti pita yang ditempel. |

**Pelajaran teknis (jangan diulang)**

* `node.position = Vector3(x, 0, z)` menimpa offset Y yang sudah dipasang; sprite
  jadi setengah terkubur. Tulis `.x`/`.z` saja.
* Node rig kamera harus punya `Camera3D` **sebelum** masuk tree, kalau tidak
  `@onready` gagal dan pan/zoom mati tanpa error yang terlihat.
* Mesh strip datar buatan tangan bisa ter-cull dan teksturnya memanjang; quad per
  segmen jauh lebih dapat diprediksi.
* Tile hasil generator punya rim gelap di pinggir gambar → crop 10% sebelum
  edge-blend, kalau tidak seam-nya terlihat sebagai grid.
* `alpha_scissor` butuh tepi alpha keras; PNG hasil `pixelate()` sudah dibuat
  biner (ambang 110/255).

## HUD 0.5.80 (tahap kedua, UI saja)

Gambar pemilik (`ui-final-ikon-saja.png`, 1984x1088) dipakai sebagai ukuran, bukan
sebagai contoh: seluruh angka di `TouchOverlay.gd`, `MiniMap.gd`, `Player.gd` dan
`SettingsPanel.gd` diukur dari gambar itu. Kanvas HUD adalah 1312x720 satuan yang
direntangkan ke layar, jadi satu satuan gambar = 1,007 satuan HUD.

- Peta bulat: pusat (216,145), jari-jari 126, medan pandang 60 m, tepi tipis dengan
  halo lembut; gambarnya dilukis dengan palet HUD (`island.webp`, `railway/map.webp`)
  dan digambar apa adanya, tanpa shader.
- Medali: potongan tokoh sendiri (`hud/icons/medal.png`, 76x76 di (51,11)), di atas peta.
- Spanduk HP: pelat (294,44)-(827,44)-(837,60)-(827,84)-(576,84)-(564,104)-(300,104);
  potret 780x300 di bingkai miring, lempeng HP dan pita HP satu gradien, bar ULT
  di bawahnya, angka HP 18 px di (437,97), empat bintang di bawah ekor pelat.
- Tombol: ATK (1601,836) r94, SKILL (1432,990) r65, DASH (1784,957) r65, ULT (1784,655) r49.
- Sudut kanan atas: ikon karakter di (1710,44) kotak 74, roda gigi di (1829,53) kotak 57.
- Panel Pengaturan: krem/tulang dengan aksen emas, slider dan toggle membulat, semua
  baris tersimpan di `user://settings.cfg` lewat `GameSettings.gd`.

Screenshot pembanding: `docs/ui-0.5.80-hud.jpg` (gambar pemilik di atas, hasil di bawah),
`docs/ui-0.5.80-dalam-game.jpg`, `docs/ui-0.5.80-pengaturan.jpg`.

## Koreksi HUD 0.5.81 (dari keluhan HP pemilik atas 0.5.80)

Isi rilis 0.5.80 terbukti memuat HUD baru (`code_100.pck` dan `patch_hud_art_100.pck`
berubah dari 0.5.79; catatan `base_packs.json` tidak menentukan isi kode, karena kode
selalu dikemas ulang utuh). Yang salah adalah rupa hasil rendernya dibanding gambar
final, dan satu pemuat ikon yang hanya bekerja dari impor editor:

- Disc tombol hasil ekstraksi 0.5.80 setengah transparan dan gelap (diukur
  (83,90,98) di screenshot repo, gambar final (118,130,133)). Kini `disc_action.png`,
  `disc_stick.png`, `knob.png` opaque dengan gradien abu final.
- Glyph diangkat langsung dari gambar final pemilik: kanvas tiap glyph = garis tengah
  disc-nya, tinta digambar sebesar disc, jadi ukuran dan tempat tinta ikut persis
  (pedang + bayangannya, panah silang ULT, api SKILL, pelari DASH). Versi 0.5.80
  memakai hasil turunan yang salah untuk DASH (`>>>`) dan terlalu kecil untuk lain.
- Sudut kanan atas gambar final adalah tas (1710,44, kotak 74) dan lambang bulat
  (1829,53, kotak 66), bukan orang dan roda gigi generik. `icon_character.png` dan
  `icon_gear.png` kini hasil angkatan dari gambar itu, pada nama berkas yang sama.
- Angka HP: dari (437,97) yang tenggelam di rambut potret menjadi (358,103) dengan
  outline tipis, terbaca di ekor pelat hitam seperti gambar final.
- Bintang: dari r6.5 langkah 11.5 menjadi r11 langkah 24, dicat biru; bintang final
  membentang x338-394, y112-137.
- Potret: pita gambar selebar 0,62 tinggi yang berjangkar di wajah (0,24 lebar),
  menggantikan pembacaan tengah yang membuat wajah kecil di sudut kiri.
- `Wardrobe.gd` memuat ikonnya dengan `ResourceLoader.load`, satu-satunya art HUD
  yang tidak memakai pola baca-byte dari paket; di build terekspor dari paket mentah
  hasilnya bukan Texture2D. Kini memakai pola yang sama (`_load_art`), dengan
  `PersonIcon` sebagai cadangan yang benar-benar terpasang.
- Peluncur: `PackLoader` melepas paket versi sebelumnya di proses yang sama dan
  memuat scene utama dengan `CACHE_MODE_REPLACE_DEEP`; `Main.gd` memuat script HUD
  dengan `CACHE_MODE_REPLACE`, supaya boot lama di proses yang sama tidak dapat
  menahan HUD lama sesudah update terpasang.
- `ContentSmoke` kini memeriksa semua art HUD ada di paket terpasang, disc opaque,
  dan tekstur kedua ikon sudut tidak kosong, sebelum rilis boleh terbit.

Screenshot: `docs/ui-0.5.81-hud.jpg`, `docs/ui-0.5.81-dalam-game.jpg`,
`docs/ui-0.5.81-pengaturan.jpg`.

## UI dikembalikan ke versi sebelumnya (0.5.82)

Pemilik menghentikan UI tajam tahap 0.5.80/0.5.81. HUD gameplay dikembalikan
apa adanya dari riwayat tag `demo-v0.5.79` (isi yang sama dengan 0.5.77):
`TouchOverlay.gd`, `MiniMap.gd`, `SettingsPanel.gd`, `Wardrobe.gd`,
`hud/portrait.webp`, `hud/island.webp`, `world/railway/map.webp`, dan daftar
berkas `FixtureBuilder` (folder `hud/icons/` buatan tahap tajam dihapus).
Konstanta tata letak sentuh di `Player.gd` ikut dikembalikan (ATK r102,
tombol kecil r72, margin sentuh 10, pusat-pusat lama). Pengerasan peluncur
0.5.81 (`PackLoader` melepas paket lama + `CACHE_MODE_REPLACE_DEEP`,
`Main.gd` `CACHE_MODE_REPLACE`) dipertahankan karena bukan desain UI.

Poles kecil saja di atas UI lama itu, supaya tidak ada ujung tajam tersisa:

- Penanda judul tujuan: belah ketupat kecil menjadi lingkaran emas.
- Kilat bar ULT penuh dan bar HP musuh: jajar genjang miring
  (`STYLE.leaning`) menjadi kapsul membulat (`_rounded`).
- Tombol berlabel konteks (`dress_rpg`): radius sudut 6 menjadi 18.
- Sudut kanan atas: tombol karakter yang semula kotak hitam 50x40 kini disc
  lembut dengan rim emas seperti gear pengaturan lama, gambar orang yang
  sama diskala mengikuti ukuran tombol (64x64); tombol isi layar karakter
  memakai `dress_rpg` yang membulat, bukan `dress` hitam miring.
- Tombol "Kembali ke Peluncur" dan "Tutup" pada panel Pengaturan menjadi
  pil dengan helper `_style` panel itu sendiri.

Bentuk UI yang berlaku kini: panel status kapsul membulat tembus pandang
dengan potret lingkaran berbingkai emas, bar HP/ULT kapsul, minimap
lingkaran, empat tombol aksi lingkaran dengan ikon garis, joystick
lingkaran, dan dua ikon sudut kanan atas berbentuk disc. Karakter, kereta,
rumah, efek, dan gameplay tidak disentuh.

Screenshot: `docs/ui-0.5.82-dalam-game.jpg`, `docs/ui-0.5.82-pengaturan.jpg`.

## Koreksi sumber UI 0.5.82: UI persis screenshot pemilik (tag 0.5.76)

Bagian 0.5.82 di atas keliru mengambil HUD lembut 0.5.79. UI yang dimaksud
pemilik ternyata yang terlihat di screenshot gameplay-nya — masih utuh di
tag `demo-v0.5.76` (terakhir sebelum transisi 0.5.77): panel hitam miring
kiri atas yang menyatu dengan minimap lingkaran, potret 80x80, nama ZHAO,
angka HP, bar HP hijau dan bar ULT oranye miring, daftar misi di bawah
panel, ikon orang dan tombol "Peluncur" kanan atas, empat tombol lingkaran
berlabel ATK/SKILL/ULT/EVADE di kanan bawah (SKILL/ULT/EVADE pada busur
190 px mengelilingi ATK), dan joystick kiri bawah. Berkas yang dikembalikan
apa adanya dari tag itu: `TouchOverlay.gd`, `HudStyle.gd`, `MiniMap.gd`,
`Wardrobe.gd`, blok konstanta sentuh `Player.gd` (ATK r84, kecil r60, busur),
tombol "Peluncur" di `Main.gd`, `hud_review.gd`, dan daftar berkas
`FixtureBuilder`. `SettingsPanel.gd` (gear era sesudahnya) dihapus dari
pemakaian; `GameSettings.gd` tetap diterapkan diam-diam oleh `Main.gd`
seperti sebelumnya.

Poles lembut kecil saja, bentuk/posisi/proporsi tetap: sudut-sudut panel
dipotong (chamfer 8 px), `FACE_CUT` potret 14 menjadi 22, pelat label tombol,
pelat misi, bar musuh, dan kilat ULT memakai `_soft_leaning` (jajar genjang
dengan sudut terpotong), radius `dress()` 0 menjadi 5 dan `dress_rpg()` 6
menjadi 12. Bar HP/ULT tetap miring seperti screenshot.

Screenshot: `docs/ui-0.5.82-hud.jpg` (berdampingan dengan screenshot
pemilik), `docs/ui-0.5.82-dalam-game.jpg`, `docs/ui-0.5.82-karakter.jpg`.

## Tahap 1: cache impor aset CI (0.5.83)

Workflow rilis kini memasang cache impor `game/.godot` dengan kunci dan
restore-keys yang sama persis dengan `hud-review.yml`, sehingga kedua
workflow berbagi entri cache; `launcher/.godot` mendapat cache sendiri.
`godot --import` sesudah restore hanya melengkapi aset yang berubah.
Tidak ada berkas permainan yang diubah di tahap ini: paket 0.5.83 identik
dengan 0.5.82, update dari 0.5.82 hanya membawa `version.json` baru.
Bukti cache terpakai dan waktu sebelum/sesudah dicatat dari run CI tahap
ini di laporan rilis.

## Tahap 2: pewarnaan oren pudar (0.5.84)

Bentuk, posisi, dan proporsi UI 0.5.83 dipertahankan persis; yang berubah
hanya warna. Palet bersama di `HudStyle.gd` menjadi keluarga oren pudar:
panel cokelat-kakao lembut (BLACK 0.20,0.13,0.10), garis krem hangat
(WHITE 1.0,0.95,0.88), aksen greige hangat, trough bar cokelat tua hangat.
Bar HP menjadi aprikot pudar (0.94,0.70,0.48), bar ULT gradasi pasir ke
terakota ke russet pudar. Disc tombol memakai tint terakota hangat saat
ditekan; tombol `dress()`/`dress_rpg()` (ikon orang, Peluncur, tombol
konteks) memakai cokelat terakota dengan rim pasir dan teks krem. Jejak
peta (jalur stasiun, rel, peron) dihangatkan secukupnya. Teks dan angka HP
tetap krem terang di atas panel cokelat yang cukup gelap untuk latar terang
maupun gelap. Warna efek tempur (angka kerusakan, COUNTER es) tidak
disentuh. Screenshot: `docs/ui-0.5.84-hud.jpg` (0.5.83 di atas, 0.5.84 di
bawah).

## Tahap 3: zap Vefects pada pukulan terkeras (0.5.85)

Efek petir memakai paket asli **Vefects Zap VFX** v1.0.4 (lisensi:
`game/Vefects/Zap VFX/LICENSE.txt`), disalin ke `game/Vefects/Zap VFX/`
pada jalur persis seperti referensi internal paketnya. Hanya closure yang
dibutuhkan yang ikut: scene `VFX_Zap_01_Red` dan `VFX_Zap_02_Blue`,
material-materialnya, tekstur Opti + LUT, dan shader partisikelnya.
Tekstur dikonversi lossless TGA->PNG (piksel identik) karena loader
runtime pck tidak melayani .tga sebagai Texture2D; material menunjuk
path .png yang sama.
(`SH_VFX_Particles_Shuriken`, `SH_Vefects_Zap_URP(+Add)`,
`SH_Vefects_Extra_Particles_URP(+Add)` beserta include-nya).
Demo, audio, dan varian warna lain tidak ikut.

Zap hanya muncul pada dua pukulan terkeras yang benar-benar mengenai
musuh — `_land_sword` sudah menghitung titik itu sebagai `finisher`:
pukulan terakhir kombo dan pukulan penutup serangan charge (tahan ATK).
`Player._zap_at` menginstance scene asli, menempatkannya di tanah pada
titik kontak, diskalakan 0.3 (sambaran stok ±10 m; pada skala ini ujinya
setinggi musuh), memutar ulang semua `GPUParticles3D`, lalu membebaskannya
setelah 3,3 detik (bolt hilang di bawah satu detik; bekas scorch memudar
selama tiga detik). Warna mengikuti skill terpilih: SKILL es
(`selected_skill` 0) memakai strike biru, ULT api (1) memakai yang merah.
Tidak ada perubahan pada UI, gameplay lain, karakter, kereta, rumah, atau
efek lain. Game memakai renderer Compatibility, jadi `SH_VFX_Particles_Shuriken`
mendapat patch GLSL minimal agar terkompilasi di GLSL ES 3.00:
`packUnorm4x8`/`unpackUnorm4x8` (tidak ada di ES 3.00) ditulis ulang
dengan operasi bit biasa yang identik bit-per-bit, dan tiga panggilan
`emit_subparticle()` dinonaktifkan — fungsi itu hanya ada di
Forward+/Mobile, dan cabang-cabangnya memang tidak pernah jalan di
scene zap (`sub_emit_count` = 0 bawaan, tak ada scene yang mengubahnya).
Nilai efek tidak berubah. Tanpa patch ini kedua sistem bolt utama
(Zap, Zap LUT) gagal kompilasi dan tak terlihat di Compatibility.

Verifikasi: `hud_review.gd` melaporkan dua check per pukulan (counter
`zap_strikes` naik + node efek asli ada di tree) dan screenshot
`14_zap_combo*` / `15_zap_charge*` diambil sesaat sesudah pukulan mendarat.

## Tahap 4: zap zona menyala + joystick sentuh (0.5.86)

Perbaikan dari penilaian HP tahap 3: petirnya kini lebih tebal
(instance diskalakan 0.5 lebar x 0.38 tinggi, dari 0.3 seragam) dan
zona sambaran **tetap menyala 3,2 detik** — burst VFX asli diputar
ulang (`restart()` pada Zap, Zap LUT, Zap Add, Zap Add Floor, Flare)
setiap 0,22 detik selama zona aktif, sementara scorch dibiarkan
memudar. Musuh yang masih berdiri dalam radius 1,7 m menerima damage
cicil 2,0 setiap 0,45 detik (damage dealing lewat jalur yang sama
dengan pukulan biasa). Layer glow latar ("Zap BG") dilepas dari
instance: slab putih transparannya terlihat seperti tiang tempelan
di langit; bolt, flare, sparks, scorch, dan kilat cahaya aset asli
tetap. Warna tetap mengikuti skill, dan zap tetap hanya pada pukulan
terakhir kombo dan pukulan penutup charge.

Joystick sentuh kini hanya ada saat disentuh: disc dan knob tidak
digambar sama sekali saat tidak ada sentuhan; saat disentuh ia muncul
di titik sentuh (origin floating yang sudah ada), dan hilang saat
dilepas. Matematika gerak dan kecepatan tidak berubah.

Verifikasi: `hud_review.gd` (38 check) — zona masih menyala setelah
beberapa detik, musuh yang ditahan di zona kehilangan HP dari cicilan
saja, stick muncul di bawah jempol dan hilang saat lepas. Screenshot:
`docs/zap-0.5.86-combo.jpg`, `docs/zap-0.5.86-charge.jpg`,
`docs/stick-0.5.86-held.jpg`, `docs/stick-0.5.86-released.jpg`.

## Tahap 5: optimasi CI (0.5.87, isi game identik)

Bottleneck CI ternyata bukan import atau build rilis (±4 menit saja),
melainkan render software-GL (llvmpipe, tanpa GPU) pada HUD review:
step capture 43,1 menit untuk skenario simulasi ±16 detik. Tiga
pemotongan biaya render, tanpa mengurangi satu pun dari 38 check dan
tanpa menyentuh isi game:

- Resolusi capture 1984×1088 → 1280×720 dan `--fixed-fps` 60 → 30
  (step capture: 43,1 → 19,2 menit).
- `hud_review._step()` kini menjeda redraw viewport lewat
  `RenderingServer.viewport_set_update_mode` selama menunggu physics
  (check hanya membaca state physics); `_shot()` menyalakan lagi
  sebelum menangkap frame. Property `render_target_update_mode` pada
  root Window ditolak Godot 4.7, maka dipakai API RenderingServer.
- Step capture: **2,7 menit** (total job ±2,9 menit), 38/38 check
  lolos, 0 error, screenshot tetap benar (zap menyala, stick tampil).

Timeout capture diturunkan 3000 → 1500 detik. Pipeline rilis tidak
diubah selain bump versi: prove-step delta tetap (terbukti menangkap
error nyata di tahap 3) dan hanya menelan ±0,7 menit.

## Tahap 6: zap dihapus + pintu rumah sungguhan (0.5.88)

Zap dicabut total dari `Player.gd`: const/preload, zona `_zaps`,
`_zap_at/_zap_strip_bg/_update_zaps/_zap_replay/_zap_tick`, dan
panggilannya di `_land_sword`/`_physics_process` hilang; serangan
kembali persis seperti sebelum tahap 3 (finisher tetap memicu
hitstop/VFX pedang biasa). Aset Vefects tetap terpaket tapi tidak
pernah di-spawn lagi (pack tidak berubah). Check zap di
`hud_review.gd` diganti check rumah.

Rumah: GLB `house.glb` adalah satu mesh (WoodTrim/Plaster/Brick/
Glass/RockTrim/RoundTiles) — daun pintu aslinya terpanggang di
permukaan. `_cut_house_doorway` memotong segitiga daun pintu dari
dinding depan (plaster di belakangnya memang sudah berlubang),
surface Glass dibuat transparan (alpha 0,25) sebelum `_dress`.
Daun pintu berengsel sungguhan (pivot + BoxMesh bermaterial
WoodTrim rumah sendiri, pane kaca, knob, collision sendiri)
berayun membuka 106° saat pemain < 2,7 m dari ambang dan menutup
pelan di belakangnya. Kolisi rumah diganti dinding bersegmen
dengan celah pintu asli + lintel; lantai dalam memakai material
RoundTiles rumah sendiri (+ tanjakan ambang 4°). Interior kode lama
(swap scene + teleport + tombol Masuk/Keluar) diganti: furnitur
`HouseInterior` (tempat tidur/meja/bangku/lampu) kini berdiri di
dalam shell GLB; `inside_house` mengikuti posisi (pintu masuk/
keluar jalan kaki), hujan mati lewat `_indoors()` Weather yang
sudah ada, rumput ditekan di dalam rumah dan apron halamannya,
tempat tidur tetap memulihkan HP penuh. Verifikasi: `hud_review`
35 check + `ContentSmoke` (pintu berayun, masuk, hujan, heal,
keluar) — screenshot `docs/house-0.5.88-{door,interior,window}.jpg`.

Catatan proses: pemotongan blok zap sempat ikut menghapus
`_strike()` dan `bed_distance()` (slice berlebih) — terdeteksi
parse/symbol error di CI cepat, keduanya dikembalikan utuh.

## Tahap 7: pengumuman kereta di dalam kereta (0.5.89)

Enam versi suara perempuan `pemberhentian-v1..v6.ogg` dari pemilik
dipakai sebagai pengumuman pemberhentian. Godot tidak bisa memutar
Opus, jadi keenam file di-encode ulang Opus ke Vorbis (q5, 48 kHz
mono) tanpa mengubah isi, tempo, pitch, atau loudness (durasi beda
<10 ms, mean/peak sama; totalnya sekitar 498 KB). Dipicu di
`Train._process` saat RUNNING, 13 detik menuju stop, hanya bila ada
rider dan kereta masih bergerak — selesai sebelum berhenti dan
tidak pernah terdengar di luar. Versi dipilih acak tanpa
pengulangan berturut-turut (`_pick_announcement`); ting-tong sudah
ada di dalam rekaman. Musik latar turun ke 0,22 lewat
`Music.set_duck` selama pengumuman lalu kembali; `rain_sound`
dikecualikan supaya hujan tetap berbunyi. `let_go` menghentikan
pengumuman bila pemain turun di tengah jalan. Verifikasi cepat di
`ContentSmoke`: 6 versi termuat (9-12 detik), 60x pick tanpa
repeat, board+drive sungguhan lalu trigger saat mendekati stasiun,
musik duck lalu kembali, dan senyap tanpa penumpang.

## Tahap 8: perbaikan rumah (lantai MegaKit, pintu aset asli, bisa keluar) + save progres (0.5.90)

Temuan uji HP: lantai dalam rumah bukan ubin MegaKit, pintu buatan
kode, dan sesudah masuk tidak bisa keluar. Akar bug keluar:
`keep_inside` meng-clamp semua posisi di footprint rumah ke kotak
2,45*scale, sehingga jalur ke pintu depan (2,96*scale) tertutup
dinding tak terlihat — masuk bisa (tertarik ke dalam), keluar
mentok. Perbaikan: koridor doorway (|x| < 0,62*scale di band depan)
tidak di-clamp, jadi jalan keluar lurus; trigger buka pintu
diperlebar 2,7 m ke 3,4 m. Lantai: GLB rumah tidak punya geometri
lantai dan material RoundTiles-nya ternyata genteng atap
(prim5 y 2,36-7,89) — slab lama memakai tekstur atap itu. Kini
lantai memakai `stone_anime.png` (flagstone MegaKit yang sudah ada
dan terpaket di project, sebelumnya tak terpakai) dengan repeat 3x.
Pintu: `_extract_house_door_leaf` memotong segitiga daun pintu asli
(WoodTrim + Glass, predicate sama dengan `_cut_house_doorway`) dan
menjadikannya daun berengsel di jamb kiri — kotak/pane/knob buatan
kode dihapus. Save progres baru: `SaveGame.gd` (user://savegame.cfg:
posisi, HP, yaw, menit jam dunia); `Main` autosave tiap 5 detik
bila berubah, saat aplikasi dijeda/ditutup, tidak pernah saat mati,
dan menerapkan save saat boot. Verifikasi di `ContentSmoke`:
material lantai = stone tiles 256px repeat 3, daun pintu ArrayMesh
(bukan BoxMesh), jalan masuk lalu keluar rumah dengan gerak asli,
dan save -> ubah -> muat kembali (posisi/HP/yaw).

## Tahap 9: pulau diperjauh (+110 m) + fix rumput rumah (0.5.91)

Pulau Utara digeser 110 m ke utara secara konsisten: `far.json`
`at` (62,65|-190 -> -300; semua isi pulau relatif terhadapnya),
`FarIsland.SOUTH_END` -88 -> -143 dan `_station_at` z -150 -> -260,
`RailLine.NORTH` -256 -> -366 dan `FAR_STOP_Z` -193,6 -> -303,6
(loop +220 m, far_stop sekitar 314 m; offset peron-stasiun sama
persis: dx 39,45 / dz 43,6), destinasi `far_station`/`far_valley`
dan label di `FullMap`, default `far_at` di shader air. MiniMap dan
peta penuh membaca `far.json` sehingga otomatis benar; pengumuman
kereta berbasis waktu (13 detik menuju stop) sehingga tetap
berbunyi pas mendekati stasiun tanpa perubahan kode. Save lama di
koordinat pulau lama ter-clamp aman ke pantai terdekat oleh
`keep_inside` yang sudah ada.

Rumput: akar bugnya patch rumput memang ditanam menimpa footprint
rumah dan hanya disembunyikan oleh toggle global `suppressed`
berbasis jarak pemain (apron 2,5 m) — keluar rumah melewati batas
apron menyalakan lagi semua patch termasuk yang di dalam rumah,
dan berjalan di sekitar rumah melintasi batas itu berulang-ulang
membuat rumput berkedip. Perbaikan: `Grass.build` kini menerima
clearing (pusat + half-size) dan melewati patch yang bertraksi
dengannya; Diorama mengisinya dengan footprint rumah + 1,2 m.
Toggle `suppressed` dihapus; tidak ada lagi yang bisa muncul di
dalam atau berkedip. Verifikasi `ContentSmoke`: kereta sungguhan
sampai di peron jauh pada loop yang lebih panjang, far_stop/length
tumbuh, peron sejajar stasiun, rect minimap memuat stasiun jauh,
destinasi peta pindah, nol patch di clearing rumah, dan
`suppressed` tak pernah toggle saat teleport mengelilingi rumah.

## Tahap terakhir: kereta bisa dimasuki + rumput rumah dipersempit (0.5.92)

Masuk kereta: tombol offer HUD (`Masuk Kereta`, `Jalan`, `Duduk`,
`Keluar`) sebelumnya hanya mengandalkan signal GUI `pressed`, padahal
Player.gd membaca sentuhan layar lebih dulu untuk stick/look — tap di
pintu kereta tidak pernah sampai menjadi boarding di HP (di desktop
tes memanggil `board()` langsung sehingga tak terlihat). Sekarang
offer button membawa indeksnya sendiri (`_press_offer.bind(i)`, fire
on press), dan Player membelanjakan sentuhan sungguhan pada tombol
offer yang terlihat sebelum sentuhan look/stick (`offer_at` di
TouchOverlay, dipakai di jalur luar dan di dalam kereta) — pola yang
sama dengan minimap dan tombol combat yang memang dibaca Player.
Label keluar diganti `Turun` -> `Keluar`. Interior kereta tidak
disentuh. Verifikasi ContentSmoke kini menyentuh tombol sungguhan:
`Masuk Kereta` -> rider berdiri di dalam coach dengan kamera
interior, offer Jalan/Duduk/Keluar muncul, tap Duduk/Berdiri bekerja,
lalu pengumuman tetap terpicu pada perjalanan berikutnya.

Rumput: clearing Tahap 9 bekerja per-patch — patch yang pusatnya
dalam radius clearing+3 m dibuang, dan dengan half 5,28 m itu berarti
kotak kosong ±16,5 m di sekitar rumah (9 patch hilang). Kini clearing
diterapkan di shader `toon_grass` per akar helai (`house_clear`:
pusat rumah, half = dinding luar 3,02*scale+0,19 ≈ 4,27 m) lewat
faktor `grow` yang sudah ada; semua patch ditanam lagi seperti
semula. Tidak ada helai yang berakar di dalam lantai/dinding rumah,
rumput di luar dinding tumbuh normal, dan tetap tidak ada toggle
runtime sehingga tak ada kedip. Smoke memeriksa parameter clearing
tepat di dinding, patch di luar rumah tetap ada, dan `suppressed`
tak pernah toggle mengelilingi rumah.

## Tahap ini: jalan masuk kereta + hujan bergantian + panel gear (0.5.93)

Kereta: di HP 0.5.92 karakter tetap tidak bisa masuk — tombol
`Masuk Kereta` memang bekerja, tetapi pintu kereta sebenarnya
terhalang dinding tak terlihat: `Railway._build_edge` membangun
"LineEdge" di sisi darat sepanjang pantai termasuk tepat di depan
pintu gerbong yang berhenti, 1,05 m dari tengah rel. Kini edge itu
punya celah di kedua peron (sekitar titik berhenti), tombol
`Masuk Kereta` dan teleport `board()` dihapus, dan gerbong membawa
collision sungguhan saat berdiri terbuka di peron: lantai, dinding
dengan celah pintu, dinding ujung, dan ramp ambang dari dek peron
ke lantai gerbong (satu body anak Coach, layer aktif hanya saat
state OPEN; ramp dan dinding sisi peron diputar mengikuti sisi
peron). Masuk dan keluar murni berjalan memakai joystick.
Deteksi "di dalam gerbong" dari posisi lokal coach
(`walker_local` + box interior); selama berjalan di dalam,
offer `Jalan`/`Duduk`/`Keluar` muncul dengan kamera pemain sendiri.
`Duduk` memasang mount bangku (rider, kamera interior, seperti
semula); `Berdiri` dari bangku kini mengembalikan kaki dan kamera
pemain di dalam gerbong (`_dismount_to_walk`) sehingga bisa jalan
keluar sendiri; `Keluar` tetap jalan pintas balik ke peron.
Interior kereta tidak diubah. ContentSmoke dan rail_review kini
membuktikan jalan masuk/keluar lewat gerakan, bukan tombol.

Hujan: penyebab "selalu hujan" — musim hujan (1 Des–1 Mar)
ditentukan dari kalender perangkat, dan fase shower dihitung dari
`_clock` yang selalu mulai 0 di tiap boot (fase turun pertama
200 s). Di tanggal perangkat mana pun pada musim hujan, sesi
selalu mulai dan sering berada dalam hujan. Kini spell mengikuti
jam dalam game: tiap blok enam jam membawa satu hujan
70–120 menit game (detik nyata) yang posisinya pseudo-random per
blok tetapi tetap selama hari itu (`spell_falling`); blok yang
memuat 09:00 mulai di fase 0 sehingga pagi selalu kering; hujan
sekitar seperempat waktu, bergantian cerah/hujan di semua tanggal
perangkat. Musik mengikuti spell yang sama (`wet_gain` mengganti
gain musiman): trek hujan hanya selama spell turun, suara hujan
hanya saat hujan turun, dan keduanya mati di dalam rumah dan
saat berjalan di dalam gerbong (`train_walk` dihitung indoors).
`season_gains` dipertahankan untuk music_check.

Pengaturan: tombol `Peluncur` kanan atas diganti tombol gear 48×48
(`SettingsButton`) dengan ikon gerigi yang digambar sendiri
(`GearIcon` di Main.gd, krem HUD) dibalut `dress_rpg` yang sama —
sisi membulat, oranye pudar. Panel `SettingsPanel.gd` (dimuat fresh
seperti Wardrobe) berisi: Bayangan Mati/Rendah/Tinggi (mematikan
shadow matahari / jarak 16 m blur lunak / jarak penuh 35 m seperti
semula), Kualitas (skala render 0.7/0.85/1.0), Batas FPS (30/60/
tanpa batas), slider Musik dan Efek Suara (bus yang sudah ada),
Sensitivitas Kamera (menulis `look_sensitivity` yang memang sudah
dipakai Player tetapi sebelumnya tak pernah disambungkan), dan
saklar Tampilkan FPS (label FPS baru di kiri atas). Setiap
perubahan langsung diterapkan lewat `GameSettings.apply`/
`apply_shadows` dan disimpan ke `user://settings.cfg`; saat boot,
Main menerapkan nilai tersimpan (termasuk sensitivitas dan
bayangan) setelah dunia dibangun. Tombol kembali ke peluncur
pindah ke dalam panel. Panel membuka menutup input pemain lewat
`settings_open` yang memang sudah menunggu di Player.

## Tahap ini: UI backpack (hotbar + panel kotak berpaging) (0.5.94)

Dari tiga gambar desain pengguna, persis strukturnya, warnanya
diselaraskan ke keluarga oranye pudar HudStyle yang sudah ada:
ikon ransel cokelat (digambar pengguna) dipotong checkerboard-nya
(kunci saturasi/kecerahan + erosi tepi), lalu dipetakan ulang per
luminans ke palet UI (BLACK → terracotta → brass → ivory, 75%
palet + 25% piksel asli agar gesper tetap hangat), dipadatkan ke
canvas 256×256: `game/ui/icons/icon_backpack.png`, terdaftar di
pack ui FixtureBuilder seperti ikon lain.

Hotbar bawah (`BackpackUI.gd`, dimuat fresh seperti Wardrobe dari
Main._build_hud): PanelContainer kulit gelap berborder brass di
tengah bawah berisi slot F terpisah, sembilan slot krem bernomor
1–9, dan slot backpack (`BackpackButton`, ikon + label E) — sama
seperti strip bawah gambar ketiga; ikon hati/makanan dan baris
atasnya tidak dibuat. Slot pemain lain kosong (item menyusul).

Panel kotak (gambar kedua): dim + panel tengah berborder tan,
tab "BACKPACK" menumpu di tepi atas tengah, inset gelap berisi
panah segitiga kiri-kanan (`ArrowIcon` digambar sendiri) dan kisi
7×3 slot (`Slot0..20`). Tiga halaman kosong (`PAGES=3`); panah
menonaktifkan diri di ujung dan meredup (modulate 0.35).
Buka-tutup: ikon backpack, klik dim di luar panel, Escape.
Selama terbuka `backpack_open` menahan input pemain (pola
settings_open). content smoke memeriksa hotbar ada, ikon membuka
panel, panah berpindah halaman dan mentok di ujung; hud_review
menambah cek yang sama plus screenshot 22_ransel.

## Tahap ini: farming semua pulau + fix air malam (0.5.97)

`Farming.gd` ditulis ulang untuk kedua pulau. Pohon pulau jauh
dipindai dari `FarIsland._trees` (asli yang disembunyikan + batch
MultiMesh Light/Faint) dan dicerminkan ke batch lewat `_mirror_far`
pada setiap fase animasi; batu jauh dari `FarNature`. Satu jebakan:
`Diorama._plant` juga memasukkan pohon pulau jauh ke group
`farm_tree`, jadi pohon yang sama terdaftar dua kali dan tebasan
selalu masuk ke duplikat `far=false`-nya — pohonnya tumbang secara
visual (node asli) tetapi entry `far` tidak pernah `gone` dan
tampilan jauhnya tidak ikut tumbang. `_scan` kini melewati
node-node milik FarIsland pada loop group.

Pohon/batu yang selesai kini disembunyikan (node tidak dibuang)
dan tumbuh kembali setelah jeda: pohon 90 detik, batu 60 detik
(`tree_respawn`/`rock_respawn`, ditimpa review menjadi 6/5 detik).
Satu bug lama ikut ketahuan smoke rilis: batch batu per blok di luar blok pertama per model
bernama `@Rock_Medium_1@2` (awalan unik Godot), sehingga scan `begins_with("Rock_")`
hanya mendaftarkan batu blok pertama (batch berikutnya bernama
`@MultiMeshInstance3D@n`) — sejak 0.5.96 hanya batu-batu itu yang bisa dihancurkan. Kini
scan memakai `contains("Rock_")` dan `_plant` kini memaksa
nama batch yang readable (`add_child(batch, true)`), jadi nama model tetap terbaca.

Hasil batu per pukulan mengikuti skala rata-rata instance:
`clampi(round(mean_scale*3), 1, 4)` — batu besar membayar lebih.
Setiap tebasan/pukulan memunculkan Label3D billboard `+3 Kayu` /
`+N Batu` yang naik ~1,1 m lalu memudar.

Bug air malam (garis lurus pucat tegak di pantai barat): strip
pucat itu ternyata film run-up `island_ground.gdshader` yang
memakai `water_color(sea)` dengan sea negatif (warna dangkal
terang) sampai tepat di garis air, sementara plane di luar garis
sudah navy oleh pipeline malamnya sendiri; sisa tepi berikutnya
adalah pita pasir basah gelap (`damp`) di antara film dan plane.
Perbaikannya berlapis dan malam-saja kecuali gradien: film
memakai `water_color(sea + 2.0)`, diskalakan ke navy plane
(`night` uniform baru di ground shader, ikut di-track Weather),
coverage malam dipaksa mencapai garis air, plane digelapkan
0,5–3 m pertama di malam hari agar bertemu nada pasir basah, dan
gradien warna dekat pantai diperlambat (pasir→turquoise 0–7 m,
turquoise→dalam 6–38 m). Siang hari tidak berubah selain gradien
dangkal yang sedikit lebih panjang. Shot malam 30 di hud_review
(`set_hour(22.0)`) menjadi bukti visualnya.

## Tahap ini: garis gradien air dari kamera tinggi (0.5.97 -> 0.5.98)

Umpan balik HP atas 0.5.97: garis lurus vertikal masih terlihat di
air dekat pantai, termasuk siang dan hujan — berbeda dari seam
garis-air malam yang sudah diperbaiki. Busa dan cincin hujan
menembus garis itu tanpa putus, jadi sumbernya warna dasar plane.
Dari kamera tinggi (sudut pandang HP), patahan kemiringan di
ujung-ujung `smoothstep` gradien `water_color` (`shore.gdshaderinc`)
terbentang di layar sebagai garis sejajar pantai beberapa meter
lepas pantai; shot CI kamera-rendah mengompresinya jadi tak
terlihat. Range dilebarkan: pasir->turquoise `smoothstep(0,14)`
dan turquoise->dalam `smoothstep(10,55)` (sebelumnya 0-7 dan
6-38), menyebarkan perubahan warna yang sama hingga patahan
tak lagi terbaca. hud_review kini punya shot kamera tinggi
32/33 (malam/siang) sebagai bukti; shot rendah 28/30 tidak
berubah tampangnya selain dangkal yang sedikit lebih panjang.

## Tahap ini: peta dua kali lipat, toko, tombol profil baru (0.5.98 -> 0.5.99)

Peta utama tumbuh seluas dirinya sendiri ke barat dan timur (172,8 m
menjadi 345,6 m lebarnya, 105,6 m tetap). Generatornya (`tools/build_island.py`)
menambahkan konstanta DX=432 piksel rencana di `metres()`, jadi setiap
pohon, batu, rumah, danau, dan jalan lama tetap persis pada koordinat
meternya (diverifikasi: nol properti/solid lama berpindah), sementara
kotak WATER/BEACH/GRASS melebar simetris dan scatter baru (hutan barat
dan timur, semak, batu pantai, kerikil, bunga) ditambahkan sesudah
scatter lama dengan pola yang sama. Konsumen ukuran dunia yang
hardcoded diperbarui:_rect peta penuh (`FullMap.gd`) dan default
`world_size` di `ground_color.gdshaderinc`.

Tombol toko (`ShopUI.gd`, ikon kios digambar `ItemArt.gd`) duduk tepat
di kiri kapak, pelat `dress_rpg` 48x48 yang sama, sejajar. Panelnya
meniru panel backpack: delapan benda abad pertengahan (pagar 6 kayu,
dinding kayu 12 kayu, gerbang 14 kayu + 2 batu, tembok batu 10 batu,
lentera 4 kayu + 3 batu, barel 5 kayu, peti 4 kayu, obor 2 kayu + 1 batu)
dibeli dengan `Farming.spend()`; yang dibeli masuk `BackpackUI.add_item()`
dan tersimpan di `user://backpack.cfg`. Tombol profil (`Wardrobe.gd`)
kini memakai `dress_rpg` 48x48 yang sama dengan gear dan kapak
(sebelumnya pelat hitam miring 50x40). hud_review menambah cek lebar
peta, pohon di daratan baru, keselarasan tombol, pelat profil, dan
pembelian nyata (kayu/batu berkurang, barang muncul di backpack),
dengan shot 34-38.

## Tahap ini: isi shop dari kit Medieval Village (0.5.99 -> 0.5.100)

Potongan kit dari Drive (8,4 MB) berisi lima model glTF/FBX beserta
tekstur basecolour-nya: pagar kayu tunggal, dinding plaster kayu-grid,
pintu datar, dinding bata tidak rata, dan peti. Thumbnail 256 px
dirender sekali dari model glTF memakai tekstur kit (rasterizer
numpy/PIL lokal: proyeksi perspektif, tekstur bilinear, pencahayaan
lambert) lalu dikomit sebagai PNG kecil `game/ui/icons/shop_*.png`
(total ~270 KB) — sisa kit tidak ikut masuk game. Shop kini lima
benda dengan harga lama: pagar 6 kayu, dinding kayu 12 kayu, pintu
kayu 14 kayu + 2 batu (nama tampilan berubah dari "gerbang" mengikuti
modelnya; id tetap `gate` agar simpanan backpack dari 0.5.99 aman),
tembok batu 10 batu, peti 4 kayu. Lentera, barel, dan obor keluar dari
katalog dan urutan backpack karena tidak ada di paket. Panel, tombol,
dan ekonomi tidak berubah; hud_review memverifikasi pembelian nyata
(pagar dan tembok batu masuk backpack dengan gambar kit-nya).

## Tahap ini: seluruh kit di shop, digerbang level (0.5.100 -> 0.5.101)

Keenam zip potongan kit (atap, balkon/penopang, jendela/pintu,
lantai/sudut/dinding, tangga, prop) menyumbang 171 model unik.
Thumbnail 192 px dirender dari glTF-nya seperti tahap sebelumnya
(tekstur yang tidak ikut di zip diganti tekstur basecolour sejenis
dari potongan pertama, genteng diberi tint terakota) dan dikomit
sebagai PNG kecil (~4,5 MB total untuk 171 ikon) — model dan kit
utuhnya tidak masuk game.

Level (`Progression.gd`, tersimpan di `user://level.cfg`): +3 EXP
per pukulan pedang yang mendarat di pohon/batu (dari sinyal
`counts_changed` Farming) dan nilai menurut HP per monster yang
dikalahkan (sinyal `defeated` Monster). Kurva naik level:
100 + (lv-1)*75 EXP. Shop menampilkannya sebagai bar di atas panel
beserta angka EXP; item terkunci menurut level (lantai 2, tangga
dan jendela 3, dinding/pintu/balkon 4, sudut dan pintu besar 5,
atap 6, prop 7) dan harga naik per tier — lima benda 0.5.99 tetap
Lv1 dengan harga semula. Daftar toko kini bisa digulir (satu kolom
penuh agar nama panjang muat) dan halaman backpack tumbuh ke 9
halaman untuk 171 jenis.


## Tahap ini: hologram placement dari hotbar (0.5.101 -> 0.5.102)

Alur membangun ala Minecraft: klik potongan di backpack untuk
menassignnya ke hotbar panjang bawah (slot 1-9; tersimpan di
`user://backpack.cfg` bagian `hotbar`, ikon + jumlah dari PNG toko).
Mengetuk slot (atau tombol angka 1-9) memulai placement
(`world/PlacementMode.gd`): karakter tetap bisa berjalan, hologram
biru tembus-pandang mengikuti 2,3 m di depannya dan menempel tanah
via raycast ke bawah (bisa menumpuk di atas potongan terpasang —
lantai di atas lantai, atap di atas dinding). Kamera selama
placement: SpringArm 2,7 m dan pivot digeser kanan 0,85 m sehingga
karakter terbingkai di kiri layar (gaya Silver Palace); serangan
dijeda (`placing`) selama mode aktif. F/klik/Pasang memasang model
asli lengkap dengan collision trimesh, mengurangi stok backpack
(`take_item`), dan tetap dalam mode selama stok ada; R memutar
45 derajat; Esc/Batal keluar. Potongan terpasang tersimpan sebagai
JSON di `user://placed.cfg` dan dimuat saat boot.

Model: 171 potongan katalog toko dikonversi dari glTF kit menjadi
GLB ringkas di `world/kitmodels/` (~7,3 MB mentah, tekstur 256 px, vertikal ter-weld, indeks uint16; part pack sendiri `kitmodels` agar tidak menyeret overlay world_art lama) — geometri
ditarik utuh dari node glTF, tekstur JPEG 384 px tertanam, dan
tekstur T_* yang tidak ikut di zip per-potongan diganti basecolour
sejenis dari potongan pertama (sama seperti renderer ikon 0.5.101).
Hanya potongan katalog yang dikirim, bukan paket kit utuh.
`hud_review` memverifikasi assign -> hologram -> kamera dekat ->
confirm mengurangi stok dan tersimpan (shot 40/41), dan cache GLB
dibebaskan di `_exit_tree` agar tidak ada RID bocor saat quit.


## Tahap ini: grid placement, spot terhalang, palu, fix rumput (0.5.102 -> 0.5.103)

Hologram kini menempel pada kisi dunia 1 m (`roundf` XZ) dengan yaw
yang juga di-snap ke kelipatan 45 derajat di ruang dunia (bukan
relatif kamera), sehingga modul kit 2 m selalu sejajar dan menempel
pas ke tetangganya. Validitas spot diuji dengan AABB hologram
(diresusutkan sedikit) terhadap AABB semua potongan terpasang:
terhalang -> hologram merah, label "- terhalang", dan confirm
ditolak; bebas -> biru seperti sebelumnya. Slot F hotbar kini
berisi ikon palu (`icon_hammer.png`, digambar PIL): mode
menghancurkan dengan kamera dekat yang sama, potongan terpasang
terdekat dalam 2,2 m dari titik di depan karakter menyala merah,
confirm menghapusnya dari daftar tersimpan dan dari dunia
permanen (tanpa refund ke backpack); F saat idle juga men-toggle
mode ini, slot palu berwarna salmon selama aktif.

Fix rumput kelap-kelip hitam (`toon_grass.gdshader`): sebelumnya
wajah belakang bilah membalik NORMAL, sehingga langkah terang
toon berganti dengan keadaan emission-only setiap bilah berputar
dibawa angin/kamera — terbaca sebagai kedip hitam. Kini kedua
wajah memakai satu normal atas semu dengan `abs(dot(N))` di
light(), dan COLOR instans di-clamp 0..1 agar tak pernah NaN/pow
negatif. `hud_review` memverifikasi snap grid, spot terhalang
menolak confirm (shot 42), dan demolish menghapus potongan
terpilih tanpa refund (shot 43).


## Tahap ini: Pengaturan tengah + animasi, tukar backpack/hotbar (0.5.103 -> 0.5.104)

Panel Pengaturan (`SettingsPanel.gd`): root kini meniru pola
backpack (posisi parent + ukuran viewport, disinkronkan ulang
saat resize) sehingga panel benar-benar di tengah — sebelumnya
frame lazy-create membuatnya menempel pojok. Panel di-anchor
tengah dari ukuran terukurnya (min 720x540, tombol dan slider
diperbesar) dan animasi tween offset+alpha: buka meluncur dari
190 px di atas ke tengah (0,34 dtk cubic-out), tutup meluncur
balik ke atas (0,25 dtk) lalu hidden.

Backpack/hotbar (`BackpackUI.gd`): potongan yang terassign
sembunyi dari panel (slotnya kosong di grid) — hotbar adalah
rumahnya. Klik potongan di panel memilihnya (slot panel gelap,
state `_pending_item`); mengetuk slot hotbar 1-9 saat panel
terbuka menukarnya masuk (penghuni lama kembali ke panel),
atau tanpa pilihan mengembalikan isi slot ke panel. Saat panel
terbuka hotbar diangkat di atas dim dengan modulate 0,55
("tenggelam") dan slot 1-9 tetap bisa diketuk; palu dan tombol
backpack di-IGNORE selama itu. Slot item yang sedang dipasang
berlatar gelap (label+badgenya terang), palu merah saat
demolish. `take_item` mengosongkan slot saat stok mencapai 0
dan sweep yang sama ada di `_refresh_hotbar`. `hud_review`
memverifikasi tengah/ukuran/geser Pengaturan dan seluruh alur
tukar, kembali, habis, dan slot gelap (shot 21/44).

## 0.5.105 — Kanal, jembatan buka-tutup, kapal terjadwal, papan buletin

Galian kanal di `Diorama.bare_ground_at` (x=7, lebar ±3,4 m = dua
kapal, z −16..16, danau ke basin selatan), mask air yang sama di
`island_water.gdshader`, dan blok kanal di `keep_inside` (seberang
hanya di jembatan atau dari ujung terbuka). `Canal.gd` membangun
jembatan kayu dua daun buatan tangan (papan, balok, engsel besi,
abutmen batu, tiang lentera) dengan collision di daunnya; kapal
nelayan dan papan buletin memakai GLB kiriman apa adanya
(`models/fishing_boat.glb`, `models/public-notice-board.glb`).
Kapal bekerja mengikuti jam game 10.00–17.30: profil kecepatan
halus (akselerasi 0,55 m/s², melambat 0,8 m/s di jembatan, merayap
ke titik henti), daun jembatan terbuka 72° saat kapal mendekat dan
menutup lagi setelah lewat (2,6 s), berhenti di area papan
(z=−9, papan di bank barat x=0,4 menghadap darat) sampai jam 15.00
atau 150 detik, lalu berputar dan kembali ke basin selatan.
Goyangan air mengikuti kecepatan. Rumput di atas galian diangkat
(`Canal._rake_grass` menghapus patch dari array Grass in-place).
`hud_review` memverifikasi galian, daun menutup/membuka/menutup,
dan kapal berhenti di papan (shot 45/46/47); `ContentSmoke`
memeriksa node Canal, dasar kanal, dan daun mulai membuka.

## 0.5.106 — Belahan barat menggantikan kanal timur; papan buletin berwarna

Kanal timur 0.5.105 diurug kembali (carve dihapus dari
`bare_ground_at` dan mask shader) dan jembatannya dihapus total.
Galian baru berupa segmen lurus selebar dua kapal di sisi barat
(CANAL_A→CANAL_B di `Diorama.gd`, diperpanjang ke laut jauh di
kedua ujung) mengikuti garis hijau peta dunia; prop dan solids di
dalam galian dilewati saat penanaman (`_in_waterway`). Kapal
berlayar dari laut jauh selatan menyusuri belahan, berhenti di
titik terdekat papan (STOP_T), lalu pergi ke laut jauh utara —
jadwal jam game sama seperti sebelumnya. Papan buletin dipindah
~21 m ke pedalaman dari titik henti dan sekarang warnanya tampil:
`Canal._fix_vertex_colors` mengaktifkan vertex-colour-as-albedo
pada material hasil generate GLTFDocument, yang sebelumnya membuat
papan tampak putih polos.

## 0.5.107 — Map kembali ke ukuran semula; airways, kapal, papan dihapus

Atas permintaan pemilik, pulau utama dikembalikan persis ke
keadaan sebelum tahap perluas map: `island.json` (172,8 x 105,6 m;
58 solids), mask tanah stasiun, dan gambar peta dikembalikan ke
versi induk commit perluasan (24b470d^), begitu juga default
`world_size` di `ground_color.gdshaderinc` dan rect pulau di
`FullMap.gd`. Semua titik lama (rumah, danau, hutan, arena,
pasir) tidak pernah berubah koordinatnya. Belahan air barat,
kapal nelayan, dan papan buletin dihapus total (Canal.gd dan GLB
kiriman dihapus, galian dan mask shader dicabut, entri pack
dibersihkan); jembatan tetap tidak ada. Shop, level, hotbar,
farming, rumah, kereta, dan UI tidak berubah. `hud_review`
memverifikasi lebar asli, ketiadaan node Canal, dan tanah barat
utuh lagi (shot 45/46), dengan spot placement dipindah ke tanah
lapang pulau asli.

## 0.5.108 — Tiga pulau dan kereta melingkar; Pulau Jauh dan Pulau Tebing

Atas permintaan pemilik (gambar rencana tiga pulau), dua pulau
baru ditambahkan jauh di seberang laut dan jalur kereta menjadi
satu lintasan melingkar tertutup dengan tiga stasiun. Pulau awal
tidak berubah sama sekali. Pulau Jauh (pusat 250,-430) berisi
gunung di tengah dan stasiun di baratnya, dikelilingi jalur kereta.
Pulau Tebing (pusat -160,-830) adalah pulau tebing curam: dua
puncak bersalju, danau di plateau, jalan tanah melingkar, tiga
titik pandang, dan stasiun di selatannya di atas pad datar.

Geometri rel ada di `RailLine.gd`: spline Catmull-Rom sentripetal
(α=0,5) melalui 63 titik kontrol, disampling tiap 0,5 m (lintasan
~2.992 m, radius tikungan terburuk ~18,6 m, tanjakan terburuk
~5,7%). Rute: pulau awal → panjat ke mulut goa Pulau Tebing →
terowongan bawah tanah sepanjang punggungan (bagian putus-putus)
→ keluar dekat stasiun tebing → turun melintasi laut di atas
jembatan trestle → Pulau Jauh, mengelilingi pulau → kembali.
Terowongan dibor di `CliffIsland.gd` (bore, dua portal batu, lampu
interior) dengan punggungan tanah ≥6,8 m di atas rel; di area
terbuka rel ditemani galian sempit. Kereta berhenti berurutan di
ketiga stasiun (`Train.gd` stop 0/1/2, sisi pintu per stasiun).

Pulau awal/daratnya, `island_index_at` di `Diorama.gd` memilih
pulau terdekat dari garis pantai (dipakai juga shader air, MiniMap,
musik); peta penuh kini punya 11 tujuan dalam tiga kelompok
(Awal/Jauh/Tebing). Perbaikan terkait: halaman stasiun Pulau Jauh
dikecualikan dari clamp pantai `FarIsland.keep_inside` — pintu
kereta di sana berada di luar batas rendaman kaki, sehingga tanpa
pengecualian itu pemain tidak bisa naik kereta di stasiun jauh.
`rail_review` memverifikasi radius tikungan, tutupan terowongan,
jarak pantai, naik/turun di ketiga stasiun, dan kunjungan darat di
Pulau Jauh dan Pulau Tebing; `hud_review` lulus hijau di
0.5.108.

## 0.5.109 (belum rilis): perluasan barat dan Toko Lavender

Pulau awal diperluas ke barat selebar setengah lebar lama (86,4 m):
pusat pulau kini (-43,2; 0), `world` 259,2x105,6, tepi timur dan semua
koordinat lama tidak berubah. Mask tanah dan gambar peta diperpanjang
dengan `tools/extend_island_west.py` (satu kali jalan; script tidak
idempoten). Di padang barat dibangun Toko Lavender (pusat -102; 16,
footprint 10x14 dari kit Medieval Village `kitmodels/`): teras dan
jalan tanah dari rumah lama, pintu tengah selatan, denah interior
sesuai brief — 3 set meja-sofa di dinding barat, 2 di timur, sofa L
di pojok tenggara, meja bar panjang dengan 4 kursi bar dan rak
botol di belakangnya, gudang peti di timur laut, jalan tengah kosong
dari pintu ke bar. Perabotan dari Fantasy Props MegaKit
(`world/shophouse/*.glb`, dikonversi `tools/convert_furniture.py`;
tekstur trim kit tidak tersedia di paket, jadi memakai tint dasar —
isi `google_drive/trim-textures-shop/` lalu jalankan ulang untuk
memasang artwork aslinya). Lavender (`lavender.glb`, ukuran chibi
asli tanpa skala) berkeliling di dalam toko dan menjual makanan/
minuman seharga kayu/batu yang memulihkan HP (`LavenderShop.gd`).
Destinasi peta penuh bertambah "Toko Lavender" (12 tujuan).

## 0.5.110: perbaikan tunnel, rumput lereng, stasiun

Tiga bug dari penilaian HP. Tunnel: permukaan heightfield di dalam
bore ditekan di bawah rel selebar `BORE_HALF` 2,85 m (blend sampai
7 m) penuh sampai muka portal, tabung batu hanya dari mulut ke mulut,
dan dasar kerikil membawa tabrakan sampai 6 m ke luar mulut sehingga
bisa berjalan kaki masuk. Slotnya dijahit kulit `cap` yang mengikuti
tanah tanpa tekanan +0,08 m, diangkat ke mahkota `ty+6,4` hanya
tempat tanahnya lebih rendah (di mulut, supaya kulit tidak memotong
bore setinggi kepala); mengikuti bentuk bukit asli membuat semua
lereng di atas tunnel tetap bisa dipanjat. Tabrakan tanah memotong
pita bore selebar cap. Rumput: tekstur ketinggian RG 16-bit per pulau
(texel ~2 m dari `ground_at`) membuat shader menanam akar tiap helai
di tanah di bawahnya. Stasiun: kotak bangku rata dinding rumah
(cepal tanpa celah jepit), kotak rumah selebar muka aslinya, kamera
fade mulai sedikit lebih awal, dan `platform_spot` memeriksa kapsul
bebas tabrak di titik turunnya. `rail_review` kini berjalan kaki
masuk tunnel dari sisi stasiun, memeriksa texel rumput terhadap
tanah, cap lewat raycast, dan jalan melewati bangku; HUD tetap
hijau. Catatan: garis hujan di interior tunnel adalah perilaku
sistem cuaca lama dan tidak disentuh tahap ini.

## 0.5.111: Pulau Tebing dihapus, dua pulau lagi

Pulau ketiga dihapus total: `CliffIsland` beserta aset tanah, peta,
tekstur batu, dan alat pembangunnya dibuang; shader air kehilangan
garis pantai dan danau tebing; kedua peta kehilangan pulau ketiga dan
tiga tujuannya (12 menjadi 9 tujuan); `Farming` tidak lagi mendaftarkan
solid tebing. Loop kereta memakai kembali segmen lama yang terbukti
(keberangkatan barat, sirkuit Pulau Jauh, jalur laut pulang) dan
mengganti detour tebing+tunnel dengan satu penyeberangan laut utara:
51 titik, 2.783 m, radius terketat ~33,6 m, tanpa menyentuh daratan di
luar kedua pantai. Kereta kembali dua pemberhentian (Awal dan Jauh)
seperti sebelum ada Pulau Tebing. Perluasan barat samping rumah, Toko
Lavender, tekstur ketinggian rumput, dan perbaikan stasiun/respawn
dari 0.5.110 tidak disentuh sama sekali. `rail_review` ditulis ulang
untuk dua pulau (tanpa cek tunnel) dan HUD hijau.

## 0.5.112: ExSpecial dari dash tahan, rel dipendekkan, rumah-toko berhadapan

Dash ditahan memasang `Attack_ExSpecial_01` (+ `_End`, preload, dan
cues/voice dari bank SwitchIn Ex): `Player` mencatat tombol dash
ditahan (sentuh/mouse/kunci, meniru pola hold ATK) dan di 0,16 dtk
mengubah sisa dash menjadi `_swing` ExSpecial yang dibidik assist —
timing dua strike, power 0,85, damage/efek/suara lewat jalur serangan
pedang yang sama. Tap tetap dash biasa (review combat membuktikan
`EXSPECIAL_HOLD` hanya saat ditahan). Rel dua pulau dipendekkan dari
2.783 m menjadi 2.471 m (38 titik, stasiun jauh 1.655 m, radius
terketat ~33 m, tanpa menyentuh daratan di luar pantai) dengan
memotong detour barat-laut dan menghaluskan jalur pulang; sirkuit
Pulau Jauh utuh. Rumah diputar menghadap barat dan Toko Lavender ke
timur supaya saling berhadapan — kulit, dinding tabrakan, daun pintu,
dan koridor `keep_inside` ikut berputar, interior persegi tidak —
dihubungkan jalan tanah pintu-ke-pintu yang dilukis ulang di mask
ground dan gambar minimap (`tools/repaint_house_shop_path.py`).
Tes menyesuaikan: hud_review berdiri di clearing terbuka untuk skill
(lompatan ULT bisa masuk lewat pintu yang terbuka), ContentSmoke
mendekati pintu barat dari arah depan.

## 0.5.113: tata interior rumah, lantai kayu, pintu toko, jaringan jalan cabang

Perbaikan dari penilaian HP atas 0.5.112. Interior rumah
(`HouseInterior.gd`): kasur dipindah dari jalur masuk pintu barat ke
ujung timur dinding utara (kepala di utara, bangku kaki di selatan);
nightstand, bangku, keset (sekarang tepat di dalam pintu barat), dan
figura dinding ikut ditata; `BED_STAND_POS`/`BED_WAKE_POS` dan semua
solid furniture diperbarui — Zhao berbaring dan bangun di posisi baru
tanpa perubahan kode Player selain konstanta fallback wake. Lantai
rumah (`Diorama.gd`): box batu terang + ramp pucat yang menjorok keluar
dan geser dari pintu (ramp di x lokal 0 padahal pintu di -0,62) diganti
9 ubin `shop_floor_wooddark.glb` MegaKit ditarik 0,45 ke dalam plus
ubin ambang kayu yang sejajar pintu (skala z 0,42). Pintu Toko
Lavender (`ShopHouse.gd`): `doorway_global()` memakai `to_global`
sehingga titik deteksi ikut rotasi toko — sebelumnya selalu selatan
tanpa rotasi, pintu tak pernah terbuka untuk pemain dari teras timur.
Jalan (`tools/repaint_house_shop_path.py` ditulis ulang dari gambar
0.5.111): jalan lama NS di samping rumah dan patch EW di depan toko
lama dipertahankan, cabang baru dari pintu barat menyambung keduanya
dan bercabang ke gerbang teras toko; yard selatan lama dihapus;
minimap digambar ulang mengikuti jaringan yang sama. ContentSmoke
diperbarui mengharapkan ubin kayu MegaKit, bukan box batu.

## 0.5.114: kotak ambang batu dihapus, porch samping didek ubin kayu

Verifikasi screenshot HUD atas 0.5.113 menunjukkan interior, lantai
kayu, dan jalan sudah benar, tetapi "kotak putih" di depan rumah
masih ada. Investigasi: slab pucat itu bukan lantai rumah (sudah
diganti ubin kayu) dan bukan porch samping model (sudah parse bounds
GLB: platform WoodTrim lokal x<-3,0, dunia utara) — biangnya adalah
box ambang lama `HouseDoorstep` di `_build_house`: BoxMesh polos
1,85x1,25 m abu pucat yang ditaruh 1,35 m di depan fasad barat
dengan celah rumput di antaranya. Box itu dihapus; ubin ambang
kayu `HouseDoorStep` yang menempel di dasar pintu menjadi pijakan
resmi. Porch samping rumah (platform + tiang + balok sampai y 2,61
lokal) ditutup dua ubin `shop_floor_wooddark.glb` di y lokal 0,18
plus collision `PorchDeck` di `_house_walls` setinggi dek.
`hud_review` kini juga memeriksa pintu Toko Lavender berayun
(`_door_pivot.rotation.y > 1,2` setelah menaruh Zhao 1,6 m di luar
ambang via `doorway_global`) — lolos `CHECK ok the shop door swings
open as she approaches`. Satu kegagalan Zhao di tengah jalan adalah
step `Hand review files over` (infra), bukan tes; rerun hijau.

## 0.5.115: rumput toko, props dalam rumah, celah lantai pintu, arch pintu, jalan lama tersambung

Sapuan teliti dari penilaian HP 0.5.114. Rumput: `toon_grass.gdshader`
mendapat `shop_clear` seperti `house_clear`; `Grass.build` menerima
rect toko (pusat dunia (-99.4,16), half (9.8,5.6) mencakup teras)
sehingga tidak ada helai berakar di dalam toko — sebelumnya interior
penuh rumput menembus ubin kayu. Props: `_build_nature` melewati
`_in_house_footprint(at, 0.6)` dan rect toko untuk props maupun
solids — dua `Pebble_Round_1` dari `island.json` yang mendarat di
dalam rumah (blob pucat di lantai) dan satu bunga di teras kini
dibuang di runtime. Lantai rumah: grid ubin digeser +0,41 ke bidang
pintu (pusat z -2.04..) dan `HouseDoorStep` dinaikkan 0,055 di z
3.02 — tidak ada lagi celah gelap di ambang dan tidak z-fight.
Pintu rumah: `_cut_house_doorway` memakai uji any-vertex di dalam
rect pintu (sebelumnya centroid meninggalkan fringe segitiga di
lengkung atas yang terlihat seperti gigi gergaji). Hujan: flag
`inside_shop` baru (`Diorama.is_in_shop`, rect interior toko)
ditambahkan ke gerbang `_indoors()` Weather — hujan tidak lagi
turun di dalam toko. Jalan: `tools/repaint_old_road_link.py`
melukis konektor tanah mengelilingi sudut barat-daya rumah dari
stub lama ke jalan pintu (sebelumnya sambungan 0.5.113 berjalan di
bawah footprint rumah sehingga tampak terputus di dinding) dan
memperpanjang ujung jalan diagonal lama ke pantai danau; minimap
diperbarui. `hud_review` menambah shot diagnostik 06h (porch
utara), 06i (sambungan jalan lama), 49b (lantai toko dari atas)
dan cek hujan di toko. Step handover `zhao-combat-review` gagal
tiga kali berturut (semua suite lolos) karena tarball PNG terlalu
besar untuk blob API — kini PNG dikonversi JPG (bila Pillow ada)
dan upload di-retry; hijau lagi.

## 0.5.116: bar Toko Lavender dibuka jalurnya, Lavender berjalan dengan benar

Penilaian HP 0.5.115: bar menghalangi Lavender keluar-masuk dan ia
kadang berpindah tanpa animasi jalan. Bar ditata ulang memakai
potongan yang sama: counter `BarCounter` dipersingkat ke 5,7 m dan
digeser ke x 0,35, empat kabinet di counter, kabinet kelima sebagai
`BackBarCabinet` di (3.5,-6.62); bookcase dirapatkan ke pojok
barat-laut (-4.62,-6.72); `_sofa_set(..., with_table=false)` untuk
set barat-laut — mejanya kini berdiri sendiri sebagai `SofaTableSW`
di (-3.35,5.2); props belakang bar (chest kedua, farmcrate_carrot,
candlestick barat) digeser agar koridor belakang bar lega.
`LAV_LOOP` diarahkan ulang lewat celah barat yang lebar dengan
jarak kapsul (r 0,3) dari semua collider.

Biang gerak: loop berjalan dalam koordinat lokal ShopHouse, tapi
`velocity` bersifat global dan ShopHouse terotasi PI/2 (pintu
menghadap timur) — Lavender berjalan 90 derajat melenceng dari
targetnya, mengorbit target (log trajektori hud_review: 60 detik
penuh di indeks 4, `walk=true`, melingkar ±0,5 m dari target),
geraknya tampak meluncur/menempel dinding, dan recovery lama
men-teleport posisinya. Kini pace diterjemahkan ke ruang dunia
lewat basis global parent (`_lav.get_parent()`), facing memakai
velocity lokal aktual (`parent_basis.inverse()`), dan sapaan ke
Zhao juga dihitung dalam ruang lokal. `move_and_collide` manual
diganti `velocity` + `move_and_slide`; recovery macet kini hanya
`_advance_lav()` lalu berjalan kaki — tidak ada penetapan posisi.

Verifikasi `hud_review`: cek clip Walk saat bergerak, sample
langkah per-frame maksimum 0,019 m (batas 0,12 — tidak ada
teleport), dan shot `51_lavender_jalan` menangkapnya mid-stride di
jalur barat dari jarak 2,85 m (di luar radius sapa 2,6 m, dalam
radius itu ia berhenti untuk menyapa). Jebakan tes: karena toko
terotasi, spot bidik harus koordinat lokal via `to_global`.

## 0.5.117: matahari terbenam sungguhan, bulan naik, cahaya lilin pet

Rencana pemilik sesudah 0.5.116: cahaya volumetrik lembut dari
matahari dan lampu (ringan di HP), matahari terbit/tenggelam nyata
dengan sore oranye lalu bulan naik, dan pet cahaya kuning seperti
nyala lilin yang muncul halus saat gelap, melayang menemani
karakter dengan sebaran lembut. `Weather._light` ditulis ulang:
elevasi matahari `52*s` menyeberangi horizon tepat 06:00/18:00
(sebelumnya 18+30s, tidak pernah tenggelam); `warm` dari `absf(s)`
sehingga fajar dan senja sama-sama oranye (`SUN_LOW` diperdalam ke
(1.0,0.52,0.26)); faktor `dusk` baru menggerakkan `fog_light_color`
ke oranye senja dan uniform `dusk` pada `day_sky.gdshader` yang kini
melukis pita oranye horizon di sisi matahari sesudah campuran
malam. Bulan menyeberang di azimuth berlawanan (`moon_s` dari
18:00, elevasi 50 derajat, energi 0,38) dengan cakram pucat
bertepian halus plus halo lebar di shader (`to_moon`).

Lampu: `ShopHouse._build_lights` dan lampu HouseInterior
mendaftar ke grup `warm_lamps` (meta `base_energy`/`base_color`);
`Weather._drives_lamps` mengadopsi mereka tiap frame (termasuk
yang dibangun belakangan) dan mengatur energi = base x
(0,55..1,40 mengikuti gelap) plus alpha halo. Halo memakai satu
tekstur radial bersama `Weather.glow_texture()` (Image 128x128,
falloff smoothstep) sebagai `Sprite3D` shaded=false — tanpa
lampu berbayangan baru.

Pet: `DragonPet` (model dragon.glb + pengendali yang sudah ada)
ternyata belum pernah di-instansiasi; kini dipasang Player di
`_ready` (`configure(self)`) dan `pets/dragon.glb` +
`DragonPet.gd` didaftarkan ke pack characters FixtureBuilder —
tanpa itu pack tidak bisa boot (ContentSmoke Zhao menangkapnya:
preload gagal di lingkungan pack). Cahaya lilin di
`DragonPet._build_glow`: OmniLight hangat (range 6,5, atenuasi
1,7, tanpa bayangan) + sprite halo, intensitas =
`1-smoothstep(0.10,0.55,daylight)` dengan flicker kecil, padam
siang hari.

Verifikasi hud_review: paksa 17:57 (cek `dusk` dan `to_sun.y`,
shot 52_sore dari kamera bebas di teras ke azimuth matahari) dan
20:30 (cek malam penuh, energi bulan, energi PetGlow >0,8, shot
53_malam ke azimuth bulan), lalu 12:00 cek pet padam. Handover
Zhao diperkuat: install Pillow bila absen dan downscale bila
tarball >9MB (blob API menolak 422).


## 0.5.118: ikon makanan lucu di menu Lavender, dompet coin, flyout kapak turun ke bawah

Menu Toko Lavender kini membawa ikon makanan/minuman lucu per hidangan
(apel, roti panggang, jus beri, susu berempah, sup jamur, paket perjalanan)
yang digambar prosedural di `ItemArt` — ikon saja; harga tetap kayu/batu
seperti semula. Panel menu dipertinggi (430→540) agar baris keenam tidak
meluber keluar panel.

Deretan kanan atas mendapat chip dompet coin di kiri tombol toko: ikon
coin emas + total kayu+batu sebagai "coin" pulau, tanpa batas, format
ringkas (999; 1000 tampil `1k`; 1500 `1.5k`; lalu `M`). Angka mengikuti
signal `counts_changed` Farming seperti label kayu/batu.

Flyout sumber daya kapak (kayu/batu) kini muncul ke bawah tombol kapak,
bukan meluncur ke kiri.

Suara Jepang Lavender + subtitle Indonesia di atas kepalanya belum
dimulai: paket 8 suara dan file subtitle masih menyusul lewat tautan
terpisah. Verifikasi hud_review: flyout di bawah tombol, format coin
1k/2k (kontor dikembalikan), ikon `LavIcon0` ada di menu; foto final
menu + kapak di `docs/menu-0.5.118.jpg` dan `docs/kapak-0.5.118.jpg`.

## 0.5.119: suara Lavender + subtitle, ikon cafe, dash ke depan, rumah-toko rapat, feri dua kali sehari

Paket Drive pemilik (`paket-lavender-suara-ikon.zip`) kini dipakai apa
adanya: 8 rekaman suara Jepang Lavender diputar `LavenderVoice` lewat
`AudioStreamPlayer3D` dengan subtitle Indonesia `Label3D` billboard di
atas kepalanya, teks persis `subtitle-lavender.txt` paket. Pemetaan
momen di `LavenderShop`: panel dibuka = sapaan lalu tawaran rekomendasi
(saat malam, sapaan malam lebih dulu), lama membaca menu = dua celoteh
menu, kurang bayar = baris kayu/batu, beli sukses = terima kasih,
panel ditutup = sampai jumpa. Karena pack hanya menyimpan byte mentah
tanpa `.import`, font subtitle dimuat dari byte `HudStyle.font()`,suara
dari byte `AudioStreamMP3.load_from_buffer`, dan ikon cafe lewat
`WorldArt.tex()` — pola yang sama dengan loader byte lain di game.

Menu memakai ikon kawaii-cafe paket untuk Roti Panggang
(`bread_loaf`), Jus Beri (`bubble_tea`), Susu Berempah (`coffee_cup`),
dan Paket Penuh (`croissant`); Apel Segar dan Sup Jamur tetap ikon
prosedural `ItemArt` karena paket tidak membawa apel/sup. Harga dan
khasiat tidak berubah. Lisensi kawaii-cafe (personal/commercial,
kredit diapresiasi, tanpa redistribusi mentah) disimpan di
`game/game/ui/food/LICENSE-kawaii-cafe.txt`.

Dash ditahan (`Player._try_exspecial`) kini menyerang ke depan searah
analog gerak: arah analog ditangkap `request_evade` ke
`_evade_direction`, dan tanda minus pada `-basis.z` yang membalik 180°
dihapus. Probe `zhao_combat_review` memeriksa `EXSPECIAL_AIM` dari
arah stick dan facing saat dash ditahan.

Rumah dan toko yang bolong ditutup. Rumah mendapat 5 pane kaca
`WindowGlass`, 2 kotak bunga, 2 lentera teras emissive + `OmniLight3D`
grup `warm_lamps`, tumpukan kayu bakar di sisi barat, dan karpet di
ruang dalam (`HouseInterior`). Celah cahaya segitiga gable toko
(brick front 8 m vs bentang 10 m) ditutup slab flashing plester
`GableFlashing` mengikuti garis lereng di kedua ujung — di dalam
membaca sebagai trim segitiga yang bersih.

`ShopShip` menggantikan dermaga pendek lama: pantai barat dekat toko
garis airnya di x≈-162 (dihitung dari fungsi `bare_ground_at`), jadi
dermaga kini ramp landai tunggal (satu slab collision miring, tanpa
lompat) dari x=-114 memanjang ke x=-163 dengan tiang masuk air dan
lampu ujung `warm_lamps`. Kapal feri (aset `fishing_boat.glb` pulihan
kit harbour) berlayar dari x=-320, merapat di berth x=-168 (air 1,4 m)
di samping ujung dermaga pada jendela game-clock [[7.67,9.5],
[15.67,17.5]] — kurang lebih 07:40 dan 15:40, sesuai dua kali sehari
di Weather.hour. Tanah di belakang toko x-123..-108, z4,5..27,5
diratakan y=0 dengan blend smoothstep (tanpa pijakan), dan
`_build_nature` melewatkan properti+solid dari x-168..-109,3,
z4,5..34,5 agar ladang dan jalur dermaga bersih untuk farming nanti.

Verifikasi `hud_review`: cek ikon cafe, sapaan/subtitle/terima kasih/
sampai jumpa/malam, ladang datar (span 0.000) tanpa properti mengakar,
kapal merapat lalu pergi; foto `50b_suara_lavender` (subtitle di atas
kepala), `54/55` rumah, `56/57` toko (gable tertutup), `58` belakang
toko, `60_dermaga`, `61_kapal` (kapal mengapung di laut), dan
`62_rumah_depan` (kaca, flowerbox, lentera).

## 0.5.120: menu 11 hidangan, atap toko rapat, harbour barat daya, loading gerbong

Menu Toko Lavender diperluas dari 6 menjadi 11 hidangan memakai semua
ikon makanan kawaii-cafe yang sudah ada di paket, apa adanya: Permen
Warna-warni (+40 HP, 2 kayu), Donat Gula Hangat (+110 HP, 5 kayu),
Cupcake Krim Beri (+185 HP, 7 kayu + 1 batu), Makaron Warna-warni
(+330 HP, 3 kayu + 7 batu), dan Sushi Pantai Barat (+370 HP, 10 kayu +
3 batu) bergabung dengan Apel, Roti, Jus, Susu, Sup, dan Paket yang
sudah ada — urutan menu menaik menurut khasiat dan biaya kayu/batu
yang masuk akal. `cash_register` dan `menu_board` dikeluarkan dari
pack karena tidak terpakai sebagai ikon makanan; `chef_hat` kini
menghiasi baris judul panel. Daftar yang panjang digeser rapi di
dalam panel lewat `ScrollContainer` `LavenderScroll` + `LavenderRows`,
tombol Beli selalu terjangkau.

Atap toko dirapikan ulang: flashing miring lama (sudut ~31° dari
perkiraan keliru) dibuang. Dengan profil underside GLB yang diukur,
brick front gable dinaikkan 0,38 m sampai menancap ke underside atap
dan strip plester `GableStrip` mengikuti lereng ~51° menutup sisa
segitiga ke arah eaves — tidak ada lagi bidang yang menyeberangi
ruang dalam toko.

Dermaga dan kapal dipindah ke sudut barat daya, titik pantai terdekat
ke air dalam dari toko, jadi jalur dari toko pendek: quay land end di
(-132, 38) dan ujung pier di air dalam (-152, 47.5), satu ramp landai
tanpa lompat. Fish shop kit 6x4 dibangun di tepi quay dengan pintu
menghadap dermaga; rowboat dari pack Cartoon 3D Harbour di Drive
diduduhkan apa adanya; bench, barrel, dan fish crate dari kit
shophouse; bollard, rope coil, lobster trap, buoy, lampu harbour,
dan container dibuat prosedural sepalet. Kapal feri `fishing_boat`
tetap, tetap datang dua kali sehari (jendela game-clock yang sama)
dan merapat di air dalam di samping ujung pier sepanjang garis pier.
Lahan rata belakang toko untuk farming tidak berubah; zona bebas
properti di `Diorama` diperpanjang menutupi area harbour baru
(x -162..-116, z 30..54).

Layar muat dibangun ulang meniru foto gameplay stasiun dari pemilik:
kamera tetap setinggi peron di viewport 3D sendiri, kereta memakai
model `train.glb` yang sama dengan susunan mobil `Train.gd` (lokomotif,
tender, dua gerbong) dengan daun pintu tertutup, berjalan terus dari
kiri ke kanan — roda berputar, badan bergoyang halus — lalu berputar
halus kembali dari sisi jauh tanpa putus. UI gameplay dan Zhao
disembunyikan `Main` selama veil naik. Sisi kiri hanya teks polos
tanpa kotak/panel: judul, info update 0.5.120, dan caption tahap;
tombol START juga teks saja, bangun setelah loading benar-benar
selesai dan memulai game; veil teleport tetap otomatis. Model sumber
GLB dibebaskan setelah cloning agar tidak bocor saat keluar
(PagedAllocator gate di tes HUD).

Verifikasi `hud_review` (181 CHECK): ikon cafe baru per baris,
scroll menu (`50c_menu_bawah`), atap dalam toko (`63_toko_bawah_atap`)
dan rumah (`64_rumah_dalam_atap`), dermaga dari arah toko
(`65_dermaga_dari_toko`) dan ujung pier (`66_dermaga_ujung`), kapal
merapat di berth baru (`61_kapal`), dan layar muat gerbong
(`06c_layar_muat`). Lisensi Cartoon 3D Harbour disimpan di
`game/game/world/models/LICENSE-cartoon-3d-harbour.txt`.

## 0.5.121: loading gerbong endless, dermaga sejajar di samping toko

Layar muat dibangun ulang sesudah penilaian 0.5.120: yang tampil kini
hanya gerbong coach dari `train.glb` yang sama dengan gameplay kereta —
sepuluh gerbong berantai tak berujung yang posisinya berputar (wrap)
sehingga tidak pernah habis, dilihat kamera peron 3/4 setinggi gameplay,
seperti rekaman gerbong berjalan itu sendiri. Susunan lokomotif+tender
0.5.120 yang tampak datar dari samping dibuang. Mesh diduplikasi per
gerbong agar kaca transparan benar dan model sumber dibebaskan sesudah
cloning (gate leak HUD). Info update dan START tetap teks polos di kiri
tanpa kotak/panel; kamera digeser agar atap gerbong terdekat tidak
menyentuh baris teks terakhir.

Dermaga dibangun ulang sejajar sumbu sesudah versi miring 0.5.120
ditolak: apron papan di selatan Toko Lavender (pusat (-118, 33), atas
0,10), satu pier lurus ke selatan z 38→47 dengan ramp landai 0,10→0,55
dan satu slab collision miring, tiang berpasangan sejajar. Fish shop kit
6x4 di ujung timur baris belakang (-114, 31.5) dengan pintu menghadap
pier; container prosedural tegak berotasi 90° di ujung barat (-124, 32)
— tidak lagi menutupi fish shop dari arah toko. Bench, barrel, fish
crate, lobster trap, rope coil, bollard berbaris rata, lampu sudut
apron dan ujung pier, rowboat mooring di barat pier, dan buoy berjejer
di air — semua memakai aset existing apa adanya, tanpa benda miring.
Feri tetap datang dari selatan dua kali sehari (jendela yang sama) dan
berthing di air dalam di timur ujung pier. Lahan farming belakang toko
tidak disentuh; zona bebas properti `Diorama` mengikuti harbour baru
(x -130..-107, z 34..50).

Verifikasi `hud_review` (181 CHECK): layar muat gerbong endless
(`06c_layar_muat`), dermaga dari ujung pier (`66_dermaga_ujung`) dan
dari arah toko (`65_dermaga_dari_toko`), kapal berthing (`61_kapal`).


## 0.5.122: layar muat dihapus, dermaga bisa dimasuki, skin Dust Bunny Zhao

Tiga poin penilaian pemilik atas 0.5.121 dikerjakan dalam satu rilis:

1. **Loading screen kereta dihapus total.** `LoadingScreen.gd` dan backdrop-nya
   dihapus; boot langsung ke `Main`, teleport antar-area dan tombol kembali
   langsung tanpa veil. Tidak ada loading screen pengganti. Tes HUD sekarang
   memeriksa absennya layar muat (dan gagal bila komponennya kembali ada).
2. **Dermaga bisa dimasuki jalan kaki.** Collision tembok selatan fish shop
   dipecah menjadi piece SW/SE + lintel sehingga doorway benar-benar terbuka;
   daun `shop_door_2_flat` terbuka rata di dalam dinding. `YardCollision`
   dihapus; apron slab rata di `APRON_TOP`, tanah yard diratakan via blend di
   `Diorama.gd`, dan koridor pier (x -120.2..-115.8, z 37.5..47.6) dikecualikan
   dari clamp `keep_inside` supaya ujung pier bisa dicapai jalan kaki tanpa
   lompat. Props dirapikan sejajar sumbu. Lahan farming belakang toko tidak
   disentuh. Tes HUD berjalan menyusuri pier sampai ujung dan masuk lewat
   doorway fish shop sampai ke dalam toko.
3. **Skin Dust Bunny Zhao + scythe.** `DustBunnyZhao.glb` (mod fan-made
   "Dust Bunny Zhao" oleh _The_Void_, GameBanana 732586, CC BY-NC-ND 4.0; lihat
   `CREDITS.txt`) mengganti 4 mesh Zhao (Body/Hair/Face/Weapon) di
   `ZhaoVisual.gd`: GLB diparse manual, vertex dikonversi Tm2 penuh
   `(-x,-z,y)` ke ruang-bind Z-up ufbx, JOINTS_0 dipetakan ke bind Skin asli
   via indeks tulang skeleton (`get_bind_bone`, karena nama bind ufbx kosong).
   Skeleton, animasi, efek, dan suara tetap asli; senjata mengikuti tulang
   yang sama dan tetap tersembunyi saat idle santai. Tes HUD memeriksa skin
   terpasang, AABB rambut telinga lebih tinggi dari rambut lama (z-bind
   > 1.24), dan shot idle/jalan/menyerang.

Verifikasi `hud_review`: absen layar muat, walk-test pier + doorway,
skin terpasang (`69_zhao_bunny_idle`, `70_zhao_bunny_jalan`,
`71_zhao_bunny_serang`), pintu dermaga (`67_pintu_dermaga`), jalur pier
(`68_jalur_pier`).


## 0.5.123: dermaga bersih berpagar, karakter Maid + Miyabi, lari tempur Zhao menyeret senjata

Lima poin penilaian pemilik atas 0.5.122 dikerjakan dalam satu rilis:

1. **Rumput dermaga bersih.** Rect `dock_clear` di shader `toon_grass`
   (`Grass.gd`/`Diorama.gd`): tidak ada bilah rumput di atas ubin kayu
   apron/pier dermaga (x -126.4..-109.6, z 27.8..47.2).
2. **Pagar dermaga.** Di `ShopShip.gd`: pagar kayu sejajar tepi di sisi
   utara (z 28.15, satu celah pintu di sudut barat laut x -119.7..-117.7),
   barat (x -125.9, celah jalur z 29.9..32.5), dan timur (x -110.1).
   Sisi depan (pier) dan ujung pier tetap terbuka tanpa pagar; jalur dari
   halaman Toko Lavender ke apron dan sepanjang pier tetap bisa dilalui
   jalan kaki tanpa lompat dan tanpa tersangkut. Lahan farming tidak
   disentuh.
3. **Maid karakter baru.** `goth-maid.glb` apa adanya + 55 animasi Zhao
   di-retarget offline oleh `tests/retarget_maid.gd`: FK absolut-lokal dari
   track Zhao, basis bind-frame (`Gz * restZ^-1 * restM`), busur arah
   terpendek hanya untuk 8 tulang lengan, origin `gm` dari rantai parent +
   offset rest lokal (rumus delta lama terbukti menyisakan lengan di
   posisi rest), dan `_rest_child` mengabaikan tulang sekunder `_Sec_`
   (lengan bawah Maid punya anak sleeve lebih dekat daripada Hand).
   Tinggi disamakan Zhao (`MAID_SCALE 1.0370`). Pedang Zhao digantung di
   `Bip001 Prop1` mengikuti animasi Zhao; saat idle santai senjata tidak
   dipasang seperti Zhao. Node runtime tetap `ZhaoVisual`, dipilih lewat
   tombol Wardrobe dan disimpan di SaveGame kunci `character`.
4. **Miyabi karakter baru.** `miyabi.glb` apa adanya dengan 51 animasi
   aslinya, dipetakan lewat `CLIP_MAP` di `MiyabiVisual.gd`; tinggi asli
   GLB (lebih tinggi dari Zhao). Senjata mengikuti animasinya: sarung
   katana (Weapon02) selalu terlihat saat pose none, bilah (Weapon01/04/05)
   hanya saat attack, Weapon03 (efek burst) selalu disembunyikan.
5. **Lari tempur Zhao menyeret senjata.** `Run_Start/Run_Loop/Run_End`
   di-override dari klip lari battle asli khusus mode tempur; eksplorasi
   santai tetap MainCity Run dan sprint tetap animasinya sendiri. Maid
   ikut memakai lari ini karena memakai klip Zhao yang sama.

Verifikasi `hud_review`: shot 72 dermaga bersih berpagar dari arah toko,
68 jalur pier, 73 Maid di menu Karakter/Penampilan, 74 Maid idle santai
tanpa senjata, 75 Maid menyerang, 76 Miyabi di menu, 77 Miyabi menyerang,
78 Zhao lari tempur menyeret sabit. Diagnostik retarget: arah segmen
lengan pada file `.res` hasil retarget persis mengikuti arah Zhao
(`APPLYARM` == `GMCHK`), sesudah dua bug terakhir diperbaiki (origin
rantai-parent dan pengabaian tulang `_Sec_`).

## 0.5.124: cahaya karakter, Miyabi dihapus, animasi Maid penuh, sepatu Zhao, UI + jual-beli Toko Lavender

Enam poin penilaian pemilik atas 0.5.123 dikerjakan dalam satu rilis:

1. **Pencahayaan karakter.** `Player.gd` memasang `SpotLight3D`
   "CharacterFill" yang menempel di kamera (energi 2.8, jangkauan 30,
   sudut 55°, tanpa bayangan) khusus menerangi karakter tanpa membuat
   dunia terang. `_brighten_character()` mengangkat material karakter
   sendiri: material standar dapat emission dari tekstur albedo yang
   bayangannya diangkat, material shader toon Zhao/Maid mendapat
   `albedo_tint ×1.5`. Uniform baru `emission_lift` di
   `zhao_toon.gdshader` mengangkat area nyaris hitam (rambut/gaun Maid)
   khusus Maid 1.0, Zhao 0.4. Dipanggil sekali lagi secara deferred
   karena visual membangun materialnya secara malas; dijaga idempotent
   lewat meta `character_brightened`.
2. **Miyabi dihapus total.** Tombol menu, branch `set_character`,
   `MiyabiVisual.gd`, dan `miyabi.glb` dibuang; tes kini memeriksa
   tombol Miyabi memang tidak ada. Zhao dan Maid tetap ada.
3. **Animasi Maid retarget v5.** `tests/retarget_maid.gd` kini
   menganimasikan semua tulang: 170 tulang sekunder `_Sec_` mengikuti
   ancestor intinya secara kaku relatif bind pose (rok → pinggul,
   rambut → kepala, dst.), jari memakai busur lengan yang sama dengan
   tulang lengan terdekat sehingga menggenggam senjata, dan tulang
   inti tetap persis v4. Hasil: 216 track per klip (sebelumnya ~52),
   `APPLYARM == VERIFYARM` persis arah lengan Zhao. Shot HUD: Maid
   berlari beberapa frame dan menyerang tanpa bentuk ngacak
   (`docs/81_maid_lari.jpg`).
4. **Sepatu kiri Zhao (akar masalah: UV Dust Bunny).** Accessor
   TEXCOORD Body/Hair/Sword di `DustBunnyZhao.glb` mendeklarasikan
   float32, tetapi datanya ternyata pasangan half-float (u, v dari
   bawah) plus 4 byte cadangan per vertex; membaca sebagai float32
   membuat U kolaps ke ~0 dan seluruh outfit belepotan — termasuk
   sepatu kiri yang beda. `_read_uvs()` di `ZhaoVisual.gd` sekarang
   mendeteksi bentuk packed (U float32 < 0.02) dan men-decode
   half-float dengan flip V: `(u, 1 - v)`. Pulau UV hasil decode cocok
   persis (selisih 0.000) dengan UV asli `Zhao.fbx` di semua region
   (kaki, kepala, torso, tangan, rok) — memakai dump ground-truth dari
   `inspect_characters.gd`. Accessor Face memang float32 sejati dan
   tidak diubah. Kedua sepatu kini sama (`docs/79_zhao_menu.jpg`).
5. **UI Toko Lavender.** Panel tidak lagi di `CenterContainer` dan
   tidak menempel tepi kiri: `_fit_panel()` menempatkannya dari ukuran
   viewport aktual saat dibuka (tengah-agak bawah, bergeser ke kanan
   18% lebar panel, margin tepi) — perlu viewport langsung karena
   rect root di atas panel tidak mengikuti resize jendela di semua
   shell (root terukur 320×0 di CI). Saat dibuka,
   `Player.set_shop_framing(true)` men-tween `Camera3D.h_offset` ke 1.6
   selama 0.45 s sehingga Zhao meluncur halus ke kiri layar dan tampil
   penuh di samping panel (gagal-total bila panel kembali dock kiri:
   Zhao akan tertutup panel).
6. **Jual kayu/batu menjadi coin.** `Farming.gd` kini punya saldo
   `coins` persisten (section `farm`) dan `add_coins()`; chip coin HUD
   (`ShopUI.gd`) menampilkan saldo asli, bukan `wood+stone`. Di panel
   Lavender ada baris jual: kayu 2 coin, 5 kayu 10, batu 4, 5 batu 20
   (`LavenderShop.gd` `_sell()` via `farm.spend` lalu `add_coins`).
   Makanan tetap dibeli pakai kayu/batu dan coin belum bisa dibelanjakan
   di mana pun, jadi tidak ada putaran jual-beli yang menguntungkan.

Verifikasi: HUD hijau penuh (203 CHECK) termasuk panel pas di layar +
baris jual terlihat, Zhao terukur di 31% lebar layar saat panel terbuka,
menu tanpa Miyabi, Maid lari/malam, dan penjualan kayu menambah coin.

## 0.5.125: skin Zhao diperbaiki (UV langsung + cahaya diturunkan), animasi Maid retarget v6 total

Dua poin penilaian pemilik atas 0.5.124 dikerjakan dalam satu rilis;
enam poin 0.5.124 tidak diulang:

1. **Skin Zhao tampil seperti aslinya.** Akar masalah ganda. (a) UV:
   accessor Body/Hair/Sword Dust Bunny mendeklarasikan float32 tetapi
   menyimpan half-float berpasangan; decode sebelumnya memakai
   `(u, 1-v)` (flip vertikal) yang mencocokkan UV FBX lama tetapi
   tekstur bunny dilukis untuk sampling langsung — hasilnya pulau
   tekstur salah: sepatu ungu magenta, kaki belang, manset ungu,
   outfit hijau/ungu menyala. Kini `_read_uvs` di ZhaoVisual.gd
   menyampling pasangan half-float langsung `(u, v)` (deteksi encoding
   dipertahankan; Face tetap float32 asli). Render offline dan HUD
   membuktikan desainnya koheren: jaket hijau gelap/hitam, celemek dan
   rok putih, aksen ungu kecil, rambut pirang kembar dengan telinga
   kelinci berujung oranye, headphone jingga, sepatu putih. Tekstur
   skin tidak diubah. (b) Cahaya karakter diturunkan: fill kamera
   2.8→1.15, emission material standar 0.42→0.18, `albedo_tint`
   ×1.5→×1.12, `emission_lift` Zhao 0.4→0.15 dan Maid 1.0→0.5.
   Siang tidak lagi silau/terbakar putih; malam tetap terbaca
   (docs/87_zhao_malam.jpg, docs/92_maid_malam.jpg).
2. **Animasi Maid retarget v6 total.** Retarget v5 menyalin deformasi
   bind-relative tanpa koreksi hadap: Zhao menghadap +Z, Maid −Z,
   bind pose berbeda (lengan Zhao menggantung, Maid T-pose), sehingga
   pose Maid termirror dan puntir (lengan lurus kaku, jari terbuka
   aneh — screenshot penilaian pemilik). V6 menyalin arah global:
   `basis_maid = R_y(180°) · basis_zhao · Arc_tulang`, dengan Arc
   busur-terpendek dari arah tulang Maid ke arah tulang Zhao
   (bone-local), sehingga arah tulang-ke-anak cocok persis dengan
   Zhao pada semua frame tanpa peduli bind pose. Root/pelvis memakai
   delta posisi dunia Zhao yang diputar R dan diskalakan rasio
   tinggi pinggul 1.4101. Sekunder dipetakan semantik ke rantai
   `Ctr_*` Zhao: rok belakang/depan/samping, seluruh rantai rambut ke
   `Ctr_B_HairA`, telinga kucing ke `Ctr_L/R_Ear` (146 tulang
   sekunder); sisanya (coatskirt, bust, sleeve, fox tail) mengikuti
   induknya. Jari dipetakan anatomis (Finger0..4 = Thumb..Little;
   jarak basis jempol membuktikan urutannya). Prop1 senjata dilacak
   seperti tulang inti sehingga pedang mengikuti tangan persis
   seperti di Zhao. Verifikasi di dalam script: 88 pasangan arah
   tulang inti pada MainCity_Idle/Walk/Run/Attack_Normal_01 menyimpang
   maksimal 0,09° dari Zhao (termap R), posisi root eksak 0,0000;
   screenshot HUD hud11 (menu/idle/serang/lari/malam) dibandingkan
   langsung dengan screenshot penilaian 0.5.124 dan render tampang
   asli dari tekstur bunny.

Verifikasi: HUD hijau penuh (203 CHECK, 0 FAIL) dengan skin dan
animasi baru; docs/86_zhao_menu.jpg … docs/92_maid_malam.jpg.
