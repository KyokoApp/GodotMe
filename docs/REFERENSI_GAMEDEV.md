# Referensi pengembangan game — Re - Traveller

Catatan belajar untuk pekerjaan berikutnya, bukan daftar fitur yang sudah ada atau
hasil pengujian. Diperiksa 20 Desember 2026. Proyek ini memakai Godot 4.7.2,
`gl_compatibility`, GDScript dan paket di bawah `res://game/`; ikuti juga
[DESIGN_NOTES](DESIGN_NOTES.md) dan [GAME_CONTRACT](GAME_CONTRACT.md).

## Skill pengembangan yang dipelajari

Referensi: [awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/4a1a306d4edd3b7668012d3f5a2849246ed5be10), lisensi Apache-2.0. Dokumen skill adalah referensi, **tidak dipasang atau disalin** ke proyek. Beberapa menargetkan Godot 4.8, sehingga API dan contoh harus dicek ulang untuk 4.7.2 dan renderer proyek sebelum digunakan.

| Kebutuhan | Skill referensi | Penerapan yang direncanakan |
| --- | --- | --- |
| Efek dan material | [godot-shaders](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/4a1a306d4edd3b7668012d3f5a2849246ed5be10/skills/godot/godot-shaders), [shader-programming](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/4a1a306d4edd3b7668012d3f5a2849246ed5be10/skills/disciplines/shader-programming) | Pilih shader 2D/3D sesuai node, sediakan parameter, uji kompilasi dan tampilan di Compatibility. Pertahankan palet hangat, bentuk piksel, dan keterbacaan. |
| Feedback skill tempur | [game-feel](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/4a1a306d4edd3b7668012d3f5a2849246ed5be10/skills/disciplines/game-feel) | Rancang antisipasi, aksi dan dampak yang terbaca; selaraskan animasi, suara, partikel, dan respons musuh. Batasi efek layar agar tidak mengganggu kontrol. |
| SFX dan musik | [godot-audio](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/4a1a306d4edd3b7668012d3f5a2849246ed5be10/skills/godot/godot-audio), [audio-design](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/4a1a306d4edd3b7668012d3f5a2849246ed5be10/skills/disciplines/audio-design) | Pisahkan kategori musik, SFX, ambience dan UI; gunakan suara spasial bila sesuai, variasikan bunyi berulang, batasi suara bersamaan, serta uji volume dan clipping pada perangkat. |
| Dunia dan terrain | [godot-3d-essentials](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/4a1a306d4edd3b7668012d3f5a2849246ed5be10/skills/godot/godot-3d-essentials), [level-design](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/4a1a306d4edd3b7668012d3f5a2849246ed5be10/skills/disciplines/level-design), [procedural-gen](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/4a1a306d4edd3b7668012d3f5a2849246ed5be10/skills/disciplines/procedural-gen) | Mulai dari jalur dan landmark yang mudah dibaca, lalu tambah variasi medan dan vegetasi. Untuk penempatan prosedural, gunakan seed yang dapat diulang dan pisahkan dekorasi dari layout gameplay. Jangan menganggap panduan TileMap 2D langsung berlaku untuk diorama 3D. |
| Performa | [performance-optimization](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/4a1a306d4edd3b7668012d3f5a2849246ed5be10/skills/disciplines/performance-optimization) | Tetapkan target, ukur frame time pada build dan perangkat target, identifikasi bottleneck CPU/GPU, lalu ukur lagi setelah perubahan. Pantau biaya partikel transparan, bayangan, dan shader layar penuh. |

## Contoh shader dan VFX eksternal

- [godot-shaders-showcase](https://github.com/UriiTogni/godot-shaders-showcase/tree/2637fd375029e73950530c157d367ea7cdbc9a1e): contoh hit flash, dissolve dan gerak tanaman; README menyatakan Godot 4.7, Compatibility, dan lisensi MIT. Contoh ini dapat menjadi inspirasi, tetapi penggunaan di dunia billboard 3D dan performanya masih perlu diuji.
- [GODOT-VFX-LIBRARY](https://github.com/haowg/GODOT-VFX-LIBRARY): referensi efek serangan, mantra, dampak, dan lingkungan; README menyatakan MIT dan Godot 4.5+. Berorientasi 2D, jadi tidak boleh diasumsikan langsung cocok untuk dunia HD-2D atau Android.

Tidak ada kode, shader, aset, atau plugin eksternal yang diintegrasikan melalui
catatan ini. Jika nanti ada yang dipakai, periksa lisensi setiap berkas dan
ketergantungannya, sertakan atribusi yang diwajibkan di `docs/CREDITS.md`, dan
pastikan tidak melanggar kontrak paket atau memerlukan GDExtension/native plugin.
Tes shader dan audio di build launcher/PCK serta di Android sungguhan; pemeriksaan
headless saja tidak membuktikan kualitas visual, suara, atau performa.

### Riset efek sihir (SFX/VFX)

- [fx-craft — twglhk/gamedev-agent-skills](https://github.com/twglhk/gamedev-agent-skills/tree/main/skills/fx-craft) (MIT): pelajari ritme antisipasi → pelepasan → mereda, bentuk terbaca dari kamera permainan, serta biaya efek/overdraw pada perangkat. Diadaptasi untuk efek sihir prototipe kecil; tidak menyalin kodenya.
- [audio-design — awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/main/skills/disciplines/audio-design) dan [godot-audio](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/main/skills/godot/godot-audio) (Apache-2.0): pertimbangkan pemisahan bus SFX, headroom, dan sinkronisasi bunyi dengan pelepasan; tes playback tidak menggantikan mendengar di perangkat. Belum ada SFX final pada sihir ini.
- [KayKit Adventurers 1.0](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0): Mage.glb CC0 berisi tongkat, jubah, dan klip `Spellcast_Shoot`. Lisensi disertakan bersama model.

### Referensi SFX/VFX yang dikirim pengguna

- [maneki-vfx](https://github.com/francosae/maneki-vfx) (MIT): rencanakan beat, siluet utama, warna dan jarak kamera; tinjau beberapa frame sebelum menyebut efek selesai.
- [effekseer-vfx-skill](https://github.com/kanaworksai-hue/effekseer-vfx-skill) (MIT): iterasi blockout → render → evaluasi timing, lapisan, bentuk dan tail. Pipeline build yang didokumentasikan memerlukan macOS/Windows dan plugin; tidak dipasang ke launcher Android.
- [scenario-godot-vfx](https://github.com/scenario-labs/skills/tree/main/skills/game-engines/godot/scenario-godot-vfx) (MIT): bedakan inti proyektil, jejak dan pelepasan; batasi overdraw, jangan menyamakan partikel dengan deteksi tabrakan. Beberapa sarannya bertumpu pada alat/versi tertentu, jadi perlu diuji dalam proyek ini.
- [godot-shaders-vfx](https://github.com/EL4CTEO/godot-skills/tree/main/skills/godot-shaders-vfx) (MIT; menargetkan 4.8) dan [godot-shaders-basics](https://github.com/thedivergentai/Game-Dev-Agentic-Skills/tree/main/skills/godot-shaders-basics) (LGPL-3.0): perhatikan jenis renderer dan biaya transparansi; jangan mengasumsikan fitur Forward+ tersedia di Compatibility 4.7.2.
- [game-sfx](https://github.com/GhazaGG/Game-Sound-Effect-for-Claude) dan [procedural-sfx](https://github.com/bianbianzhu/procedural-sfx) (MIT): rancang suara berlapis dengan envelope bebas klik dan headroom, selaraskan event, ukur lalu dengarkan. Efek percobaan dibuat secara mandiri dengan `tools/generate_magic_sfx.py`; belum dituning berdasarkan pendengaran pengguna.
- [Anime Slash & Impact VFX Kit](https://burnt-fish.itch.io/anime-slash-impact-vfx-kit) adalah paket berbayar dengan sampel Lite; [Sword Slash Shader](https://godotshaders.com/shader/sword-slash-arc/) berlisensi MIT. Keduanya referensi visual untuk serangan pedang dan **tidak disalin atau digunakan** pada proyektil sihir ini.

Implementasi awal: antisipasi lingkaran dan suara naik 0,25 dtk, pelepasan pada
sekitar 0,26 dtk dengan kilat partikel geometris kecil, jejak, inti dan suara
release; efek mereda tanpa menampilkan dampak palsu. Tidak ada damage atau collision.
Efek menggunakan geometri ringan dan audio lokal, bukan plugin atau aset pihak ketiga;
tetap perlu pengujian frame rate dan pendengaran pada Android nyata.

### Tahap 1: transisi animasi

Paket UAL non-root-motion tidak memiliki klip stop. Kecepatan karakter maksimum
tetap 4,8 m/dtk; deselerasi 24 m/dtk² memberi sekitar 0,20 detik dari kecepatan
penuh ke berhenti. Sampel transform tulang pada GLB sumber menunjukkan kecepatan
kaki ketika paling dekat tanah kira-kira 5,9 m/dtk untuk `Jog_Fwd_Loop` dan
0,98 m/dtk untuk `Walk_Loop` pada playback 1×. Playback disesuaikan dengan laju
horizontal; ini pendekatan, bukan jaminan foot-lock, terutama saat blending,
berbelok, pada skin dengan proporsi berbeda, atau input analog rendah. Idle
memakai `Idle_Loop` yang sudah memiliki gerak badan. Blend 0,12 detik dimulai
sebelum klip sihir non-looping berakhir, tanpa mengubah waktu peluncuran.

### Revisi fireball Tahap 1

Paket UAL tidak memiliki klip bernama Fireball. `OverhandThrow` dipakai sebagai
lemparan fireball (1,33 detik) karena gerakan tangannya lebih jelas; bola dilepas
sekitar 0,38 detik dan bersumber dari tulang tangan kanan. Lingkaran di kaki
dihapus. Proyektil bergerak dalam physics tick dengan kecepatan awal 18 m/dtk,
gravitasi 2,8 m/dtk² dan umur maksimal 2 detik. Ray sweep per tick mendeteksi
benturan badan atau area dan mengecualikan pemain. Angka ini adalah parameter
prototipe untuk ditinjau, bukan simulasi fisika api atau balancing final.

Collider yang mengimplementasikan `receive_fireball_hit(damage, source, point,
direction)` mendapat satu callback per proyektil; damage contoh 10. Tidak ada
musuh atau sistem HP di dunia saat ini, sehingga belum ada damage gameplay pada
musuh, impact VFX, hit-stop, atau sistem combat lengkap.

### Revisi kobaran dan benturan fireball

Sesuai umpan balik, visual fireball memakai tiga siluet api beranimasi dan
bara CPU ringan. Benturan tanah yang benar-benar terdeteksi physics memicu
kilatan, percikan, debu, shockwave pendek di **titik bentur**, SFX sementara dan
getaran kamera kecil jika dekat. Tidak ada ring di kaki saat cast. Kecepatan
awal sekarang 12 m/dtk dan gravitasi 9,8 m/dtk² (sebelumnya 18 dan 2,8) agar
lintasan lebih cepat jatuh dan benturan lebih mudah terlihat. Api adalah efek
bergaya, bukan simulasi fluida/fisika api. Belum diuji performa atau audio di
perangkat Android nyata; masih perlu penilaian visual bergerak dan pendengaran.

### Arah jejak fireball

Referensi [80 Level: Designing and Animating a Fireball VFX](https://80.lv/articles/how-to-design-and-animate-a-fireball-vfx-in-unreal-engine-5)
menjelaskan inti proyektil, emisi api serta partikel yang bergerak ke belakang.
Referensi [Constructing VFX Worthy of League of Legends](https://80.lv/articles/constructing-vfx-worthy-of-league-of-legends)
menekankan inti, jejak yang menjelaskan arah, dan efek benturan yang terpisah.
Pada implementasi ini titik api disimpan pada posisi dunia yang baru dilewati
proyektil; bara boleh naik sedikit, tetapi ekor secara keseluruhan mengikuti
lintasan sebelumnya. Jika kamera tepat di belakang proyektil, perspektif tetap
membuat ekor tampak pendek. Flipbook api Brackeys/Thomas Iché berlisensi CC0, sumber di `CREDITS.md`.
[Kenney Sci-fi Sounds](https://kenney.nl/assets/sci-fi-sounds) juga CC0 dan
merupakan kandidat audio, belum diuji dengar atau diintegrasikan. Tidak ada
plugin yang dipasang.

### Animasi sihir tangan ke depan

`Spell_Simple_Enter` dari UAL menggantikan `OverhandThrow`: tangan kiri
terangkat dan menjulur ke depan. Klip berdurasi sekitar 0,53 detik, fireball
dilepas pada 0,40 detik dari tulang `hand_l`, dan blend keluar 0,12 detik.
Saat bergerak, animasi sihir diterapkan ke tubuh atas sementara kaki mengikuti
klip jalan atau lari; ini pendekatan blend, bukan animasi combo khusus.

### Riset ulang kobaran dan hentakan

- [PYROLUX Lite](https://github.com/kai777123/godot-4-free-vfx/tree/main/fire)
  menyediakan shader api dan ledakan 3D berbasis noise, lisensi MIT, dinyatakan
  mendukung renderer Compatibility. Shader puff dan helper digunakan dengan
  adapter proyek; bukan seluruh addon. Efek benturan dibuat tanpa shockwave ring.
- [KanaWorks SAKUGA VFX](https://github.com/kanaworksai-hue/kanaworks-sakuga-vfx)
  menawarkan sprite anime api, tetapi lisensi asetnya bersyarat (termasuk batas
  pendapatan dan kredit); hanya referensi, tidak diintegrasikan.
- Prototipe memakai 12 quad untuk api terbang dan 18 untuk benturan; ini belum
  merupakan pengukuran performa pada Android. Efek trail shader mengikuti
  kecepatan saat ini, bukan menyimpan persis seluruh lintasan melengkung.

### Gerak sambil menembak

Arah pinggul, tulang belakang, dan kaki mengikuti animasi gerak. Saat bergerak,
hanya bahu dan lengan dilapis animasi sihir; tidak ada puntiran pinggang
prosedural. Tembakan mengikuti arah hadap karakter, bukan arah kamera. Saat
berdiri diam tembakan tetap mengarah ke depan kamera. Ini kompromi sementara
untuk menghindari putaran tidak wajar, bukan sistem strafing/aim-offset lengkap.

### Peliharaan naga menembak

Sumber model: [Animated Monsters, Quaternius](https://quaternius.com/packs/animatedmonster.html)
CC0; GLB dari [dragon-skies](https://github.com/prophane/dragon-skies) mengandung
klip `Dragon_Flying` dan `Dragon_Attack`, serta tulang `Nose`. Naga kecil terbang
mengikuti pemain, menghadap arah kamera saat menembak, dan proyektil dimulai dari
hidungnya. Saat naga menyerang, animasi pemain tetap idle atau locomotion; tidak
ada animasi tangan atau puntiran pinggang untuk menembak. Proyektil tetap memakai
collision sweep dan callback damage yang ada. Ukuran, offset, cooldown dan timing
masih prototipe untuk uji pengguna; belum divalidasi di Android nyata.

### Naga kecil di samping bahu

Skala model 0,085 (sebelumnya 0,22), panjang sekitar 0,3 m saat diam,
sekitar ukuran kepala mannequin. Posisi relatif terhadap pemain tetap dekat
bahu dan diatur relatif kamera; orientasi naga tidak mengikuti putaran karakter
atau kamera saat idle. Naga berputar menghadap sasaran hanya selama serangan.

### Api tumbuh dan naga stabil

`Dragon_Attack` dari aset asli memutar tulang `BodyRoot` sekitar 153 derajat
selama satu klip; pemakaian klip itu dihentikan karena terlihat seperti naga
berputar tiap tembakan. Naga terus memainkan klip terbang dan hanya mengubah
arah jika arah sasaran berubah. Api muncul dari dekat tulang `Nose` dengan
ukuran awal 18%, lalu membesar halus ke 100% selama 0,25 detik. Ukuran yang
diubah adalah parameter shader berbasis posisi dunia, bukan skala node.

### Fokus pemain, bukan naga

Naga mengikuti arah hadap visual karakter dan offset bahunya, bukan rotasi
kamera atau rotasi khusus saat menembak; animasi terbang tetap aktif. Kamera
masih dipasang di rig pemain. Arah tembak memakai arah kamera saat tombol
tekan, lalu dikoreksi dari mulut agar mendekati garis bidik yang berpusat pada
pemain sekitar 8 m di depan. Jarak ini kompromi paralaks karena titik asalnya
berada di bahu; tembakan tetap mengikuti gravitasi, bukan ray hitscan.

### Kubus pengganti naga

Naga diganti kubus 0,28 m yang melayang di samping bahu. Mesh berputar
terus dengan sumbu yang berubah acak dan halus, tetapi node pengikut dan
bidikan tetap mengikuti pemain. Tembakan keluar sekitar 0,20 m dari pusat
kubus. Dua pilihan saat ini adalah api lama dan preset fire projectile Binbun
(CC0); keduanya memakai fisika dan damage yang sama.

Kubus diperkecil dari 0,28 m ke 0,18 m, dibuat abu-abu dengan diffuse toon,
12 garis tepi hitam dan retakan di setiap sisi. Jarak awal tembakan dari pusat
kubus diturunkan dari 0,20 m menjadi 0,16 m agar tetap dekat dengan kubus.
