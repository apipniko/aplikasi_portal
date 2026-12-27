# Panduan Persiapan Rilis dan Operasi

Dokumen ini bukan persetujuan rilis. Jangan distribusikan APK hasil `--release` saat ini: APK terverifikasi memakai debug signing dan `applicationId` contoh.

## Gate sebelum rilis

- Pemilik sekolah menyetujui package ID, nama aplikasi, kebijakan data anak, retensi, backup, perangkat yang didukung, dan skenario penerimaan.
- Gunakan proyek Supabase production terpisah dari staging; validasi seluruh migrasi dan RLS di staging terlebih dahulu. Jangan menguji migrasi di production.
- Pastikan HTTPS, redirect Auth, domain web admin, konfigurasi Edge Functions, batas Storage, dan backup proyek sudah diverifikasi.
- Jalankan `flutter analyze`, `flutter test`, dependency review, secret scan, release build, `apksigner verify`, lalu instal dan smoke-test APK release pada perangkat uji.

## Android signing

1. Pemilik rilis memilih `applicationId` permanen dan membuat upload/release keystore secara lokal dengan Android Studio/`keytool`.
2. Simpan keystore dan password di password manager/secret manager atau lokasi terenkripsi di luar repo. Jangan kirim rahasia melalui chat, jangan commit keystore atau `key.properties`.
3. Konfigurasikan Gradle signing melalui environment CI `ANDROID_KEYSTORE_FILE`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`; build release sengaja gagal bila ada nilai kosong atau file keystore tidak ditemukan, sementara build debug tetap memakai debug signing.
4. Atur `version`/build number unik di `pubspec.yaml`; catat hash artifact, versi, signer, dan pemilik akses kunci.
5. Verifikasi hasil dengan `apksigner verify --verbose <apk>` dan `aapt dump badging <apk>`; pastikan package ID, min/target SDK, versi, dan signer sesuai persetujuan.
6. Uji restore akses signing dari secret manager sebelum rilis pertama. Batasi akses; dokumentasikan rotasi/recovery sesuai kebijakan distribusi yang dipilih.

## Deploy backend

- Buat proyek staging dan production terpisah. Simpan URL/publishable key klien sebagai konfigurasi environment yang sesuai; service-role/secret key hanya pada secret store server.
- Catat migration ID yang diterapkan. Sebelum tiap perubahan skema, ambil backup terverifikasi, tinjau SQL/RLS, jalankan pada staging, lalu siapkan langkah rollback yang diuji.
- Deploy Edge Functions ke staging lebih dulu; verifikasi auth admin, RLS per role, bucket Storage, batas file, dan audit log memakai akun data sintetis.
- Jangan menyalin database siswa ke staging tanpa persetujuan, minimisasi, dan prosedur anonimisasi yang disetujui.

## Backup, restore, dan insiden

- Pemilik database menetapkan jadwal, retensi, RPO/RTO, enkripsi, dan penanggung jawab backup sebelum data produksi dimasukkan.
- Simpan backup di lokasi terenkripsi dengan akses terbatas. Uji restore berkala pada proyek non-production; catat waktu, hasil, dan selisih data.
- Saat insiden: hentikan perubahan berisiko, cabut/rotasi kredensial yang terpapar, simpan log tanpa data siswa berlebihan, beri tahu penanggung jawab sekolah, pulihkan dari salinan teruji, lalu verifikasi RLS dan alur login.
- Reset akses admin dilakukan lewat Supabase Auth/Edge Function yang disetujui; jangan mengubah status admin langsung dari browser atau membagikan password sementara di kanal publik.

## Rollout dan rollback

- Rilis terbatas hanya setelah persetujuan pemilik dan skenario siswa/guru lulus pada staging dengan akun uji.
- Catat versi APK, signer, environment backend, device/OS, hasil acceptance, pemilik rilis, dan waktu rollout.
- Pantau error auth, API, storage, dan crash tanpa mencatat password, token, identitas siswa, atau isi tugas/nilai.
- Tetapkan kriteria rollback sebelum rollout: hentikan distribusi, kembalikan aplikasi/backend ke versi yang kompatibel, pulihkan backup bila perlu, dan verifikasi login serta akses peran.

## Status repo (belum siap rilis)

- Belum ada package ID final maupun release keystore/secret CI.
- APK demo lama pernah dibangun dengan debug signing; jangan distribusikan. Build baru sekarang fail-closed sampai signing environment dikonfigurasi.
- Proyek staging, akun uji, persetujuan privasi/retensi, dan backup/restore belum diverifikasi.


## Pembaruan APK sideload

Gunakan `supabase/update-manifest.example.json` sebagai contoh manifest dan sajikan sebagai `update.json` melalui hosting HTTPS. Build klien dengan `--dart-define=APK_UPDATE_MANIFEST_URL=https://<host>/update.json`. Manifest memuat `versionCode`, `versionName`, `apkUrl` HTTPS, `sha256` 64 karakter hex, dan `notes`. APK harus mempertahankan `applicationId` serta release keystore yang sama dan menaikkan `versionCode` setiap rilis. Klien memverifikasi SHA-256 sebelum meminta Android membuka installer; pengguna menyetujui pemasangan. Pengguna juga perlu mengizinkan pemasangan dari aplikasi sumber tersebut. Jangan distribusikan APK debug sebagai rilis produksi: debug signing tidak cocok untuk kanal update yang tahan lama. Release signing tetap fail-closed sampai pemilik menyediakan keystore persisten melalui secret eksternal.
