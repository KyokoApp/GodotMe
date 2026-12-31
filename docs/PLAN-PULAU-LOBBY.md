# Plan: Pulau Lobby (Pulau Awal Baru) — boot island

Status: **PLANNING — belum ada kode yang diubah.**
Keputusan pemilik (2026-12-30):

- Pulau lobby = **pulau terpisah** dan jadi **tempat boot**.
- **Pulau kedua dihapus.**
- Map utama yang sekarang **dibiarkan / diabaikan dulu** (tidak di-edit, tidak dihapus dari repo).
- **Tidak ada akses ke pulau lain di lobby.** Akses pintu keluar dipasang belakangan, setelah lobby jadi.
- Aset: pakai apa adanya dari Drive, jangan bikin pengganti sendiri.
- Gaya warna, tema, tanah, material: sama seperti pulau utama.

Acuan denah: gambar top-down bulat berlabel `Perumahan` (kiri-atas), `Player` (tengah,
lingkaran kecil = titik spawn), `Menara teleport` (tengah, kotak), `Pasar` (kanan-bawah),
`Tebing` (kanan), legenda `Rumah` + `Player`.

---

## 1. Arsitektur scene

Scene baru, self-contained, tidak menempel ke `Diorama.gd`.

| Item | Path | Isi |
|---|---|---|
| Scene root pulau lobby | `game/game/world/LobbyIsland.tscn` | satu Node3D, tidak ada dependency ke Diorama |
| Script pulau | `game/game/world/LobbyIsland.gd` | terrain dari mask, tebing, jalan, rumah, pasar, menara, respawn |
| Data plan | `game/game/world/lobby.json` | schema sama seperti `island.json` (0.2 m/px, `world`, `beach`, `zones`, `props`) |
| Mask zona | `game/game/world/lobby/ground.png` | R/G/B seperti `station/ground.png` (tanah / jalan / pasir-air) |
| Model | `game/game/world/lobbymodels/*.glb` | hasil konversi GLB single-file + lisensi |
| Boot wiring | `game/game/Main.gd` | `DIORAMA` → `LOBBY` sebagai scene awal |

`Main.gd` sekarang: `const DIORAMA := "res://game/world/Diorama.tscn"` dan
`request_teleport(dest_id, world_pos, label, icon_key)`.
Rencana: tambah `const LOBBY := "res://game/world/LobbyIsland.tscn"` + flag
`const LOBBY_EXIT_OPEN := false`. Boot selalu masuk `LOBBY`. `Diorama.tscn` tetap ada di
repo, tidak di-load; nanti tinggal dibalik flag-nya saja. Gerbang/teleport di lobby **tidak
ada** selama flag false — menara tampil sebagai landmark, bukan pintu.

Konvensi yang dipertahankan dari pulau utama (biar "temanya sama"):

- `SEA_LEVEL = -0.5`, `CELL = 1.5`, `SPAWN_OFFSET = Vector3(0, 0.05, 2.4)` (tepat selatan titik tengah).
- `SUN_ANGLE`, warna laut, dan shader tanah/rumput **reuse file shader yang sudah ada**
  (`island_ground.gdshader`, `toon_grass.gdshader`), bukan shader baru.
- Tidak ada setting khusus mobile di scene ini (aturan lama: default mobile hanya lewat
  `OS.has_feature("mobile")` di `GameSettings`).

## 2. Geometri pulau (radius dalam meter, pusat = menara)

| Radius | Bentuk | Fungsi |
|---|---|---|
| 0–14 | plaza batu oktagonal | alas menara + titik respawn (selatan menara) |
| 14–78 | plateau dalam, y ≈ +1.2 | perumahan (barat/utara), pasar (tenggara), jalan & gang |
| 78–90 | lereng turun, rumput → tanah | buffer, pohon & batu pemisah |
| 90–110 | **cincin tebing** 6–9 m | "Tebing" di denah; dinding pembatas, tidak bisa jatuh ke laut |
| 110–118 | karang/pantai sempit | tepi laut, hanya untuk estetik |
| > 118 | laut | laut mati, tidak ada pulau lain terlihat |

## 3. Isi per zona

**Menara teleport (tengah).** Pakai model menara/wall-tower dari MegaKit apa adanya, 1 unit,
di atas plaza. Respawn = `place("tower") + SPAWN_OFFSET`. Boot spawn dan mati-respawn dua-dua
nyasar ke titik ini.

**Perumahan (barat–utara).** MegaKit `Medieval Village MegaKit[Standard].zip` (161 MB di Drive).
Kebijakan kurasi agar tidak monoton dan tidak "slop":

- Ambil 14–18 varian rumah **domestik** saja; **tolak** nama ber-`castle` / `cathedral` /
  `keep` / `palace` (bukan istana, sesuai request).
- Campur: ±40% dua lantai, ±30% rumah memanjang (barn/long house/workshop), sisanya satu lantai.
- Aturan penempatan: menghadap jalan (rotation mengikuti tangen jalan), jarak antar-plot ≥ 6 m,
  varian sama tidak boleh dalam radius 25 m, jitter skala 0.92–1.06, rotasi ±8°, beberapa lot
  sengaja kosong (kebun/sumur/tumpukan kayu) supaya ada udara.
- Jalanan: 1 ring road dalam + 1 ring road luar + 4 gang radial → rumah menempel ke gang,
  bukan dempet-dempet.

**Pasar (kanan-bawah / tenggara).** 6–8 lapak: stall kayu + kanopi + peti dari MegaKit
(kalau tidak ada stall, pakai props kit yang sudah ada di repo), di atas alas papan.
Buah low-poly: pack Drive `1hR8uLjvC_AJlxMQH-WEfZpsSCj6c0aTL`, ditaruh di atas counter,
1–3 varian per lapak, bukan tumpukan acak.

**Tebing (kanan/timur).** Cincin tebing hasil heightfield dari mask (sama seperti
`build_far_island.py` bikin `ground.png`), plus rock mesh dari kit di bibir tebing. Ada 1 anak
tangga/lereng landai dari plateau ke bibir tebing sebagai titik lihat laut.

**Dekor.** Pohon/semak/batu: reuse `models/nature.glb`, `models/trees*`, `models/rocks`
(gaya pulau utama). Furniture tambahan kalau perlu dari `kitmodels/shop_*.glb` (pack
perabotan yang sudah di-repo, 171 file).

## 4. Budget ukuran (penting buat update diferensial)

Zip MegaKit = **161.003.471 B** mentah. Yang masuk repo **bukan** zip-nya, hanya GLB yang
dipakai, dikonversi single-file dengan tekstur embedded (resep `tools/convert_furniture.py`).

| Tahap | Estimasi tambah |
|---|---|
| Subset rumah + stall + properti (≈20–28 GLB) | 8–15 MB |
| Buah low-poly (1 GLB atlas / beberapa file kecil) | 1–3 MB |
| Kode + mask + json | < 0.5 MB |
| **Total patch baru** | **±10–18 MB** |

Pack baru `lobby` didaftarkan di `release/base_packs.json` dan routing file di
`launcher/tests/FixtureBuilder.gd` (dekat blok `game/world/kitmodels/` → `kitmodels`),
sehingga patch-nya sendiri: update hanya men-download `patch_lobby_*.pck`, pck lain
digest-nya identik → tidak di-download ulang. Release **0.5.133** diferensial di atas
`demo-v0.5.132`, delta diukur dari `assets[].digest`/`size` via API dan ditulis ke
`UPDATE_SIZE.txt`.

## 5. Urutan kerja

1. Inspeksi isi Drive (listing zip MegaKit + fruit pack), **tanpa** ekstrak penuh.
2. Kurasi daftar file yang dipakai (decision: subset vs full kit).
3. Konversi → `game/game/world/lobbymodels/` + `LICENSE-medieval-village-megakit.txt`.
4. `tools/build_lobby_island.py` → `lobby.json` + `lobby/ground.png`.
5. `LobbyIsland.gd` + `.tscn`: terrain, tebing, jalan, plot, rumah, pasar, menara, respawn.
6. `Main.gd`: boot ke lobby, `LOBBY_EXIT_OPEN = false`, nol akses pulau lain.
7. Test: `launcher/tests/LobbySmoke.gd` (pulau ada, respawn = menara, 0 destination),
   `game/tests/hud_review.gd` disesuaikan, parse check semua script.
8. CI screenshot + analisis pixel (bukti visually, karena pemilik cuma lihat teks/APK).
9. Rilis diferensial 0.5.133 + `UPDATE_SIZE.txt` → **berhenti, tunggu verdict dari HP.**

## 6. Status bangunan (2026-12-31)

Semua butir di atas sudah ada di repo dan sudah pernah dijalankan:

| Bagian | File | Hasil terukur |
| --- | --- | --- |
| Pulau | `tools/build_lobby_island.py` | 2717 potongan, 69 modul, 21 plot, 20 rumah, 85 padat, 181 props; `lobby.json` 240 KB, `ground.png` 750×750 |
| Runtime | `game/game/world/LobbyIsland.gd` + `.tscn` | MultiMesh per modul, tabrakan plot+batang, lampu menara, titik respawn di kaki menara, Lavender satu-satunya NPC |
| Boot | `game/game/Main.gd` | `LOBBY` didahulukan; `--world=diorama` tetap membuka pulau lama untuk review/test |
| Pack | `launcher/tests/FixtureBuilder.gd` | `LobbyIsland.*`, `lobby/*`, `fruitmodels/*` masuk pack `world` → update hanya mengirim `patch_world_*` |
| Bukti | `launcher/tests/LobbySmoke.gd`, `tools/lobby_pixels.py`, `.github/workflows/ci.yml`, `.github/workflows/world-check.yml` | 5 view lobby ditembak CI (`docs/screenshots/09_lobby_*.png`) dan diukur pixelnya |

Ukuran muatan baru ±660 KB (plan + mask + 18 GLB buah); modul kit sudah dikirim
sejak rilis `kitmodels` sehingga tidak ikut ter-download lagi.

### Tebing dibuktikan, bukan dikira-kira

Dua gerbang menjaga bentuk tebing (tinggi bibir 8,6 m, muka tebing 107,4→111,6 m,
laut sesudahnya) supaya tidak bisa diam-diam hilang lagi:

1. **Di engine** (`launcher/tests/LobbySmoke.gd`): tinggi tanah disampel pada empat
   arah mata angin di r = 10/60/105/112/126 m — datar di bawah, bibir di 8,6 m,
   muka tebing turun, laut di luarnya — plus `keep_inside` tidak membiarkan Zhao
   lewat bibir, plus sinar fisik: padat di bawah plaza dan pasar, tidak ada pijakan
   di atas laut (r = 134 m).
2. **Di pixel** (`tools/lobby_pixels.py`): view `cliff` ditembak dari laut
   (6,0 · 8,5 · 170 → lihat 2,0 · 3,0 · 104, fov 70) dan wajib menunjukkan pita
   laut di kaki tebing (`sea ≥ 0.35`), pita gelap muka tebing di antara puncak
   terang dan pantai terang (`band 0.32..0.86`), dan tetap punya detail tanah
   (`edge_land ≥ 0.30`). Hasil terkini: `sea 0.78/0.59`, `edge 0.37/0.39`,
   `colours 10348`, `lum 0.593` (pulau utama 0.505) → `LOBBY_PIXELS_OK views=5`.

### Rilis 0.5.133 (Latest, diferensial di atas 0.5.132)

Dipublikalkan 2026-12-31 05:51 UTC dari `release-demo.yml`; gerbang `LobbySmoke`
menjalan paket yang benar-benar dikirim (`LOBBY_SMOKE_OK pieces=2717 modules=69
plots=21 fruit=49 tall=10 market=238`, log di `review-output/release-smoke/lobby-smoke.log`).

| Berkas yang benar-benar berubah dari 0.5.132 | Ukuran |
| --- | --- |
| `patch_world_art_100.pck` (plan + mask + buah) | 11.670.704 B |
| `code_100.pck` (skrip Main, LobbyIsland, simpan) | 1.386.708 B |
| **Update yang diunduh HP** | **±13,1 MB** |

Pasang penuh semua pack 195,2 MB; APK 31,5 MB disertakan.

## 7. Yang masih menunggu keputusan pemilik

Keputusan pemilik yang sudah diterima (tidak ditanya lagi):

1. Menara: **landmark + titik respawn** saja (boot, mati, tidur). Panel teleport
   dan jalan keluar dari pulau dibuat setelah lobby disetujui.
2. Aset: **pakai aset milik sendiri apa adanya** — `world/kitmodels` (Medieval
   Village) + `world/fruitmodels` (pack buah) + `world/shophouse`; tidak ada
   aset buatan sendiri sebagai pengganti. Update besar tidak masalah.
3. NPC: **hanya Lavender**, berdiri di pasar.
4. Pulau kedua: **dihapus dari permainan** — tidak ada rel, stasiun, feri, atau
   akses ke pulau lain selama di lobby (peta lama tetap utuh di repo).
5. Pulau utama: dibiarkan; hanya tidak bisa dicapai dari lobby.

Yang masih menunggu: **verdict dari HP** setelah rilis diferensial 0.5.133.
