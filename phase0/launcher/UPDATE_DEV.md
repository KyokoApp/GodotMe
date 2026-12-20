# Update game dev tanpa memasang APK setiap kali

Status: kode dan alur CI disiapkan, tetapi belum aktif sampai pemilik membuat private key manifest, mencadangkannya, dan mengisi GitHub Actions Secrets. Kunci ini **bukan** `dev.keystore` yang dipakai menandatangani APK. Jangan menaruh private key atau password di repo, issue, log, atau chat.

## Menyiapkan satu kali dari HP

Di Termux tepercaya, instal `openssl` dan `coreutils` jika belum ada. Buat private key RSA terenkripsi sekali saja; perintah akan menanyakan password yang kuat:

```sh
pkg install openssl coreutils
umask 077
openssl genpkey -algorithm RSA -aes-256-cbc -pkeyopt rsa_keygen_bits:3072 -out "$HOME/yuka_manifest_private.pem"
```

Simpan cadangan file terenkripsi tersebut dan password secara aman di tempat terpisah. Jika kehilangan key atau password, update dengan kunci baru tidak akan dipercaya APK lama; APK launcher harus diganti lagi. Jangan kirim file atau password ke siapa pun melalui chat. Jangan gunakan layanan konversi online.

Buka repo GitHub di browser HP, lalu **Settings → Secrets and variables → Actions → New repository secret**. Tambahkan:

1. `SIGNING_KEY_BASE64`: hasil perintah `base64 -w 0 "$HOME/yuka_manifest_private.pem"; echo` di Termux. Salin langsung ke form secret GitHub, bukan ke chat. Base64 bukan enkripsi; hapus clipboard sesudahnya.
2. `SIGNING_KEY_PASSWORD`: password untuk private key terenkripsi tersebut. Simpan langsung di form secret GitHub, bukan di repo atau chat.

Settings memerlukan izin administrator repo. Pemilik workflow dan pihak yang dapat mengubah workflow/branch harus dipercaya karena mereka berpotensi mengakses secrets. Batasi akses itu. Jangan membuat key baru pada setiap build. Setelah selesai, beri tahu pengembang **bahwa sudah selesai**, tanpa mengirim isi secret.

## Cara kerja setelah secrets tersedia

Push ke branch `arena/9c2822a5-godotme` membangun PCK resmi, memasukkan public key yang diturunkan dari private key ke APK dev, serta menerbitkan PCK bertag unik dan manifest bertanda tangan pada prerelease `phase0-dev-feed`. Nomor versi PCK `GITHUB_RUN_NUMBER * 100 + GITHUB_RUN_ATTEMPT` naik dari build dev sebelumnya; versi feed lama diverifikasi dan tidak boleh ditimpa dengan versi yang sama atau lebih kecil. Feed dev tidak mengubah release `latest` produksi. Jika secrets tidak tersedia, build tetap menjadi APK offline yang **belum dapat** menerima update ini. Jangan anggap update aktif hanya karena build APK berhasil.

APK yang sudah telanjur memakai public key contoh perlu diperbarui **satu kali** ke APK dengan public key baru. Karena package dan kunci APK dev tetap sama, instal di atasnya tanpa uninstall; uji ini masih harus dilakukan di HP. Pada pemasangan PCK bawaan pertama, game langsung dibuka offline; pemeriksaan online dilakukan saat aplikasi dibuka berikutnya. Setelah ada build game dengan versi lebih tinggi, buka ulang launcher dan pilih **Perbarui**. HTTPS, signature manifest, ukuran dan SHA-256 PCK, maksimal lima redirect, journal, rollback dan watchdog tetap digunakan. Jika server tidak tersedia, game terpasang tetap bisa dijalankan.

Feed berisi dua file metadata yang GitHub mengganti satu per satu. Selama pergantian singkat, pasangan bisa tidak cocok atau belum tersedia; launcher menolak signature tersebut dan memakai game lama, bukan memasang paket tak terverifikasi. Jika proses publikasi terputus, feed dapat membutuhkan pemulihan admin setelah memverifikasi pasangan signature. PCK versi lama tidak ditimpa. Feed dev sengaja hanya diterbitkan dari branch tersebut; jangan menganggapnya siap untuk produksi atau mengubah key sembarangan.

## Pengujian yang wajib setelah setup

1. Pastikan job `Publikasikan update game bertanda tangan` sukses dan APK baru memakai key tersebut; instal APK tanpa uninstall dan jalankan offline.
2. Bangun versi game berikutnya. Buka launcher lama, pilih Perbarui, dan pastikan game baru berjalan; bandingkan versi terpasang dan server.
3. Ulangi dengan jaringan terputus, signature atau hash salah, dan game yang gagal siap untuk memeriksa fallback/rollback. Uji perangkat nyata dan jangan menandai update selesai hanya karena CI lulus.
