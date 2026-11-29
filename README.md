# apk_sd_muh_tamantirto

A new Flutter project.

## Backend Supabase

Fondasi backend memakai Supabase Auth, PostgreSQL, Row Level Security, dan Edge Functions.

- Skema database dan setup admin: [database/README.md](database/README.md)
- Skema PostgreSQL: [database/schema.sql](database/schema.sql)
- Fungsi server: `supabase/functions/`
- Halaman admin web: sajikan `web/` agar tersedia di `/admin/`

Jalankan `flutter pub get`, kemudian jalankan aplikasi dengan URL proyek dan publishable key:

```powershell
flutter run --dart-define=SUPABASE_URL=https://PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...
```

Jangan masukkan service-role atau secret key ke aplikasi klien. Login admin web memakai email dan kata sandi; login siswa/guru memakai nomor identitas dan PIN/kata sandi melalui Edge Function.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
