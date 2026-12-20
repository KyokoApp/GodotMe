# Yuka Game — tahap awal baru

Repositori ini dimulai ulang dari dasar. `app/` adalah launcher Android dan layar loading; `content/` adalah konten terpisah yang diekspor sebagai `game.pck`. Game saat ini **belum dibuat**: PCK bawaan hanya menampilkan halaman placeholder. Nama dan desain masih sementara.

APK dev berisi PCK bawaan agar bisa dibuka offline. Setiap masuk diawali layar loading. Launcher memiliki alur update PCK dengan verifikasi signature RSA, ukuran, SHA-256, HTTPS dan maksimal lima redirect; pemasangan memakai journal, rollback dan watchdog 10 detik. Saat tidak ada jaringan atau feed, ia memakai konten yang tersedia. Update online **belum aktif** sampai kunci manifest privat disiapkan dengan aman di GitHub Actions dan APK dengan public key yang cocok dibangun. Ini berbeda dari kunci APK. Tidak ada private key manifest yang disimpan di repo. Jangan anggap build APK membuktikan update online sudah berfungsi.

Push branch `arena/**` membuat APK dev dan PCK. Workflow hanya menerbitkan feed PCK dari branch sesi ini bila `SIGNING_KEY_BASE64` dan, bila key terenkripsi, `SIGNING_KEY_PASSWORD` tersedia. Feed memakai prerelease terpisah dan tag PCK unik; release `latest` lain tidak diubah. Kunci privat perlu backup aman dan dikelola oleh pemilik repo; jangan mengirimkannya melalui chat. Setelah feed benar-benar siap, diperlukan satu APK launcher yang berisi public key yang sesuai. Perubahan konten berikutnya tidak perlu APK baru bila antarmuka launcher tetap kompatibel. Mengganti launcher, kunci, permission, engine atau fitur native masih dapat memerlukan APK baru.

APK menggunakan `com.yuka.NAMAGAME` dan keystore dev lama agar build tes dapat berbagi identitas. `app/dev.keystore` dan password-nya publik; **hanya untuk tes**, bukan produksi. Saat diganti dengan kunci produksi, instalasi dev tidak dapat diperbarui langsung dengan kunci berbeda. Package playtest lama `com.yuka.namagame.playtest` berbeda dan tidak dapat ditimpa.

## Pengujian

`python3 -m unittest discover -s tools/tests -v` menguji tool manifest dan metadata. CI juga menguji redirect aman, signature rusak, PCK salah, rollback, UI dasar dan PCK dalam host kosong. Tes headless dan keberhasilan ekspor APK bukan bukti tampilan, loading offline, kompatibilitas update tanpa uninstall, FPS, atau update online pada HP. Semua perlu diuji di perangkat.

## Struktur

- `app/`: launcher dan aset loading serta ikon orisinal.
- `content/`: konten game terpisah; saat ini placeholder.
- `tools/`: pembuat metadata dan alat verifikasi/signature manifest.
- `.github/workflows/launcher.yml`: build APK dan, jika dikonfigurasi, penerbitan PCK dev.

Aset ikon dan latar dibuat khusus sebagai konsep awal dan bisa diganti. Tidak memakai logo atau karakter game lain.
