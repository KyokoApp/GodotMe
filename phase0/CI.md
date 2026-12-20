# Build Phase0 di GitHub Actions

Workflow `.github/workflows/build.yml` membangun APK launcher dan game PCK pada tag **`v` + integer positif**, contohnya `v1`, `v2`, `v3` (bukan `v1.2.3`). Angka tag menjadi integer `version` dalam manifest; rilis `vN` harus lebih besar daripada semua rilis `vN` yang sudah dipublikasikan. Workflow menolak tag yang telah memiliki release agar versi/PCK tidak tertimpa. Publikasi menggunakan draft dahulu dan dilakukan hanya setelah APK, impor, ekspor PCK, uji PCK, dan verifikasi tanda tangan berhasil. APK adalah Actions artifact 30 hari; PCK, JSON, dan signature adalah aset GitHub Release. `game` menunggu `launcher` berhasil.

Workflow menggunakan image `barichello/godot-ci:4.8` yang dipin ke digest, Godot 4.8 stable, export template bawaan, JDK 17, serta memasang paket Android SDK yang diperlukan Godot 4.8. Workflow ini belum pernah dijalankan: ketersediaan image, SDK, template, dan hasil build di runner tetap harus dibuktikan.

## Siapkan URL GitHub Release sebelum membuat tag

Pada `phase0/launcher/launcher/launcher.gd`, `VERSION_URL` adalah:

```text
https://github.com/KyokoApp/GodotMe/releases/latest/download/version.json
```

Untuk repository lain, ganti `KyokoApp/GodotMe` dengan `USER/REPO`. Launcher meminta `version.json.sig` pada URL yang sama ditambah `.sig`. Dalam manifest, URL PCK harus menunjuk aset versi tertentu, misalnya:

```text
https://github.com/KyokoApp/GodotMe/releases/download/v3/game.pck
```

GitHub dapat mengembalikan beberapa redirect; launcher memeriksa setiap tujuan dan mengikuti paling banyak lima, hanya melalui HTTPS. Endpoint khusus tidak diperlukan. Repository dan aset Release harus dapat diakses publik tanpa login. Pastikan Release terbaru memang berisi ketiga aset Phase0; selama release lama masih menjadi `latest`, launcher tidak akan otomatis menemukan release yang belum dipublikasikan. Kunci publik contoh belum siap dipakai: masukkan public PEM dari private key manifest ke `PUBLIC_KEY_PEM` sebelum ekspor APK. Setiap penggantian public key memerlukan APK baru.

Workflow otomatis membentuk URL PCK bertag dari repository tempat workflow berjalan dan nomor tag; tidak diperlukan variable `PHASE0_PUBLIC_BASE_URL`. Workflow memeriksa `VERSION_URL` launcher cocok dengan URL `latest` repository tersebut, sehingga saat memakai fork Anda harus mengganti konstanta launcher sebelum membuat tag.

Setelah mengunggah semua aset pada draft, workflow mempublikasikannya sebagai release final, menetapkannya sebagai `latest`, lalu memeriksa API publik serta mengunduh manifest, signature, dan PCK dari URL publik bertag dan `latest`. Signature diverifikasi dengan public key launcher; isi dan URL manifest, ukuran, serta SHA-256 kedua unduhan PCK harus cocok. URL redirect dibatasi HTTPS dan lima hop. Jika verifikasi gagal, job gagal meskipun release **mungkin sudah terpublikasi**: segera periksa release sebelum pengguna mengunduhnya. Workflow mencoba ulang untuk mengantisipasi keterlambatan propagasi GitHub; repository privat tidak didukung karena unduhan publik harus berfungsi tanpa token.

## Mengisi Secrets dari HP

Anda memerlukan akses admin ke repository dan file keystore APK serta private key manifest yang sudah dicadangkan dengan aman. Jangan kirim key atau password lewat chat, commit, issue, atau log. Keystore Android dan key RSA manifest adalah **dua kunci berbeda**. Pertahankan keystore dan alias APK yang sama untuk seluruh pembaruan APK. Password key di dalam keystore harus sama dengan password keystore untuk konfigurasi ini.

1. Di HP Android gunakan terminal lokal terpercaya seperti Termux dengan `coreutils` dan `openssl`, atau buat string base64 pada komputer terpercaya. Jangan gunakan situs konversi online. Misalnya dengan file tersimpan di direktori privat Termux:

   ```sh
   base64 -w 0 ~/yuka-release.keystore; echo
   base64 -w 0 ~/yuka_manifest_private.pem; echo
   ```

   Salin setiap hasil satu baris hanya ke form secret yang sesuai. Hapus riwayat tampilan/clipboard sesuai kemampuan perangkat. Base64 **bukan enkripsi**. Private key manifest dapat dibuat sekali lewat `python3 phase0/tools/manifest.py keygen ~/yuka_manifest_private.pem ~/yuka_manifest_public.pem` pada mesin yang memiliki Python dan OpenSSL; perintah ini membuat key terenkripsi dan meminta password. Public key boleh disimpan di launcher. Jika membuatnya di mesin lain, salin private key ke HP hanya melalui kanal aman dan simpan backup aman.
2. Buka GitHub di browser HP (mode situs desktop bila perlu), repository > **Settings > Secrets and variables > Actions > Secrets > New repository secret**. Tambahkan:

   | Secret | Isi |
   | --- | --- |
   | `KEYSTORE_BASE64` | base64 isi file keystore APK |
   | `KEYSTORE_PASSWORD` | password keystore sekaligus password key APK |
   | `KEY_ALIAS` | alias key APK |
   | `SIGNING_KEY_BASE64` | base64 isi PEM **private key manifest** |
   | `SIGNING_KEY_PASSWORD` | password PEM manifest jika terenkripsi; kosong/tidak dibuat jika key tidak terenkripsi |

   Jangan gunakan public key untuk `SIGNING_KEY_BASE64`. CI menyimpan file key sementara di direktori runner, tidak mengunggahnya sebagai artifact, lalu menghapusnya. Perlakukan runner dan siapa pun yang dapat mengubah workflow/tag sebagai pihak tepercaya; Secrets tidak melindungi terhadap workflow berbahaya. Batasi pembuatan tag dan akses repo.

## Jalankan dari aplikasi GitHub di HP

Workflow harus sudah ada di **default branch** agar `workflow_dispatch` tersedia, dan akun perlu akses tulis. Setelah commit yang benar ditandai dan tag `v3` sudah ada di remote, buka repository di aplikasi GitHub > **Actions > Workflows > Phase0 - build launcher dan game > Run workflow**, pilih branch yang memuat workflow, masukkan `v3`, lalu jalankan. Input tag menentukan commit yang di-checkout untuk kedua job; tag harus menunjuk commit yang juga memuat workflow, action lokal, preset, dan konfigurasi launcher. Jika tombol/form tidak muncul, buka repository di browser HP dan gunakan Actions > workflow > Run workflow.

Alternatif: membuat dan mengirim tag `v3` pada commit yang sudah siap otomatis memicu workflow. Jangan memicu manual bila build dari push tag yang sama masih berjalan; gunakan manual untuk mengulang setelah kegagalan/cancel. Jangan memicu manual untuk tag yang sama setelah release dibuat: workflow sengaja menolaknya. Jika upload gagal, draft release dapat tersisa; setelah memeriksa status dan memastikan belum dipakai pemain, hapus draft tersebut sebelum menjalankan ulang. Jangan hapus/ubah release yang telah dipublikasikan untuk memakai ulang nomor versi.

Pantau log `launcher` dan `game`. Unduh APK dari artifact run dan pasang di perangkat uji; aset PCK/manifest tersedia di halaman Release. Setelah release diterbitkan dan verifikasi publik berhasil, pastikan instalasi baru dan update tanpa reinstall berjalan. APK yang ditandatangani dengan sertifikat lain atau package ID berbeda tidak dapat menimpa APK lama.

## Batas pengujian

`build_pack.gd` tetap tersedia **hanya untuk tes lokal**. CI tidak memakainya: CI menjalankan `godot --headless --import` dan `--export-pack Android` memakai preset `phase0/game/export_presets.cfg`, yang memasukkan resource game dan hasil impor. Langkah berikutnya memuat PCK dalam host kosong dan memuat `res://game/main.tscn` serta menjalankan smoke test. Tes headless bukan bukti performa/kompatibilitas HP. Setelah menambah PNG, GLB, atau audio, uji aset dan scene yang benar-benar menggunakannya di perangkat; smoke test saat ini tidak mengeksplorasi semua resource yang belum direferensikan.
