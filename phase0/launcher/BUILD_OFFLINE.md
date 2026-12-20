# APK launcher dev dan PCK bawaan

APK tes menggunakan package `com.yuka.NAMAGAME` dan `phase0/launcher/dev.keystore` (PKCS#12, alias `devkey`, password `devpass`). Ini **kunci publik khusus tes**, bukan rahasia dan bukan untuk rilis. Debug dan release preset memakai kunci yang sama; jangan mengganti atau membuat ulang file ini antar-build. Android hanya dapat memperbarui APK yang package dan sertifikatnya sama serta version code tidak menurun. APK playtest lama `com.yuka.namagame.playtest` berbeda package dan kunci, sehingga tidak dapat ditimpa oleh launcher ini.

Push ke branch `arena/**` menjalankan workflow `Phase0 - build launcher dan game`: membangun PCK resmi, metadata dan APK launcher, lalu mengunggah artifact `yuka-launcher-dev-apk`. Nomor run dipakai untuk version code APK dan versi PCK dev; karenanya versi PCK dev tidak cocok dibandingkan sembarangan dengan versi server produksi. Preset `phase0/game` hanya dipakai untuk PCK, bukan untuk identitas APK. PCK dan metadata bundel tidak dikomit; untuk memperbaruinya, push perubahan game dan buat APK berikutnya. Metadata ukuran dan SHA-256 dilindungi tanda tangan APK, dan salinan di `user://` diperiksa sebelum dipasang dengan journal/rollback dan watchdog.

## Sebelum rilis publik

Jangan terbitkan APK bertanda tangan kunci dev. Buat keystore produksi satu kali di komputer yang aman dengan JDK:

```sh
keytool -genkeypair -v -keystore yuka-release.keystore -alias yuka -keyalg RSA -keysize 3072 -validity 10000
```

Ikuti pertanyaan interaktif dan gunakan password kuat. Jangan kirim kunci atau password ke chat atau Git. Simpan beberapa cadangan terenkripsi yang terpisah beserta alias dan password; catat sidik jari sertifikat dengan `keytool -list -v -keystore yuka-release.keystore -alias yuka`. Jika kunci hilang, APK dengan kunci baru tidak dapat memperbarui instalasi lama secara langsung. Sebelum rilis, ubah pipeline dan preset agar menggunakan kunci produksi secara aman dan tidak menyimpan password dalam repo. **Mengganti dari kunci dev ke produksi memerlukan uninstall satu kali** (data aplikasi lokal dapat terhapus), kecuali ada mekanisme migrasi yang disiapkan terpisah. Workflow saat ini selalu menandatangani APK dengan kunci dev dan bukan pipeline produksi.

Kunci signature manifest RSA terpisah dari keystore APK: `PUBLIC_KEY_PEM` masih contoh dan wajib diganti dengan public key yang cocok dengan private key manifest. URL default saat ini menunjuk release lama yang tidak kompatibel. Update online tidak siap dipakai sampai manifest Phase0 yang valid tersedia. HTTPS, signature, hash dan batas redirect tetap wajib. Saat server tidak dapat dihubungi, launcher memakai paket terpasang. Update >50 MB menampilkan peringatan konservatif karena Godot standar di sini tidak mengetahui apakah koneksi menggunakan Wi-Fi; itu bukan deteksi Wi-Fi.

## Pemeriksaan di HP

1. Instal APK dev pertama dan jalankan offline. Instal build berikutnya tanpa uninstall (`adb install -r` atau installer Android) dan periksa data tetap ada; package, sertifikat dan version code dapat diperiksa dengan `aapt dump badging` dan `apksigner verify --print-certs`.
2. Coba update dengan server uji yang memiliki signature sah, termasuk manifest/PCK rusak, jaringan terputus, pilihan Nanti dan rollback setelah watchdog 10 detik.
3. Periksa layout pada perangkat landscape 2436×1080 dan ukuran layar lain. Semua langkah ini memerlukan uji di HP; keberhasilan build saja tidak membuktikannya.
