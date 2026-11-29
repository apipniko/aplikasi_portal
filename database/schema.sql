-- Skema awal PostgreSQL untuk Portal Akademik SD Muhammadiyah Tamantirto.
-- Jalankan di database baru setelah meninjau kebijakan akses dan retensi sekolah.
-- Kredensial login dikelola oleh layanan autentikasi; jangan simpan PIN/kata sandi mentah.

create extension if not exists pgcrypto;

create type public.portal_role as enum ('siswa', 'guru', 'staf', 'admin');
create type public.account_status as enum ('aktif', 'nonaktif', 'terkunci');
create type public.term_period as enum ('ganjil', 'genap');
create type public.assignment_status as enum ('draft', 'terbit', 'ditutup');
create type public.submission_status as enum ('draf', 'terkirim', 'dinilai', 'perlu_revisi');

create table public.academic_years (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  is_current boolean not null default false,
  created_at timestamptz not null default now()
);
create unique index academic_years_one_current on public.academic_years (is_current) where is_current;

create table public.terms (
  id uuid primary key default gen_random_uuid(),
  academic_year_id uuid not null references public.academic_years(id) on delete restrict,
  period public.term_period not null,
  starts_on date,
  ends_on date,
  unique (academic_year_id, period),
  check (ends_on is null or starts_on is null or ends_on >= starts_on)
);

create table public.classrooms (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  grade smallint not null check (grade between 1 and 6),
  section text not null default 'A',
  school_year_id uuid not null references public.academic_years(id) on delete restrict,
  homeroom_teacher_id uuid,
  created_at timestamptz not null default now(),
  unique (school_year_id, grade, section)
);

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  identity_number text not null unique,
  role public.portal_role not null,
  status public.account_status not null default 'aktif',
  assignment_label text,
  email text,
  phone text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  last_sign_in_at timestamptz
);

alter table public.classrooms
  add constraint classrooms_homeroom_teacher_fk foreign key (homeroom_teacher_id)
  references public.profiles(id) on delete set null;

create table public.student_enrollments (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete cascade,
  classroom_id uuid not null references public.classrooms(id) on delete restrict,
  enrolled_at date not null default current_date,
  ended_at date,
  check (ended_at is null or ended_at >= enrolled_at),
  unique (student_id, classroom_id)
);
create unique index student_one_current_classroom on public.student_enrollments(student_id) where ended_at is null;

create table public.teacher_assignments (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references public.profiles(id) on delete cascade,
  classroom_id uuid not null references public.classrooms(id) on delete cascade,
  subject_name text not null,
  unique (teacher_id, classroom_id, subject_name)
);

create table public.rooms (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  capacity integer check (capacity is null or capacity > 0),
  notes text
);

create table public.schedule_entries (
  id uuid primary key default gen_random_uuid(),
  term_id uuid not null references public.terms(id) on delete cascade,
  classroom_id uuid not null references public.classrooms(id) on delete cascade,
  teacher_id uuid references public.profiles(id) on delete set null,
  room_id uuid references public.rooms(id) on delete set null,
  subject_name text not null,
  weekday smallint not null check (weekday between 1 and 6),
  starts_at time not null,
  ends_at time not null,
  check (ends_at > starts_at)
);

create table public.materials (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references public.profiles(id) on delete restrict,
  classroom_id uuid not null references public.classrooms(id) on delete cascade,
  subject_name text not null,
  title text not null,
  description text not null default '',
  file_path text,
  published_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.assignments (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references public.profiles(id) on delete restrict,
  classroom_id uuid not null references public.classrooms(id) on delete cascade,
  subject_name text not null,
  title text not null,
  instructions text not null,
  due_at timestamptz,
  status public.assignment_status not null default 'draft',
  created_at timestamptz not null default now()
);

create table public.submissions (
  id uuid primary key default gen_random_uuid(),
  assignment_id uuid not null references public.assignments(id) on delete cascade,
  student_id uuid not null references public.profiles(id) on delete cascade,
  answer_text text,
  file_path text,
  status public.submission_status not null default 'draf',
  score numeric(5,2) check (score is null or score between 0 and 100),
  feedback text,
  submitted_at timestamptz,
  graded_by uuid references public.profiles(id) on delete set null,
  graded_at timestamptz,
  unique (assignment_id, student_id)
);

create table public.grades (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete cascade,
  teacher_id uuid not null references public.profiles(id) on delete restrict,
  classroom_id uuid not null references public.classrooms(id) on delete cascade,
  term_id uuid not null references public.terms(id) on delete cascade,
  subject_name text not null,
  assessment_name text not null,
  score numeric(5,2) not null check (score between 0 and 100),
  published_at timestamptz,
  created_at timestamptz not null default now(),
  unique (student_id, term_id, subject_name, assessment_name)
);

create table public.announcements (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles(id) on delete restrict,
  title text not null,
  body text not null,
  audience_classroom_id uuid references public.classrooms(id) on delete cascade,
  published_at timestamptz,
  expires_at timestamptz,
  created_at timestamptz not null default now(),
  check (expires_at is null or published_at is null or expires_at >= published_at)
);

create table public.audit_logs (
  id bigint generated always as identity primary key,
  actor_id uuid references public.profiles(id) on delete set null,
  action text not null,
  entity_type text not null,
  entity_id text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

-- Store only a one-way hash of a normalized login identity for throttling.
create table public.login_attempt_limits (
  identity_hash text primary key check (identity_hash ~ '^[a-f0-9]{64}$'),
  attempts integer not null default 0 check (attempts >= 0),
  window_started_at timestamptz not null default now(),
  locked_until timestamptz
);

create index profiles_role_status_idx on public.profiles(role, status);
create index enrollments_classroom_idx on public.student_enrollments(classroom_id) where ended_at is null;
create index schedule_class_day_idx on public.schedule_entries(classroom_id, weekday, starts_at);
create index materials_class_published_idx on public.materials(classroom_id, published_at desc);
create index assignments_class_due_idx on public.assignments(classroom_id, due_at);
create index submissions_assignment_idx on public.submissions(assignment_id, status);
create index grades_student_term_idx on public.grades(student_id, term_id);
create index announcements_published_idx on public.announcements(published_at desc);
create index audit_logs_entity_idx on public.audit_logs(entity_type, entity_id, created_at desc);

-- Row Level Security is enabled by default for every application table.
alter table public.academic_years enable row level security;
alter table public.terms enable row level security;
alter table public.classrooms enable row level security;
alter table public.profiles enable row level security;
alter table public.student_enrollments enable row level security;
alter table public.teacher_assignments enable row level security;
alter table public.rooms enable row level security;
alter table public.schedule_entries enable row level security;
alter table public.materials enable row level security;
alter table public.assignments enable row level security;
alter table public.submissions enable row level security;
alter table public.grades enable row level security;
alter table public.announcements enable row level security;
alter table public.audit_logs enable row level security;
alter table public.login_attempt_limits enable row level security;

-- This helper avoids recursive evaluation of the profiles RLS policy. The
-- function owner must be a trusted database role that can bypass table RLS.
create or replace function public.is_portal_admin()
returns boolean
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin' and status = 'aktif'
  );
$$;
revoke all on function public.is_portal_admin() from public;
grant execute on function public.is_portal_admin() to authenticated;

create or replace function public.register_login_failure(p_identity_hash text)
returns timestamptz
language plpgsql
security definer
set search_path = public
set row_security = off
as $$
declare
  result timestamptz;
begin
  insert into public.login_attempt_limits(identity_hash, attempts, window_started_at, locked_until)
  values (p_identity_hash, 1, now(), null)
  on conflict (identity_hash) do update set
    attempts = case
      when login_attempt_limits.window_started_at < now() - interval '15 minutes' then 1
      else login_attempt_limits.attempts + 1
    end,
    window_started_at = case
      when login_attempt_limits.window_started_at < now() - interval '15 minutes' then now()
      else login_attempt_limits.window_started_at
    end,
    locked_until = case
      when login_attempt_limits.window_started_at < now() - interval '15 minutes' then null
      when login_attempt_limits.attempts + 1 >= 8 then now() + interval '15 minutes'
      else login_attempt_limits.locked_until
    end
  returning login_attempt_limits.locked_until into result;
  return result;
end;
$$;

create or replace function public.clear_login_failures(p_identity_hash text)
returns void
language sql
security definer
set search_path = public
set row_security = off
as $$
  delete from public.login_attempt_limits where identity_hash = p_identity_hash;
$$;

revoke all on function public.register_login_failure(text) from public;
revoke all on function public.clear_login_failures(text) from public;
grant execute on function public.register_login_failure(text) to service_role;
grant execute on function public.clear_login_failures(text) to service_role;

-- Admin console access. Add the student/teacher policies after their precise
-- class and ownership rules have been reviewed; these policies do not grant
-- broad access to non-admin accounts.
create policy profiles_admin_all on public.profiles
  for all to authenticated
  using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy profiles_self_read on public.profiles
  for select to authenticated using (id = auth.uid());

create policy academic_years_admin_all on public.academic_years
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy terms_admin_all on public.terms
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy classrooms_admin_all on public.classrooms
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy enrollments_admin_all on public.student_enrollments
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy teacher_assignments_admin_all on public.teacher_assignments
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy rooms_admin_all on public.rooms
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy schedule_entries_admin_all on public.schedule_entries
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy materials_admin_all on public.materials
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy assignments_admin_all on public.assignments
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy submissions_admin_all on public.submissions
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy grades_admin_all on public.grades
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy announcements_admin_all on public.announcements
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy audit_logs_admin_read on public.audit_logs
  for select to authenticated using (public.is_portal_admin());
