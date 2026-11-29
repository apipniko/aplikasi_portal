-- Jalankan hanya setelah admin dibuat melalui Supabase Auth.
-- Ganti kedua nilai placeholder sebelum mengeksekusi.
insert into public.profiles (id, full_name, identity_number, role, status, email)
select id, 'Administrator Portal', 'GANTI_NOMOR_IDENTITAS_ADMIN', 'admin', 'aktif', email
from auth.users
where lower(email) = lower('GANTI_EMAIL_ADMIN')
on conflict (id) do update set
  role = 'admin',
  status = 'aktif',
  updated_at = now();
