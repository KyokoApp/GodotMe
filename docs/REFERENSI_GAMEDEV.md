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
