# Portal Akademik SD Muhammadiyah Tamantirto

Portal akademik dan pembelajaran untuk siswa, guru, dan admin sekolah. Aplikasi Flutter menyediakan jadwal, materi, tugas, pengumpulan jawaban, nilai, dan pengumuman. Halaman admin web mengelola akun serta data akademik melalui Supabase.

## Struktur utama

- `lib/` — aplikasi Flutter siswa dan guru.
- `web/admin/` — konsol admin web.
- `database/schema.sql` — skema PostgreSQL, RLS, dan kebijakan berkas Supabase Storage.
- `database/migrations/` — migrasi untuk proyek yang telah memakai skema sebelumnya.
- `supabase/functions/` — Edge Functions untuk login identitas dan administrasi akun.
- `PRD_Portal_Akademik.md` — kebutuhan produk dan daftar keputusan yang perlu divalidasi.

## Menjalankan aplikasi Flutter

1. Pasang Flutter dan jalankan `flutter pub get`.
2. Siapkan proyek Supabase mengikuti [panduan database](database/README.md).
3. Jalankan aplikasi dengan URL dan publishable key proyek:

```powershell
flutter run --dart-define=SUPABASE_URL=https://PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

Mode demo tanpa backend hanya aktif bila build dijalankan dengan `--dart-define=DEMO_MODE=true`. Jangan gunakan mode demo untuk data sekolah.

## Menjalankan admin web

Salin `web/admin/backend-config.example.js` menjadi `web/admin/backend-config.js`, isi URL dan publishable key, lalu sajikan folder `web/` di host web. Admin tersedia pada `/admin/`. Detail deploy Edge Functions dan setup admin awal ada di [database/README.md](database/README.md).

Publishable key boleh berada di klien karena akses dibatasi melalui RLS. Jangan pernah menaruh service-role key atau secret key di Flutter, browser, atau repositori.

## Persiapan rilis dan operasi

Gate Android signing, deploy, backup/restore, dan rollback ada di [docs/RELEASE_OPERATIONS.md](docs/RELEASE_OPERATIONS.md). APK release yang memakai debug signing bukan artefak distribusi.

## Status kesiapan

Backend Supabase dan alur inti sudah tersedia, tetapi proyek masih memerlukan validasi data sekolah, uji integrasi dan akses berbasis peran, serta konfigurasi signing Android sebelum distribusi produksi. Data pada mode demo adalah contoh dan bukan data resmi.

## Pemeriksaan kode

```powershell
flutter analyze
flutter test
```
