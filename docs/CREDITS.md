# CREDITS — Re - Traveller

Aset di proyek ini adalah aset orisinal atau aset pihak ketiga dengan lisensi
yang dicatat di bawah. Tidak ada aset,
karakter, nama, atau UI dari Octopath Traveler (atau game lain) yang disalin.

## Font

| Berkas | Keluarga | Lisensi | Sumber |
| --- | --- | --- | --- |
| `PixelifySans-Regular.woff2`, `PixelifySans-SemiBold.woff2`, `PixelifySans-LatinExt.woff2` | Pixelify Sans | SIL Open Font License 1.1 | npm `@fontsource/pixelify-sans` (5.3.0) |
| `Jersey15-Regular.woff2` | Jersey 15 | SIL Open Font License 1.1 | npm `@fontsource/jersey-15` (5.3.0) |

Teks lisensi lengkap ada di `launcher/ui/fonts/OFL-pixelify-sans.txt` dan
`launcher/ui/fonts/OFL-jersey-15.txt`.

Keputusan tipografi: **satu keluarga** (Pixelify Sans) dipakai untuk seluruh UI.
Regular untuk teks isi, SemiBold untuk wordmark dan tombol aksi. Jersey 15
disimpan sebagai cadangan untuk angka damage/harga nanti. Font blackletter
(Jacquard 12) sempat dipakai lalu **dibuang**: hasil uji baca pada layar 720p
membuat kata "TRAVELLER" terbaca "TKAVELLEK", jadi tidak layak untuk UI.

## Seni & ilustrasi

| Aset | Cara dibuat | Catatan |
| --- | --- | --- |
| `launcher/ui/textures/logo_crest.png` | Gambar orisinal dibuat khusus untuk proyek ini dengan model gambar AI (24 Okt 2026), lalu diolah `tools/gen_logo.py` menjadi pixel art 256×256 (downscale integer + snap ke palet 32 warna) | Lambang kompas, perisai, jalan setapak, bintang, dan ranting oak. Tidak meniru lambang game mana pun. |
| `launcher/ui/textures/bg_sky.png` | Sama seperti di atas, lalu di-crop 16:9 dan diperkecil dua tahap ke 1280×720 | Pemandangan perbukitan, kastil, desa jerami, jalan setapak — fantasi klasik, bukan sci-fi. |
| `launcher/ui/textures/logo_wordmark.png` | Dirender dari font Pixelify Sans SemiBold dengan tracking lebar oleh `tools/gen_backdrop.py` | Bukan hasil ketik runtime, jadi bentuknya selalu sama. |
| `launcher/ui/textures/splash_boot.png` | Komposisi crest + wash hangat oleh `tools/gen_backdrop.py` | Dipakai sebagai boot splash. |
| `launcher/icon/icon.png`, `icon_bg.png` | Turunan crest untuk Android adaptive icon (foreground + background plate) | Safe zone ikon adaptif dijaga di 75% area tengah. |
| Panel, tombol, progress bar, ikon 24×24, divider, sudut ornamen, partikel | Digambar per piksel oleh `tools/gen_ui_kit.py` (palet tetap, outline 1px, hard edge, tanpa anti-alias) | Skrip = sumber kebenaran; PNG di-commit supaya build tidak butuh Python. |
| Latar vignette, scrim, glow, mote | `tools/gen_ui_kit.py` / `tools/gen_backdrop.py` | Semua bitmap PNG, filter Nearest saat runtime. |
| Dunia Fase 2: `tree_pine`, `tree_oak`, `cottage`, `bush`, `rock`, `grass_tile`, `path_tile` | Gambar orisinal dibuat khusus untuk proyek ini dengan model gambar AI (24 Okt 2026), sumber di `assets_src/world/`, lalu diolah `tools/process_world_assets.py`: chroma-key magenta, crop, downscale LANCZOS, kuantisasi palet 22–32 warna, alpha keras, dan edge-blend agar tile mulus | Satu gaya dan satu palet hangat untuk semua properti. Ukuran akhir: pinus 192×320, oak 320×240, cottage 352×264, semak 112×88, batu 144×96, tile 256×256. Tidak meniru aset game mana pun. |

Semua gambar diproses menjadi **bitmap PNG sungguhan** sebelum masuk game.
Tidak ada sprite/UI yang digambar lewat kode saat runtime (`draw_rect`,
polygon, gradient prosedural) — kode hanya memuat PNG dan menempatkannya.

## Musuh Complex Corrupted

`game/game/enemies/ComplexCorrupted.glb` dibuat oleh `tools/build_complex_corrupted.py` dari paket
yang diberikan pemilik proyek. Paket itu tidak memuat berkas lisensi, jadi tidak ada lisensi
terbuka yang diklaim. Rincian: `game/game/enemies/CREDITS.txt`.

## Musuh air (WaterMonster)

`game/game/enemies/WaterMonster.glb` dibuat oleh `tools/build_water_monster.py` dari
`musuh-phantasm-ringan.zip` yang diberikan pemilik proyek, begitu juga dua suara
`game/game/audio/monsters/necalevia/necalevia-*.ogg`. Paket itu tidak memuat berkas lisensi, jadi
tidak ada lisensi terbuka yang diklaim. Suara `air_*.ogg` dibuat dari nol oleh
`tools/build_water_sounds.py`; semua gerak dan efek airnya ditulis untuk proyek ini.

## Kode & tooling

| Berkas | Lisensi |
| --- | --- |
| Seluruh skrip GDScript, skrip Python di `tools/`, dan workflow CI | milik proyek ini |

Aset pihak ketiga lain: tidak ada. Jika nanti memakai pack karakter dari
itch.io/OpenGameArt, tambahkan barisnya di sini **sebelum** dipakai, lengkap
dengan nama pack, penulis, lisensi, dan URL.

## Pohon 3D — Stylized Nature MegaKit

Model `CommonTree_1`, `CommonTree_2`, `Pine_1`, dan `Pine_2` beserta
teksturnya, serta model `Rock_Medium_1–3`, `Grass_Common_Short`,
`Grass_Common_Tall`, `Bush_Common` dan tekstur batu tebing berasal dari
**Stylized Nature MegaKit (Standard)** karya
[Quaternius](https://quaternius.com), paket yang diberikan pemilik proyek.
Lisensi yang disertakan dalam arsip adalah **CC0 1.0**; salinannya disimpan di
`game/game/world/models/LICENSE_Quaternius.txt`. Model glTF dikemas ulang
menjadi GLB mandiri dan tekstur diturunkan maksimal 512×512 untuk mengurangi
ukuran paket. Aset aslinya tidak otomatis mencakup lisensi aset lain.

`game/game/world/models/nature.glb` (pohon, semak, bunga, batu, rumput) disusun
ulang dari paket yang sama dengan batang lebih ringan dan tekstur kecil.
`game/game/world/models/house.glb` dirakit dari potongan dinding, jendela, pintu,
dan atap **Medieval Village MegaKit (Standard)** karya
[Quaternius](https://quaternius.com), juga CC0 1.0 menurut arsipnya. Keduanya
dibuat oleh `tools/build_world_art.py`.

## Rumput

`game/game/world/toon_grass.gdshader` mengikuti bentuk bilah, angin, warna, dan
cahaya bertingkat dari **Toon Grass (Free)** karya Francisco Cidade
(https://fcidade.itch.io/toon-grass-godot-shader-free), CC0 1.0. Penempatan
bilahnya (`Grass.gd`) ditulis untuk proyek ini supaya ringan di HP. Versi Pro
yang berbayar tidak dipakai.

## Karakter dan animasi

`game/game/characters/traveller.glb` berasal dari **Universal Animation Library 2 (Standard)** karya Quaternius, CC0 1.0. Menggunakan `Unreal-Godot/UAL2_Standard.glb` (tanpa root motion) dari arsip yang diberikan pengguna. Lisensi disertakan sebagai `game/game/characters/LICENSE.txt`.

Paket kedua yang diberikan pengguna, **Universal Animation Library (Standard)**, juga karya Quaternius dan berlisensi CC0 1.0. Klip non-root-motion digabungkan ke mannequin yang sama: 85 klip unik dari kedua paket. `Walk_Loop`, `Jog_Fwd_Loop`, `Jump_*`, dan `Spell_Simple_Shoot` dipakai untuk kontrol saat ini.

## Base karakter

Model `male.glb` dan `female.glb` dari **Universal Base Characters (Standard)** karya Quaternius, diberikan pengguna, CC0 1.0. Lisensi: `game/game/characters/skins/LICENSE.txt`. Model dibundel sebagai GLB mandiri; animasi UAL dipetakan berdasarkan nama dan rest pose tulang.

## Efek fireball (2026)

- `game/game/characters/vfx/fire_flipbook.png`: diadaptasi (ukuran 1024 ke 512,
  susunan 8×8 dipertahankan) dari `fire_01_8x8.tga` dalam [Brackeys VFX Bundle
  / VFX in Godot](https://github.com/Brackeys/vfx-in-godot), CC0 1.0. Brackeys
  mengkredit flipbook kepada Thomas Iché; paket juga memuat karya Kenney,
  Picster dan CodeManu. Tidak memasang plugin eksternal.

- Shader `game/game/characters/vfx/pyrolux/puff.gdshader` dan
  `common.gdshaderinc` berasal dari **PYROLUX Lite** karya gennai,
  [godot-4-free-vfx](https://github.com/kai777123/godot-4-free-vfx/tree/main/fire),
  MIT License, copyright 2026 gennai. Path include diubah untuk PCK game;
  lisensi lengkap ada di `game/game/characters/vfx/pyrolux/LICENSE.txt`.
  `FirePlume.gd` adalah adapter ringkas untuk shader tersebut.

## Peliharaan naga

`game/game/characters/pets/dragon.glb` adalah model dan animasi Dragon dari
[Animated Monsters oleh Quaternius](https://quaternius.com/packs/animatedmonster.html),
CC0 1.0. GLB diperoleh dari [dragon-skies](https://github.com/prophane/dragon-skies/blob/main/assets/dragon.glb);
salinan lisensi paket ada di `game/game/characters/pets/LICENSE_Quaternius.txt`.
Model dan animasi `Dragon_Flying` / `Dragon_Attack` merupakan aset asli, bukan
model atau animasi naga buatan proyek ini.

### Binbun3D Elemental Magic FX
Projectile scene and shaders from the free Elemental Magic FX pack supplied by
the user, by Binbun3D, CC0 1.0 (license in `vfx/binbun/LICENSE.txt`). The
scene was adapted to the game's projectile, scaled, and limited to 16 sparks.

## Effekseer

- EffekseerForGodot4 1.80.7 oleh Effekseer Project, MIT: https://github.com/effekseer/EffekseerForGodot4
- Efek MagicCold, MagicThunder dan MagicWater karya kontributor sampel Effekseer, CC0; lisensi terlampir di `game/game/characters/vfx/effekseer/LICENSE.txt`.

## Ikon antarmuka

- Lucide Icons and Contributors, lisensi ISC, `swords`, `arrow-up`, `sparkles`, dan `flame` (dirasterisasi dari SVG): https://github.com/lucide-icons/lucide. Lisensi lengkap: `game/game/characters/ui/LICENSE-Lucide.txt`.

### Spear throw whoosh
`game/audio/sfx/spear_whoosh.wav` is adapted from “whoosh-fast-hard” by
[levyxdev/sfx](https://github.com/levyxdev/sfx/blob/main/sounds/whooshes/whoosh-fast-hard.wav),
originally SFX Kit by Wyzowl, distributed under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
Converted from 48 kHz stereo 24-bit to 22.05 kHz mono 16-bit PCM for the game's raw audio loader.
- DejaVu Sans dan DejaVu Sans Bold (subset ASCII) untuk HUD: https://dejavu-fonts.github.io. Lisensi: `game/game/characters/ui/LICENSE-DejaVu.txt`.

### Suara tempur Zhao
`game/audio/zhao/*.ogg`: 88 berkas dari `zhao-suara-tempur.zip` yang diberikan pemilik proyek, tidak diubah.
Paket tidak memuat lisensi; lihat `game/game/audio/zhao/CREDITS.txt`.

## Zhao, sounds added in 0.5.69

yanagi_ayunan_rush, suara-ulti-zao-akhir-serangan, suara-ulti-zao-sayatan-sebelum-dentuman,
parry_aid_heavy_sword_hit_1 and ../ambience/*.ogg: supplied by the project owner as
suara-fight-lengkap.zip, unmodified. The same remark about the licence applies.

## Station on the north beach (0.5.71)

`game/world/station/station.glb`, made by `tools/build_station.py` from the package
`stasiun-anime-siap-kirim.zip` supplied by the project owner:
- station: "anime train station platform" without its built-in track. The package
  names no author and holds no licence.
- track: `railroad-straight` by Kenney (www.kenney.nl), CC0 1.0, bent along the
  line, colours toned to the island.
- fence, steps, piles, buffer stop: made for this game.

## Train and far island (0.5.72)

- Mountain, `game/world/railway/mountain.glb`: "Twin Peaks" by vinish.dev
  (https://vinish.dev/free-3d-models/), CC BY 4.0. Changed: rescaled, turned, base disc
  removed, pictures made smaller, grass coloured to the island.
- Train, `game/world/railway/train.glb`: locomotive, tender and passenger wagon by
  Quaternius (https://quaternius.com), CC0 1.0; recoloured, with doors and an interior
  made for this game. Track: `railroad-straight` by Kenney (www.kenney.nl), CC0 1.0.
- Sounds, `game/world/railway/sound/`, all CC0 1.0, from public previews, trimmed by the
  project owner: rails = "R17-32-Inside A Train" by craigsmith (Freesound #480815);
  wind = "Ambiance_Wind_Trees_Strong_Loop_Stereo" by Nox_Sound (#544853);
  brakes = "02_train_braking" by 15GPanskaHladikova_Danuse (#461091);
  whistle = "steam-train-whistle" by gadzooks (via train-horn.com);
  bell = "Level Crossing Warning" by Joseph Sardin, BigSoundBank (via train-horn.com);
  door_open = "Slidingdoor open 3 times" (#234303) and door_close = "Pneumatic Train Door"
  (#275443) by Sandermotions.
