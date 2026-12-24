# Roadmap Penyelesaian Portal Akademik

Dokumen kerja bertahap untuk menyelesaikan aplikasi Flutter, admin web, dan backend Supabase. Tahapan dikerjakan berurutan; setiap tahap harus memenuhi kriteria selesai sebelum tahap berikutnya. Perubahan yang belum diverifikasi tidak boleh disebut selesai.

## Status saat ini

- [x] Fondasi Flutter, halaman admin web, skema Supabase/RLS, serta Edge Functions tersedia.
- [x] Perubahan awal identitas aplikasi, jadwal, administrasi jadwal, dan migrasi telah masuk ke commit `abe65a2`.
- [x] `flutter analyze`: tidak ada warning/error; tersisa 22 info deprecasi Flutter.
- [x] `flutter test --dart-define=DEMO_MODE=true` lulus: 3 test.
- [ ] Uji integrasi dengan proyek Supabase nyata dan verifikasi role/RLS.
- [ ] Build/install dan uji pada HP Android fisik.
- [ ] Validasi pemilik sekolah atas alur, data, aturan nilai, materi, dan tugas.
- [ ] Rilis produksi, signing, backup, monitoring, dan dokumentasi operasional.

## Tahap 0 — Baseline dan penguncian ruang lingkup

**Tujuan:** pastikan perubahan lokal/repo, kebutuhan, dan konfigurasi aman sebelum implementasi.

- [ ] Periksa branch, status Git, commit terbaru; jangan menimpa perubahan kerja pengguna.
- [ ] Tandai artefak build/cache agar tidak masuk commit.
- [ ] Cocokkan layar Flutter/admin dengan PRD; daftar gap per peran.
- [ ] Pastikan konfigurasi dan secret tidak tercatat di Git; publishable key saja yang boleh di klien.
- [ ] Catat proyek Supabase target, status migrasi, URL/key yang sudah tersedia tanpa menampilkan secret.
- [ ] Sepakati keputusan produk yang mengubah perilaku: data demo vs produksi, aturan tenggat/pengumpulan, alur reset sandi, kalender/semester, dan nilai.

**Kriteria selesai:** daftar gap dan keputusan yang belum tersedia terdokumentasi; repo bersih dari secret/artefak yang tidak semestinya.

## Tahap 1 — Stabilkan build, analisis, dan test otomatis

**Tujuan:** jadikan pemeriksaan lokal dapat dipercaya sebelum fitur diubah.

- [x] Perbarui `test/widget_test.dart` sesuai label aktual; isolasi Supabase test tanpa storage plugin.
- [x] Tambah test layar guru untuk keadaan tanpa sesi; tidak memakai project produksi.
- [ ] Tambah test untuk autentikasi berhasil/gagal dan routing role tanpa menyimpan kredensial nyata.
- [x] Hapus dua deklarasi UI tak terpakai. Info deprecasi `material.dart` masih tersisa; API pengganti Flutter 3.50.2 perlu ditinjau terpisah.
- [x] `flutter test --dart-define=DEMO_MODE=true`: 3 test lulus.
- [x] `flutter analyze`: 0 warning/error; 22 info deprecasi.
- [x] Versi Android diselaraskan ke template Flutter 3.50.2: AGP `9.3.1`, Gradle `9.5.0`, Kotlin `2.4.20`.
- [x] `flutter build apk --debug --dart-define=DEMO_MODE=true`: APK debug ada di `build/app/outputs/flutter-apk/app-debug.apk` (161,518,896 bytes); `unzip -t` menyatakan arsip valid. APK belum diuji instalasi/perangkat.

**Kriteria selesai:** semua test lulus; tidak ada warning/error analyzer; build debug sukses. Info deprecasi yang sengaja ditunda dicatat dengan alasan dan rencana.

**Status: belum selesai.** Test hijau; analyzer tanpa warning/error; APK debug terbuat dan arsipnya valid. Test autentikasi berhasil/gagal serta routing role belum ada.

## Tahap 2 — Audit dan lengkapi backend Supabase

**Tujuan:** buktikan model data, kebijakan akses, dan fungsi server sesuai alur produk.

- [x] Audit read-only proyek Supabase tertaut: daftar migrasi lokal/remote cocok pada `20261202000000`; skema remote memiliki 15 tabel publik dan RLS aktif pada semuanya. Belum menjalankan migrasi DDL terhadap production.
- [x] Inventarisasi remote RLS policies, Storage buckets/policies, function ACL, serta daftar Edge Functions tanpa membaca data siswa. 15/15 tabel public RLS aktif; Storage buckets private (batas 25 MiB); dua Edge Functions remote berstatus ACTIVE; migrasi remote `20261202000000` cocok dengan daftar lokal.
- [ ] Uji login siswa/guru/admin (aktif/nonaktif, sandi salah, identitas tak dikenal, throttle, sesi kedaluwarsa, pesan error). Perlu akun uji/staging; akun/data nyata tidak disentuh.
- [ ] Uji RLS sebagai siswa, guru, admin, dan tanpa sesi untuk seluruh tabel/Storage. Inventaris kebijakan selesai; uji eksekusi per role butuh akun uji dan DB terisolasi.
- [x] Periksa sumber Edge Function terdeploy: kedua fungsi remote sama dengan source lokal (MD5 cocok), role admin dicek melalui `getUser()` + profil aktif, service key hanya server-side, error dikembalikan generik.
- [ ] Jalankan uji runtime CORS/otorisasi/error/rollback Edge Functions dengan fixture staging; belum dicoba ke data production.
- [ ] Uji pembuatan/edit/nonaktif/reset akun admin beserta sinkronisasi profil, enrollment, penugasan wali kelas, dan kegagalan parsial.
- [ ] Uji batasan database dan overlap jadwal, relasi data, tanggal semester, deadline tugas, serta migrasi terbaru pada staging.
- [ ] Tambah integration/security tests yang dapat dijalankan berulang pada DB terisolasi; jangan memakai data pribadi sekolah.

**Kriteria selesai:** skema dan migrasi terverifikasi di staging; matriks akses seluruh role lulus; tidak ada jalur baca/tulis lintas role yang tidak sah.

**Status: belum selesai.** Migrasi ACL sudah tercatat remote dan grant `anon` telah terverifikasi dicabut. Audit struktur dan source Edge Functions selesai. Tes runtime login/RLS per role dan operasi Edge Function butuh akun uji + environment lokal/staging yang tidak menyalin data production.

## Tahap 3 — Selesaikan alur fungsional siswa dan guru

**Tujuan:** setiap tindakan penting tersimpan, terbaca kembali, dan aman.

- [ ] Jadwal siswa/guru memakai semester aktif, zona waktu dan keadaan kosong/error yang tepat. Layar siswa dan guru menampilkan Senin–Jumat; Sabtu/Minggu tidak ditampilkan sebagai hari sekolah. Pemetaan weekend kembali ke Senin; test lulus. Semester aktif telah difilter di repository; uji endpoint nyata masih perlu staging.
- [ ] Materi guru: buat/edit/publikasi/hapus dan unggah/unduh berkas; materi siswa hanya terlihat untuk kelasnya. Layar materi siswa kini meminta dan menampilkan nama profil guru, dengan fallback aman; uji pure function lulus. Relasi PostgREST belum diverifikasi pada staging.
- [ ] Tugas: buat/edit/publikasi/tenggat dan validasi kelas/mata pelajaran. `Kelola Tugas` guru menampilkan daftar, membuka form edit terisi, dan dapat mengubah field tugas serta draft/terbit; update dibatasi ID tugas/kelas/guru, payload tidak menyertakan teacher/class/term ID, tugas ditutup terkunci. Pembuatan/edit menolak mapel/judul/petunjuk kosong dan bobot di luar 0–100. Tes pure lulus; update PostgREST/RLS belum diuji pada akun guru staging.
- [ ] Siswa: kirim jawaban teks/berkas sesuai keputusan produk; cegah submit di luar tenggat atau jelaskan aturan revisi; tampilkan status dan konfirmasi. Perbaikan tahap 3: gagal simpan menghentikan alur (tidak reload/menutup layar); upload baru dihapus best-effort, pilihan usang dibuang, dan pesan kegagalan dibedakan dari gagal upload. Berhasil submit memicu refresh dan kembali ke daftar. Validasi berkas kosong/>20 MiB diuji; cleanup success/failure menjaga error DB asli; lampiran terdahulu dipertahankan saat siswa hanya mengubah teks; label status daftar dan detail diseragamkan dan diuji.
- [ ] Guru: daftar kiriman, buka berkas secara aman, beri nilai/feedback, simpan, dan revisi sesuai aturan. Filter daftar kiriman menurut rombel/status memuat ulang daftar; status dipilah lokal setelah query nested, belum mengurangi transfer data. Uji akses backend per role belum tersedia.
- [ ] Nilai: validasi rentang/aturan KKM yang telah disahkan; siswa hanya melihat nilainya sendiri dan hanya setelah dipublikasikan jika kebijakan mengharuskan. `saveGrade()` menolak nilai di luar 0–100, NaN, dan infinity sebelum request; repository siswa hanya mengambil nilai terbit. Tes batas nilai lulus.
- [ ] Pengumuman/kegiatan: otorisasi penerbit, target audiens, jadwal tayang, edit/hapus, dan visibilitas siswa.
- [ ] Pastikan loading, empty, offline/error, retry, dan pencegahan submit ganda pada setiap alur. Daftar kiriman sudah punya loading, empty, error + retry; submit ganda / offline persistence belum diverifikasi.

**Kriteria selesai:** alur end-to-end setiap role lulus dengan data staging; perubahan bertahan setelah aplikasi dimulai ulang; kegagalan jaringan tidak menimbulkan kehilangan/duplikasi data.

**Progres:** irisan selesai: refresh filter kiriman guru; rollback file baru saat penyimpanan kiriman gagal; status submit/retry akurat, validasi ukuran, retensi lampiran, dan validasi input tugas; nama guru pada materi; jadwal Senin–Jumat; validasi skor. Tahap belum selesai: verifikasi runtime login/RLS/Storage, CRUD edit tugas pada backend, dan alur end-to-end tiap role butuh staging/akun uji. Risiko grading atomik tetap terbuka.

## Tahap 4 — Lengkapi admin web

**Tujuan:** admin dapat menyiapkan data operasional tanpa akses langsung ke database.

- [ ] Pastikan login admin, sesi, logout, role guard, dan tampilan error aman. Backend mode kini memperlihatkan kegagalan pemulihan sesi/muat profil, bukan diam-diam macet. Login runtime belum bisa diuji tanpa kredensial admin uji.
- [ ] Uji CRUD tahun ajaran/semester/rombel/ruang/jadwal dan pemeriksaan bentrok.
- [ ] Uji CRUD pengguna, impor/ekspor bila memang diperlukan, penempatan siswa/guru, status akun, dan reset sandi.
- [ ] Hapus/matikan data contoh dari alur produksi; mode pratinjau harus jelas dan tidak tampak sebagai data nyata.
- [ ] Validasi semua form, konfirmasi aksi destruktif, keyboard, fokus, responsivitas, dan aksesibilitas dasar. Form pengguna mode backend tak lagi menampilkan status yang tidak ikut disimpan; status tetap diubah melalui aksi terpisah. Label mode pratinjau menjelaskan localStorage. Browser lokal memverifikasi tambah demo dan label penyimpanan lokal.
- [ ] Uji browser sasaran dan jalur deploy `/admin/`; pastikan konfigurasi backend tak dapat tertukar dengan staging/produksi.

**Kriteria selesai:** semua tindakan admin diuji pada staging; tidak ada tombol yang hanya mengubah localStorage ketika aplikasi ditandai terhubung.

**Progres:** guard error login/pemulihan sesi dan tampilan mode/pratinjau diperjelas; status form backend dipisahkan dari mutasi status; ekspor backend menggunakan profil hasil fetch, bukan seed demo. `node --check web/admin/backend.js` lulus; browser lokal memverifikasi mode pratinjau. Tes runtime admin/Edge Function/database tetap perlu akun uji.

| 2026-12-18 | Tahap 4 berjalan | Perbaikan guard sesi admin, field status yang tidak tersimpan, label mode pratinjau, dan ekspor database agar hanya memakai hasil fetch backend. | `node --check web/admin/backend.js` lulus; browser lokal memverifikasi tambah pengguna demo hanya di localStorage; `flutter test --dart-define=DEMO_MODE=true`: 22 lulus. | Tidak menguji login/database admin production. Deno tidak tersedia untuk type-check Edge Function. CRUD akademik dan admin memerlukan akun staging. |
| 2026-12-18 | Tahap 5 berjalan | Perbaikan overflow halaman login pada lebar 320px dan skala teks 1.3. | `flutter test --dart-define=DEMO_MODE=true`: 23 lulus; analyzer 22 info deprecation tanpa warning/error; APK debug ZIP valid. | Belum ada emulator/HP fisik untuk uji layar lain, keyboard, orientasi. Supabase local tidak dapat start tanpa Docker/Podman; project tertaut CLI adalah remote production, tidak disentuh. |

## Tahap 5 — Poles tampilan dan pengalaman HP

**Tujuan:** UI nyaman, terbaca, dan operasional di layar kecil.

**Progres terverifikasi:** layar login lulus widget test pada 320×568 dengan skala teks 1.3; 3 overflow horizontal diperbaiki (`5481d09`). Suite terbaru: 26 test lulus, termasuk login, input nilai guru, dashboard siswa, dan pengumuman demo pada layar sempit; login landscape juga lulus pada 568×320/skala 1.3. Analyzer: 22 info deprecation, tanpa warning/error; APK debug tersedia dan lolos `unzip -t`; build terakhir mencapai timeout 600 detik setelah artifact muncul. Tes 320×568/skala teks 1.3 pada input nilai guru menemukan dan memperbaiki overflow kartu skor serta heading rubrik; regresi input nilai lulus. Tes dashboard siswa 320×568/skala teks 1.3 menemukan overflow header dan statistik; header adaptif, kartu statistik menjadi satu kolom, ringkasan nilai ditumpuk pada layar sempit. Test regresi lulus. Layar jadwal siswa diuji pada viewport sama: ditemukan overflow header dan kartu info kelas; percobaan perbaikan menimbulkan constraint error dan sudah dibatalkan. Belum ada patch jadwal yang dipertahankan. Layar pengumuman demo: no-session tidak lagi memanggil Supabase; header adaptif dan PTS hero memakai wrap. Test 320×568/skala 1.3 lulus. Jadwal siswa tetap mempunyai overflow header/kartu info yang belum ditangani. Layar lain belum diaudit.


- [ ] Uji login, dashboard, navigasi, daftar/detail, form, dialog, dan unggah berkas pada lebar HP kecil hingga tablet.
- [ ] Perbaiki overflow, keyboard overlap, scroll, ukuran target sentuh, hierarki teks, kontras, label aksesibel, dan konsistensi visual.
- [ ] Seragamkan loading/empty/error/success state; berikan konfirmasi tindakan yang mudah dipahami.
- [ ] Uji font scaling, orientasi portrait, keyboard Android, navigasi Back, dan koneksi lambat.
- [ ] Jangan menambahkan animasi/dependensi tanpa kebutuhan; pertahankan komponen sederhana.

**Kriteria selesai:** seluruh layar kritis lolos pemeriksaan visual dan interaksi pada perangkat kecil; tidak ada overflow/aksi tertutup keyboard.

## Tahap 6 — Uji perangkat fisik dan penerimaan pengguna

**Tujuan:** pastikan paket bekerja di HP nyata dan sesuai kebutuhan sekolah.

**Progres terverifikasi:** Lisensi Android diterima melalui `sdkmanager --sdk_root=... --licenses`; Flutter doctor belum menemukan sdkmanager pada tata letak nonstandar. APK debug terakhir valid (`aapt`/`apksigner`), `applicationId` masih `com.example.apk_sd_muh_tamantirto`, `minSdk 24`, `targetSdk 36`, ditandatangani debug. AVD `Medium_Phone` sebelumnya berhasil boot; APK demo terpasang dan layar login terlihat, logcat tanpa exception Flutter/AndroidRuntime. Widget test login landscape 568×320/skala teks 1.3 lulus dan aksi Masuk dapat discroll ke view. ADB orientasi runtime belum terbukti. Emulator kini tidak aktif; saat tes terakhir tidak ada perangkat fisik/AVD terhubung. Belum ada akun staging; jaringan Supabase, upload Storage, alur siswa/guru, backup/pemulihan, dan penerimaan sekolah belum teruji. Izin `INTERNET` berada di manifest utama dan terkonfirmasi di merged release manifest; `sdkmanager --licenses` mengonfirmasi semua lisensi diterima, meski Flutter doctor masih menampilkan status unknown karena tata letak cmdline-tools nonstandar. Test 26 lulus; analyzer tanpa warning/error (22 info deprecation). Build release demo akhirnya selesai (53.8 MB); `aapt`/`apksigner` mengonfirmasi package ID contoh dan debug signing, jadi APK bukan kandidat distribusi. Setelahnya Gradle release diubah agar build tanpa signing secrets gagal. AVD/HP tidak aktif saat percobaan uji lanjutan. Tidak ada operasi production.

- [ ] Lengkapi lisensi/toolchain Android; buat APK debug/staging dengan konfigurasi backend yang benar.
- [ ] Instal di minimal satu HP Android fisik; uji Wi-Fi/data seluler, jaringan putus/sambung, rotasi/orientasi, dan penyimpanan berkas.
- [ ] Uji siswa dan guru menggunakan akun uji; jangan memasukkan data anak nyata sebelum persetujuan dan kontrol akses disetujui.
- [ ] Jalankan skenario penerimaan PRD bersama perwakilan sekolah; catat bug, keputusan, dan persetujuan.
- [ ] Periksa privasi data anak, kebijakan retensi, backup/pemulihan, dukungan perangkat, dan prosedur admin.

**Kriteria selesai:** skenario penerimaan disetujui; tidak ada bug blocker/critical; perangkat serta versi OS yang diuji dicatat.

## Tahap 7 — Persiapan rilis dan operasi

**Tujuan:** rilis dapat dibangun, dipasang, dipulihkan, dan dipantau dengan aman.

**Progres lokal:** release APK demo lama berhasil dibangun (53.8 MB), ZIP valid, `applicationId com.example.apk_sd_muh_tamantirto`, version `1.0.0+1`, minSdk 24, targetSdk 36; `apksigner` membuktikan debug signing. Gradle sekarang memakai signing dari environment `ANDROID_KEYSTORE_FILE`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, dan menolak task release jika konfigurasi/keystore tidak ada; tanpa secrets, release fail-closed, sedangkan build debug tetap lulus. Panduan gate rilis/operasi ada di `docs/RELEASE_OPERATIONS.md` dan ditautkan dari README. Analyzer tanpa warning/error (22 info deprecation), 26 test lulus. Ini bukan persetujuan rilis; Tahap 6 tetap terbuka untuk staging, uji acceptance non-fisik, kebijakan privasi/backup, dan persetujuan sekolah.


- [ ] Ganti applicationId contoh dengan ID yang disetujui; pemilik rilis siapkan release keystore/secret CI di luar repo dan atur versi/build number. Gradle sekarang menolak release build bila signing tidak tersedia.
- [ ] Siapkan environment production terpisah; tinjau migrasi dan jalankan dengan backup/rollback plan.
- [ ] Verifikasi domain/HTTPS, redirect Auth, CORS, konfigurasi Edge Functions, storage limits, dan kebijakan backup.
- [x] Jalankan analyzer, test, build APK release demo lama, pemeriksaan dependency/secrets. APK lama verified tetapi memakai debug signer. Dependency audit menemukan `cupertino_icons` dibatasi pubspec dan satu locked transitive dependency yang dapat di-upgrade. Setelah fail-closed signing diterapkan, build release tanpa secrets gagal sebagaimana dirancang; build debug setelah perubahan signing berhasil dan APK lolos `unzip -t`.
- [ ] Build dan smoke-test APK release dengan signing yang disetujui serta konfigurasi staging; build demo tanpa backend bukan verifikasi rilis.
- [x] Tulis panduan gate deploy, bootstrap/admin access, signing, backup/restore, penanganan insiden, dan rollback di `docs/RELEASE_OPERATIONS.md`.
- [ ] Isi SOP operasional dengan owner sekolah, jadwal/retensi backup, RPO/RTO, dan jalur dukungan yang telah disetujui.
- [ ] Rilis terbatas; pantau error dan siapkan prosedur rollback.

**Kriteria selesai:** build release terverifikasi; kredensial/signing aman; owner menyetujui rilis dan prosedur operasi tersedia.

## Aturan kerja tiap tahap

1. Kerjakan satu tahap kecil pada satu waktu; baca kode terkait sebelum mengubahnya.
2. Jangan commit file `.env`, service-role key, credential, database dump, cache, atau hasil build.
3. Untuk setiap bug: reproduksi dulu, tambahkan/regresi test, perbaiki akar masalah, jalankan pemeriksaan ulang.
4. Setelah perubahan, laporkan file/fitur, hasil test nyata, blocker, serta item tahap yang masih terbuka.
5. Commit lokal hanya setelah pemeriksaan tahap lulus; push hanya setelah diminta/diizinkan.
6. Jangan menyebut sistem siap produksi sebelum semua kriteria tahap 0–7 dan persetujuan pemilik produk terpenuhi.

| 2026-12-17 | Tahap 3 berjalan | Refresh filter kiriman guru; cleanup file Storage baru saat simpan kiriman gagal; layar meminta unggah ulang; daftar materi menampilkan nama guru dari profil. | `flutter test --dart-define=DEMO_MODE=true`: 22 lulus; `flutter analyze --no-fatal-infos`: 22 info deprecation, tanpa warning/error; APK debug terbuat dan lolos `unzip -t`; `git diff --check` bersih. | APK belum dipasang di HP. Filter status bekerja setelah nested fetch, jadi tidak mengurangi data jaringan. Relasi profil PostgREST belum diverifikasi tanpa DB staging. Belum integration test/akun staging. Join profil guru dan query jadwal/nilai belum diuji terhadap PostgREST; alur lain tahap 3 masih terbuka. |

## Bug dan blocker

- [x] Layar siswa/guru memulai query Supabase tanpa sesi dan memicu `AuthException`/`LateInitializationError`. Test reproduksi menuntun perbaikan: query hanya saat sesi aktif; layar guru diberi future kosong aman; jadwal demo memakai fixture lokal.
- [x] Toolchain Android diselaraskan ke template Flutter 3.50.2: AGP `9.3.1`, Gradle `9.5.0`, Kotlin `2.4.20`.
- [x] APK debug akhir terbuat; `unzip -t` menyatakan arsip valid.
- [ ] `flutter analyze` menyisakan 22 info deprecasi import `package:flutter/material.dart` (Flutter 3.50.2); bukan warning/error.
- [x] Audit read-only Supabase production menemukan grant `EXECUTE` `anon` berlebih pada `register_login_failure(text)` dan `clear_login_failures(text)`, sehingga anon bisa mengubah status lockout login; helper RLS lain juga punya grant anon yang tidak diperlukan. Dibuat migrasi least-privilege `supabase/migrations/20261216000100_restrict_anonymous_function_execution.sql` dan koreksi `database/schema.sql`.
- [x] Migrasi ACL `20261216000100` remote-applied; verifikasi `anon_execute=false` untuk `register_login_failure` dan `clear_login_failures`; ACL helper RLS: anon false, authenticated true; service_role tetap bisa menjalankan login throttle.
- [ ] Integration test runtime masih perlu Supabase lokal/staging: Docker/Podman tidak terpasang; satu-satunya hosted branch adalah production. User hanya menyetujui opsi tanpa biaya, jadi preview branch berbayar tidak dibuat.

## Catatan progres

| Tanggal | Tahap | Perubahan/hasil | Bukti verifikasi | Sisa/blocker |
|---|---|---|---|---|
| 2026-12-16 | Tahap 1 / 2 berjalan | APK debug dibuat; audit read-only menemukan grant function `anon` berlebih; perubahan least-privilege disiapkan lokal. | Test: 3 lulus; analyzer: 0 warning/error (22 info); APK `app-debug.apk` arsip valid; remote: 15 tabel RLS aktif, migrasi `20261202000000` tercatat. ACL remote: `anon` dapat menjalankan `register_login_failure`/`clear_login_failures`. | Test autentikasi/routing belum ada; APK belum diuji instalasi; migrasi grant belum diterapkan ke production; staging belum tersedia/terverifikasi.
