# Database portal

`schema.sql` adalah skema awal untuk **Supabase (PostgreSQL + Supabase Auth)**. Profil aplikasi memakai `auth.users` sebagai sumber identitas login; PIN atau kata sandi tidak disimpan pada tabel `profiles`.

## Menyiapkan proyek

1. Buat proyek Supabase untuk lingkungan pengembangan.
2. Jalankan `schema.sql` lewat SQL Editor pada proyek kosong.
3. Buat akun admin awal melalui Supabase Auth dan jalankan SQL bootstrap pada `bootstrap_admin.sql` dengan email akun tersebut.
4. Deploy Edge Functions dari folder `supabase/functions` dengan Supabase CLI.
5. Simpan URL proyek dan publishable key di konfigurasi klien publik. Jangan pernah menaruh service-role/secret key di Flutter, halaman web, atau repositori.

Skema tidak membuat akun admin awal dan tidak mengimpor angka atau identitas dari prototipe. Buat akun admin awal lewat Supabase Auth, masukkan profilnya dengan SQL yang dijalankan pengelola proyek, lalu verifikasi hak `admin` sebelum akun dapat mengelola data. Admin selanjutnya dapat membuat akun dari halaman web melalui fungsi server.

Untuk proyek yang sudah memakai skema sebelumnya, jalankan migrasi dari SQL Editor secara berurutan: `migrations/20261130_allow_enrollment_history.sql`, `migrations/20261130_atomic_student_enrollment_move.sql`, `migrations/20261130_atomic_homeroom_assignment.sql`, `migrations/20261130_sync_student_placement_label.sql`, `migrations/20261130_enforce_assignment_deadline.sql`, `migrations/20261130_remove_staff_role.sql`, lalu `migrations/20261202_allow_scheduled_teacher_assignment_insert.sql`. Jika migrasi riwayat sudah pernah dijalankan, jalankan migrasi yang belum diterapkan. Migrasi ini mengizinkan guru yang tercatat pada jadwal kelas untuk menerbitkan tugas ke kelas tersebut. Setelah itu jalankan `supabase/migrations/20261216000100_restrict_anonymous_function_execution.sql` dan `migrations/20261228_harden_access_and_integrity.sql` (isinya sama dengan berkas `20261228000000` di `supabase/migrations`).

### Urutan pembaruan 2026-12-28

1. Cadangkan database, lalu terapkan migrasi `20261228` di staging sebelum production.
2. Deploy `identity-sign-in` dan `admin-users` bersamaan. Jangan kembalikan `identity-sign-in` ke versi lama setelah langkah 4, karena versi lama tidak mengenali email internal acak.
3. Unggah ulang folder `web/admin/`, termasuk berkas baru `user-import.js`.
4. Di halaman admin, tekan **Amankan akun lama** satu kali.
5. Bangun dan bagikan aplikasi baru. Aplikasi lama tetap dapat dipakai siswa dan guru, tetapi nama guru tampil sebagai "Guru pengampu" sampai diperbarui.

## Halaman admin

Buka `web/admin/index.html` melalui server web sebagai `/admin/`. Salin `web/admin/backend-config.example.js` menjadi `web/admin/backend-config.js`, lalu isi URL dan publishable key proyek. Setelah konfigurasi tersedia, halaman meminta login admin, membaca profil dari PostgreSQL, dan menjalankan tambah/edit/nonaktif/reset sandi melalui fungsi server. Tanpa konfigurasi, halaman beroperasi sebagai pratinjau data browser saja.

Baris awal di halaman hanya data contoh untuk menampilkan desain. Hapus data contoh pada browser sebelum demo dengan menghapus key `madani_admin_users_v1` dari `localStorage`.

## Deploy dan jalankan

1. Pada proyek baru, salin `schema.sql` ke SQL Editor Supabase dan jalankan sekali. Pada proyek lama, ikuti urutan migrasi di atas.
2. Buat admin Auth dengan email sekolah, lalu jalankan `bootstrap_admin.sql` setelah mengganti placeholder email dan nomor identitas.
3. Jalankan `supabase login`, `supabase link --project-ref PROJECT_REF`, lalu `supabase functions deploy admin-users` dan `supabase functions deploy identity-sign-in` dari root repo. Edge Functions memakai URL dan key yang disediakan otomatis oleh Supabase; kode juga mendukung variabel key legacy.
4. Siapkan Flutter dengan `flutter run --dart-define=SUPABASE_URL=https://PROJECT_REF.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...`.
5. Untuk web admin, salin config contoh seperti dijelaskan di atas dan sajikan folder `web/` pada host yang sama agar `/admin/` tersedia.

Untuk pengembangan lokal, salin `supabase/functions/.env.example` menjadi `supabase/functions/.env`, isi URL dan key proyek lokal, lalu jalankan `supabase functions serve admin-users --env-file supabase/functions/.env` atau `supabase functions serve identity-sign-in --env-file supabase/functions/.env`. File `.env` diabaikan Git; jangan pernah menaruh secret/service-role key di file Flutter atau web admin.

Fungsi `identity-sign-in` menerima NISN/NIP/NBM dan PIN/kata sandi, lalu mengembalikan sesi Auth Supabase. Email internal Auth berupa nilai acak yang hanya diketahui server, sehingga login langsung ke endpoint Auth tidak dapat melewati batas percobaan. Fungsi ini membatasi percobaan gagal menjadi delapan kali per 15 menit per identitas. Akun admin awal harus memiliki email sekolah karena admin web masuk memakai email dan kata sandi. Saat admin membuat akun siswa, isi rombel aktif pada kolom penempatan (misalnya `Kelas 4A`) agar enrollment kelas dibuat. Penempatan guru seperti `Wali Kelas 4A` mengaitkan guru sebagai wali kelas.

Aturan RLS pada skema membatasi jadwal, materi, tugas, pengumpulan, nilai, dan pengumuman menurut rombel serta peran. Akses data siswa dan guru dari Flutter tersedia lewat `lib/data/portal_repository.dart`; dashboard dan layar data utama memakai Supabase saat sesi backend aktif. Setelah konfigurasi web admin tersedia, bagian **Data Akademik** dapat dipakai admin untuk menambah dan mengelola tahun ajaran, semester, rombel, ruang, dan entri jadwal. Penghapusan yang masih terhubung ke data lain ditolak oleh kendala database. Siapkan tahun ajaran dan semester terlebih dahulu sebelum membuat akun guru pengampu atau menerbitkan tugas. Terapkan `schema.sql` terbaru pada proyek baru sebelum deploy fungsi admin.
