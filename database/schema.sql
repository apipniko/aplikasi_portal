-- Skema awal PostgreSQL untuk Portal Akademik SD Muhammadiyah Tamantirto.
-- Jalankan di database baru setelah meninjau kebijakan akses dan retensi sekolah.
-- Kredensial login dikelola oleh layanan autentikasi; jangan simpan PIN/kata sandi mentah.

create extension if not exists pgcrypto;

create type public.portal_role as enum ('siswa', 'guru', 'admin');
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

create or replace function public.admin_set_homeroom_teacher(
  p_teacher_id uuid,
  p_classroom_id uuid
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  assigned_teacher_id uuid;
begin
  if not exists (
    select 1 from public.profiles
    where id = p_teacher_id and role = 'guru'
  ) then
    raise exception 'Akun guru tidak ditemukan.' using errcode = '23514';
  end if;
  perform 1 from public.profiles where id = p_teacher_id for update;

  if p_classroom_id is not null then
    select homeroom_teacher_id into assigned_teacher_id
    from public.classrooms
    where id = p_classroom_id
    for update;
    if not found then
      raise exception 'Rombel tidak ditemukan.' using errcode = '23514';
    end if;
    if assigned_teacher_id is not null and assigned_teacher_id <> p_teacher_id then
      raise exception 'Rombel tersebut sudah memiliki wali kelas.' using errcode = '23514';
    end if;
  end if;

  update public.classrooms
  set homeroom_teacher_id = null
  where homeroom_teacher_id = p_teacher_id
    and id is distinct from p_classroom_id;

  if p_classroom_id is not null then
    update public.classrooms
    set homeroom_teacher_id = p_teacher_id
    where id = p_classroom_id;
  end if;
end;
$$;

revoke all on function public.admin_set_homeroom_teacher(uuid, uuid) from public, anon, authenticated;
grant execute on function public.admin_set_homeroom_teacher(uuid, uuid) to service_role;

create table public.student_enrollments (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete cascade,
  classroom_id uuid not null references public.classrooms(id) on delete restrict,
  enrolled_at date not null default current_date,
  ended_at date,
  check (ended_at is null or ended_at >= enrolled_at)
);
create unique index student_one_current_classroom on public.student_enrollments(student_id) where ended_at is null;

create or replace function public.admin_move_student_enrollment(
  p_student_id uuid,
  p_classroom_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  current_enrollment public.student_enrollments%rowtype;
  new_enrollment_id uuid;
  target_classroom_name text;
begin
  if not exists (
    select 1 from public.profiles
    where id = p_student_id and role = 'siswa'
  ) then
    raise exception 'Akun siswa tidak ditemukan.' using errcode = '23514';
  end if;
  select name into target_classroom_name
  from public.classrooms where id = p_classroom_id;
  if not found then
    raise exception 'Rombel tidak ditemukan.' using errcode = '23514';
  end if;

  select * into current_enrollment
  from public.student_enrollments
  where student_id = p_student_id and ended_at is null
  for update;

  if found and current_enrollment.classroom_id = p_classroom_id then
    update public.profiles
    set assignment_label = target_classroom_name
    where id = p_student_id;
    return current_enrollment.id;
  end if;
  if found then
    update public.student_enrollments
    set ended_at = current_date
    where id = current_enrollment.id;
  end if;

  insert into public.student_enrollments(student_id, classroom_id)
  values (p_student_id, p_classroom_id)
  returning id into new_enrollment_id;
  update public.profiles
  set assignment_label = target_classroom_name
  where id = p_student_id;
  return new_enrollment_id;
end;
$$;

revoke all on function public.admin_move_student_enrollment(uuid, uuid) from public, anon, authenticated;
grant execute on function public.admin_move_student_enrollment(uuid, uuid) to service_role;

create table public.teacher_assignments (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references public.profiles(id) on delete cascade,
  classroom_id uuid not null references public.classrooms(id) on delete cascade,
  term_id uuid not null references public.terms(id) on delete restrict,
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
  term_id uuid not null references public.terms(id) on delete restrict,
  subject_name text not null,
  title text not null,
  category text not null default 'Tugas Formatif',
  weight smallint not null default 20 check (weight between 0 and 100),
  instructions text not null,
  due_at timestamptz,
  allow_late boolean not null default false,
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
  updated_at timestamptz not null default now(),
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
revoke all on function public.is_portal_admin() from public, anon;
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

revoke all on function public.register_login_failure(text) from public, anon, authenticated;
revoke all on function public.clear_login_failures(text) from public, anon, authenticated;
grant execute on function public.register_login_failure(text) to service_role;
grant execute on function public.clear_login_failures(text) to service_role;

create or replace function public.is_enrolled_student(p_classroom_id uuid)
returns boolean language sql stable security definer
set search_path = public set row_security = off
as $$
  select exists (
    select 1 from public.student_enrollments e
    join public.profiles p on p.id = e.student_id
    where e.student_id = auth.uid() and p.role = 'siswa' and p.status = 'aktif'
      and e.classroom_id = p_classroom_id and e.ended_at is null
  );
$$;

create or replace function public.is_assigned_teacher(p_classroom_id uuid)
returns boolean language sql stable security definer
set search_path = public set row_security = off
as $$
  select exists (
    select 1 from public.teacher_assignments ta
    join public.profiles p on p.id = ta.teacher_id
    where ta.teacher_id = auth.uid() and p.role = 'guru' and p.status = 'aktif'
      and ta.classroom_id = p_classroom_id
  ) or exists (
    select 1 from public.classrooms c
    join public.profiles p on p.id = c.homeroom_teacher_id
    where c.id = p_classroom_id and c.homeroom_teacher_id = auth.uid()
      and p.role = 'guru' and p.status = 'aktif'
  );
$$;

create or replace function public.can_access_classroom(p_classroom_id uuid)
returns boolean language sql stable security definer
set search_path = public set row_security = off
as $$
  select public.is_portal_admin()
    or public.is_assigned_teacher(p_classroom_id)
    or public.is_enrolled_student(p_classroom_id);
$$;

create or replace function public.can_access_assignment(p_assignment_id uuid)
returns boolean language sql stable security definer
set search_path = public set row_security = off
as $$
  select exists (
    select 1 from public.assignments a
    where a.id = p_assignment_id
      and (public.is_portal_admin()
        or public.is_assigned_teacher(a.classroom_id)
        or public.is_enrolled_student(a.classroom_id))
  );
$$;

create or replace function public.can_manage_assignment(p_assignment_id uuid)
returns boolean language sql stable security definer
set search_path = public set row_security = off
as $$
  select exists (
    select 1 from public.assignments a
    where a.id = p_assignment_id
      and (public.is_portal_admin() or public.is_assigned_teacher(a.classroom_id))
  );
$$;

create or replace function public.can_grade_submission(p_assignment_id uuid, p_student_id uuid)
returns boolean language sql stable security definer
set search_path = public set row_security = off
as $$
  select exists (
    select 1 from public.assignments a
    join public.student_enrollments e on e.classroom_id = a.classroom_id
    where a.id = p_assignment_id and e.student_id = p_student_id and e.ended_at is null
      and (public.is_portal_admin() or public.is_assigned_teacher(a.classroom_id))
  );
$$;

create or replace function public.current_portal_role()
returns public.portal_role language sql stable security definer
set search_path = public set row_security = off
as $$
  select role from public.profiles
  where id = auth.uid() and status = 'aktif'
  limit 1;
$$;

create or replace function public.guard_submission_changes()
returns trigger language plpgsql security definer
set search_path = public set row_security = off
as $$
declare
  actor_role public.portal_role := public.current_portal_role();
begin
  if actor_role = 'siswa' then
    if tg_op = 'INSERT' then
      new.score := null;
      new.feedback := null;
      new.graded_by := null;
      new.graded_at := null;
      if new.status not in ('draf', 'terkirim') then
        raise exception 'Status pengumpulan tidak valid.' using errcode = '42501';
      end if;
      if new.status = 'terkirim' and exists (
        select 1 from public.assignments a
        where a.id = new.assignment_id
          and not a.allow_late
          and a.due_at is not null
          and now() > a.due_at
      ) then
        raise exception 'Tenggat tugas sudah lewat dan pengumpulan terlambat tidak diizinkan.'
          using errcode = '23514';
      end if;
      new.submitted_at := case when new.status = 'terkirim' then now() else null end;
    else
      if old.student_id <> auth.uid()
        or old.status not in ('draf', 'perlu_revisi')
        or new.student_id <> old.student_id
        or new.assignment_id <> old.assignment_id then
        raise exception 'Pengumpulan ini tidak dapat diubah.' using errcode = '42501';
      end if;
      if (old.status = 'draf' and new.status not in ('draf', 'terkirim'))
        or (old.status = 'perlu_revisi' and new.status not in ('perlu_revisi', 'terkirim')) then
        raise exception 'Perubahan status tidak valid.' using errcode = '42501';
      end if;
      if new.status = 'terkirim' and exists (
        select 1 from public.assignments a
        where a.id = new.assignment_id
          and not a.allow_late
          and a.due_at is not null
          and now() > a.due_at
      ) then
        raise exception 'Tenggat tugas sudah lewat dan pengumpulan terlambat tidak diizinkan.'
          using errcode = '23514';
      end if;
      new.score := old.score;
      new.feedback := old.feedback;
      new.graded_by := old.graded_by;
      new.graded_at := old.graded_at;
      new.submitted_at := case when new.status = 'terkirim' then now() else null end;
    end if;
  elsif actor_role = 'guru' then
    if tg_op = 'UPDATE' and (new.student_id <> old.student_id or new.assignment_id <> old.assignment_id) then
      raise exception 'Identitas pengumpulan tidak dapat diubah.' using errcode = '42501';
    end if;
    if new.status = 'dinilai' then
      new.graded_by := auth.uid();
      new.graded_at := now();
    end if;
  end if;
  return new;
end;
$$;

create trigger submissions_guard_changes
before insert or update on public.submissions
for each row execute function public.guard_submission_changes();

create or replace function public.set_submission_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

create trigger submissions_set_updated_at
before update on public.submissions
for each row execute function public.set_submission_updated_at();

revoke all on function public.is_enrolled_student(uuid) from public, anon;
revoke all on function public.is_assigned_teacher(uuid) from public, anon;
revoke all on function public.can_access_classroom(uuid) from public, anon;
revoke all on function public.can_access_assignment(uuid) from public, anon;
revoke all on function public.can_manage_assignment(uuid) from public, anon;
revoke all on function public.can_grade_submission(uuid, uuid) from public, anon;
revoke all on function public.current_portal_role() from public, anon;
grant execute on function public.is_enrolled_student(uuid) to authenticated;
grant execute on function public.is_assigned_teacher(uuid) to authenticated;
grant execute on function public.can_access_classroom(uuid) to authenticated;
grant execute on function public.can_access_assignment(uuid) to authenticated;
grant execute on function public.can_manage_assignment(uuid) to authenticated;
grant execute on function public.can_grade_submission(uuid, uuid) to authenticated;
grant execute on function public.current_portal_role() to authenticated;

create or replace function public.try_uuid(value text)
returns uuid language plpgsql immutable
set search_path = pg_catalog
as $$
begin
  return value::uuid;
exception when invalid_text_representation then
  return null;
end;
$$;
revoke all on function public.try_uuid(text) from public, anon;
grant execute on function public.try_uuid(text) to authenticated;

-- Admin console access plus class-scoped student, teacher, and parent-facing data.
create policy profiles_admin_all on public.profiles
  for all to authenticated
  using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy profiles_self_read on public.profiles
  for select to authenticated using (id = auth.uid());
create policy profiles_teacher_student_read on public.profiles
  for select to authenticated using (
    role = 'siswa' and exists (
      select 1 from public.student_enrollments e
      where e.student_id = profiles.id and e.ended_at is null
        and public.is_assigned_teacher(e.classroom_id)
    )
    or (role = 'siswa' and exists (
      select 1 from public.classrooms c
      join public.student_enrollments e on e.classroom_id = c.id
      where e.student_id = profiles.id and e.ended_at is null
        and c.homeroom_teacher_id = auth.uid()
    ))
  );
create policy profiles_class_teacher_read on public.profiles
  for select to authenticated using (
    role = 'guru' and (
      exists (select 1 from public.teacher_assignments ta
        where ta.teacher_id = profiles.id and public.is_enrolled_student(ta.classroom_id))
      or exists (select 1 from public.classrooms c
        where c.homeroom_teacher_id = profiles.id and public.is_enrolled_student(c.id))
    )
  );

create policy academic_years_admin_all on public.academic_years
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy terms_admin_all on public.terms
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy classrooms_admin_all on public.classrooms
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy classrooms_member_read on public.classrooms
  for select to authenticated using (public.can_access_classroom(id));
create policy enrollments_admin_all on public.student_enrollments
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy enrollments_student_read on public.student_enrollments
  for select to authenticated using (
    student_id = auth.uid() and public.is_enrolled_student(classroom_id)
  );
create policy enrollments_teacher_read on public.student_enrollments
  for select to authenticated using (public.is_assigned_teacher(classroom_id));
create policy teacher_assignments_admin_all on public.teacher_assignments
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy teacher_assignments_member_read on public.teacher_assignments
  for select to authenticated using (
    public.is_assigned_teacher(classroom_id) or public.is_enrolled_student(classroom_id)
  );
create policy rooms_admin_all on public.rooms
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy rooms_member_read on public.rooms
  for select to authenticated using (true);
create policy schedule_entries_admin_all on public.schedule_entries
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy schedule_entries_member_read on public.schedule_entries
  for select to authenticated using (public.can_access_classroom(classroom_id));
create policy materials_admin_all on public.materials
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy materials_member_read on public.materials
  for select to authenticated using (
    public.can_access_classroom(classroom_id)
    and (published_at is not null or public.is_assigned_teacher(classroom_id))
  );
create policy materials_teacher_insert on public.materials
  for insert to authenticated with check (
    teacher_id = auth.uid() and public.is_assigned_teacher(classroom_id)
  );
create policy materials_teacher_update on public.materials
  for update to authenticated using (
    teacher_id = auth.uid() and public.is_assigned_teacher(classroom_id)
  ) with check (teacher_id = auth.uid() and public.is_assigned_teacher(classroom_id));
create policy materials_teacher_delete on public.materials
  for delete to authenticated using (
    teacher_id = auth.uid() and public.is_assigned_teacher(classroom_id)
  );
create policy assignments_admin_all on public.assignments
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy assignments_member_read on public.assignments
  for select to authenticated using (
    public.can_access_classroom(classroom_id)
    and (status = 'terbit' or public.is_assigned_teacher(classroom_id))
  );
create policy assignments_teacher_insert on public.assignments
  for insert to authenticated with check (
    teacher_id = auth.uid() and public.is_assigned_teacher(classroom_id)
  );
create policy assignments_teacher_update on public.assignments
  for update to authenticated using (
    teacher_id = auth.uid() and public.is_assigned_teacher(classroom_id)
  ) with check (teacher_id = auth.uid() and public.is_assigned_teacher(classroom_id));
create policy submissions_admin_all on public.submissions
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy submissions_student_read on public.submissions
  for select to authenticated using (
    student_id = auth.uid() and public.current_portal_role() = 'siswa'
  );
create policy submissions_student_insert on public.submissions
  for insert to authenticated with check (
    student_id = auth.uid() and public.current_portal_role() = 'siswa'
      and public.can_access_assignment(assignment_id)
  );
create policy submissions_student_update on public.submissions
  for update to authenticated using (
    student_id = auth.uid() and status in ('draf', 'perlu_revisi')
  ) with check (
    student_id = auth.uid() and status in ('draf', 'terkirim', 'perlu_revisi')
      and public.can_access_assignment(assignment_id)
  );
create policy submissions_teacher_read on public.submissions
  for select to authenticated using (
    public.can_grade_submission(assignment_id, student_id)
  );
create policy submissions_teacher_update on public.submissions
  for update to authenticated using (public.can_grade_submission(assignment_id, student_id))
  with check (public.can_grade_submission(assignment_id, student_id));
create policy grades_admin_all on public.grades
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy grades_student_read on public.grades
  for select to authenticated using (
    student_id = auth.uid() and published_at is not null
      and public.current_portal_role() = 'siswa'
  );
create policy grades_teacher_read on public.grades
  for select to authenticated using (public.is_assigned_teacher(classroom_id));
create policy grades_teacher_insert on public.grades
  for insert to authenticated with check (
    public.is_assigned_teacher(classroom_id)
    and exists (select 1 from public.student_enrollments e
      where e.student_id = grades.student_id and e.classroom_id = grades.classroom_id
        and e.ended_at is null)
  );
create policy grades_teacher_update on public.grades
  for update to authenticated using (public.is_assigned_teacher(classroom_id))
  with check (
    public.is_assigned_teacher(classroom_id)
    and exists (select 1 from public.student_enrollments e
      where e.student_id = grades.student_id and e.classroom_id = grades.classroom_id
        and e.ended_at is null)
  );
create policy announcements_admin_all on public.announcements
  for all to authenticated using (public.is_portal_admin()) with check (public.is_portal_admin());
create policy announcements_member_read on public.announcements
  for select to authenticated using (
    published_at is not null and (audience_classroom_id is null
      or public.is_enrolled_student(audience_classroom_id)
      or public.is_assigned_teacher(audience_classroom_id))
  );
create policy announcements_teacher_write on public.announcements
  for all to authenticated using (
    author_id = auth.uid() and audience_classroom_id is not null
      and public.is_assigned_teacher(audience_classroom_id)
  ) with check (
    author_id = auth.uid() and audience_classroom_id is not null
      and public.is_assigned_teacher(audience_classroom_id)
  );
create policy audit_logs_admin_read on public.audit_logs
  for select to authenticated using (public.is_portal_admin());
create policy academic_years_authenticated_read on public.academic_years
  for select to authenticated using (true);
create policy terms_authenticated_read on public.terms
  for select to authenticated using (true);
create policy login_attempt_limits_admin_read on public.login_attempt_limits
  for select to authenticated using (public.is_portal_admin());

-- Private file buckets. Objects use the paths
-- materials/<classroom UUID>/<teacher UUID>/<file> and
-- submissions/<assignment UUID>/<student UUID>/<file>.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('portal-materials', 'portal-materials', false, 26214400,
   array['application/pdf','application/vnd.ms-powerpoint','application/vnd.openxmlformats-officedocument.presentationml.presentation','application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document','video/mp4','audio/mpeg','audio/mp4','image/jpeg','image/png']),
  ('portal-submissions', 'portal-submissions', false, 26214400,
   array['application/pdf','application/vnd.ms-powerpoint','application/vnd.openxmlformats-officedocument.presentationml.presentation','application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document','video/mp4','audio/mpeg','audio/mp4','image/jpeg','image/png'])
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

create policy portal_materials_read on storage.objects
  for select to authenticated using (
    bucket_id = 'portal-materials'
    and case when bucket_id = 'portal-materials'
      then public.can_access_classroom(public.try_uuid((storage.foldername(name))[1]))
      else false end
    and (public.is_portal_admin()
      or exists (select 1 from public.materials m
        where m.file_path = name and m.published_at is not null)
      or exists (select 1 from public.materials m
        where m.file_path = name and m.teacher_id = auth.uid()))
  );
create policy portal_materials_insert on storage.objects
  for insert to authenticated with check (
    bucket_id = 'portal-materials'
    and case when bucket_id = 'portal-materials'
      then public.is_assigned_teacher(public.try_uuid((storage.foldername(name))[1]))
        and (storage.foldername(name))[2] = auth.uid()::text
      else false end
  );
create policy portal_materials_update on storage.objects
  for update to authenticated using (
    bucket_id = 'portal-materials'
    and public.is_assigned_teacher(public.try_uuid((storage.foldername(name))[1]))
    and (storage.foldername(name))[2] = auth.uid()::text
  ) with check (
    bucket_id = 'portal-materials'
    and public.is_assigned_teacher(public.try_uuid((storage.foldername(name))[1]))
    and (storage.foldername(name))[2] = auth.uid()::text
  );
create policy portal_materials_delete on storage.objects
  for delete to authenticated using (
    bucket_id = 'portal-materials'
    and public.is_assigned_teacher(public.try_uuid((storage.foldername(name))[1]))
    and (storage.foldername(name))[2] = auth.uid()::text
  );

create policy portal_submissions_read on storage.objects
  for select to authenticated using (
    bucket_id = 'portal-submissions'
    and case when bucket_id = 'portal-submissions'
      then public.can_access_assignment(public.try_uuid((storage.foldername(name))[1]))
      else false end
    and ((storage.foldername(name))[2] = auth.uid()::text
      or public.can_manage_assignment(public.try_uuid((storage.foldername(name))[1])))
  );
create policy portal_submissions_insert on storage.objects
  for insert to authenticated with check (
    bucket_id = 'portal-submissions'
    and case when bucket_id = 'portal-submissions'
      then public.current_portal_role() = 'siswa'
        and public.can_access_assignment(public.try_uuid((storage.foldername(name))[1]))
        and (storage.foldername(name))[2] = auth.uid()::text
      else false end
  );
create policy portal_submissions_update on storage.objects
  for update to authenticated using (
    bucket_id = 'portal-submissions'
    and public.current_portal_role() = 'siswa'
    and public.can_access_assignment(public.try_uuid((storage.foldername(name))[1]))
    and (storage.foldername(name))[2] = auth.uid()::text
  ) with check (
    bucket_id = 'portal-submissions'
    and public.current_portal_role() = 'siswa'
    and public.can_access_assignment(public.try_uuid((storage.foldername(name))[1]))
    and (storage.foldername(name))[2] = auth.uid()::text
  );
create policy portal_submissions_delete on storage.objects
  for delete to authenticated using (
    bucket_id = 'portal-submissions'
    and public.current_portal_role() = 'siswa'
    and public.can_access_assignment(public.try_uuid((storage.foldername(name))[1]))
    and (storage.foldername(name))[2] = auth.uid()::text
  );

-- ===========================================================================
-- Pengetatan 2026-12-28. Isi bagian ini sama dengan
-- supabase/migrations/20261228000000_harden_access_and_integrity.sql.
-- ===========================================================================
-- Memperketat akses per mapel, mengunci kiriman siswa, dan menjaga konsistensi
-- jadwal, penugasan guru, serta tahun ajaran aktif. Aman dijalankan ulang.

-- ---------------------------------------------------------------------------
-- Kolom baru
-- ---------------------------------------------------------------------------
alter table public.assignments
  add column if not exists submission_formats text[] not null
    default '{foto,dokumen,audio,teks}';
alter table public.assignments
  drop constraint if exists assignments_submission_formats_valid;
alter table public.assignments
  add constraint assignments_submission_formats_valid check (
    cardinality(submission_formats) > 0
    and submission_formats <@ array['foto','dokumen','audio','teks']::text[]
  );

alter table public.grades
  add column if not exists assignment_id uuid
    references public.assignments(id) on delete set null;
alter table public.grades
  add column if not exists weight smallint not null default 20;
alter table public.grades drop constraint if exists grades_weight_valid;
alter table public.grades
  add constraint grades_weight_valid check (weight between 0 and 100);
create unique index if not exists grades_student_assignment_key
  on public.grades(student_id, assignment_id) where assignment_id is not null;
create index if not exists grades_assignment_idx on public.grades(assignment_id);
create index if not exists schedule_teacher_day_idx
  on public.schedule_entries(teacher_id, weekday, starts_at);

-- ---------------------------------------------------------------------------
-- Fungsi bantu RLS
-- ---------------------------------------------------------------------------
create or replace function public.is_scheduled_teacher(p_classroom_id uuid)
returns boolean language sql stable security definer
set search_path = public set row_security = off
as $$
  select exists (
    select 1 from public.schedule_entries s
    join public.profiles p on p.id = s.teacher_id
    where s.classroom_id = p_classroom_id and s.teacher_id = auth.uid()
      and p.role = 'guru' and p.status = 'aktif'
  );
$$;

create or replace function public.is_assigned_teacher(p_classroom_id uuid)
returns boolean language sql stable security definer
set search_path = public set row_security = off
as $$
  select exists (
    select 1 from public.teacher_assignments ta
    join public.profiles p on p.id = ta.teacher_id
    where ta.teacher_id = auth.uid() and p.role = 'guru' and p.status = 'aktif'
      and ta.classroom_id = p_classroom_id
  ) or exists (
    select 1 from public.classrooms c
    join public.profiles p on p.id = c.homeroom_teacher_id
    where c.id = p_classroom_id and c.homeroom_teacher_id = auth.uid()
      and p.role = 'guru' and p.status = 'aktif'
  ) or public.is_scheduled_teacher(p_classroom_id);
$$;

-- Wali kelas memegang seluruh mapel di rombelnya; guru lain hanya mapel yang
-- tercatat pada penugasan atau jadwalnya.
create or replace function public.teaches_subject(p_classroom_id uuid, p_subject text)
returns boolean language sql stable security definer
set search_path = public set row_security = off
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.role = 'guru' and p.status = 'aktif'
  ) and (
    exists (
      select 1 from public.classrooms c
      where c.id = p_classroom_id and c.homeroom_teacher_id = auth.uid()
    ) or exists (
      select 1 from public.teacher_assignments ta
      where ta.teacher_id = auth.uid() and ta.classroom_id = p_classroom_id
        and lower(btrim(ta.subject_name)) = lower(btrim(p_subject))
    ) or exists (
      select 1 from public.schedule_entries s
      where s.teacher_id = auth.uid() and s.classroom_id = p_classroom_id
        and lower(btrim(s.subject_name)) = lower(btrim(p_subject))
    )
  );
$$;

create or replace function public.can_manage_assignment(p_assignment_id uuid)
returns boolean language sql stable security definer
set search_path = public set row_security = off
as $$
  select public.is_portal_admin() or exists (
    select 1 from public.assignments a
    where a.id = p_assignment_id
      and public.is_assigned_teacher(a.classroom_id)
      and (a.teacher_id = auth.uid()
        or public.teaches_subject(a.classroom_id, a.subject_name))
  );
$$;

create or replace function public.can_grade_submission(p_assignment_id uuid, p_student_id uuid)
returns boolean language sql stable security definer
set search_path = public set row_security = off
as $$
  select public.can_manage_assignment(p_assignment_id) and exists (
    select 1 from public.assignments a
    join public.student_enrollments e on e.classroom_id = a.classroom_id
    where a.id = p_assignment_id and e.student_id = p_student_id
      and e.ended_at is null
  );
$$;

-- Guru boleh menulis nilai untuk mapelnya, atau untuk tugas buatannya sendiri.
create or replace function public.can_write_grade(
  p_classroom_id uuid, p_subject text, p_assessment text
)
returns boolean language sql stable security definer
set search_path = public set row_security = off
as $$
  select public.teaches_subject(p_classroom_id, p_subject) or (
    public.is_assigned_teacher(p_classroom_id) and exists (
      select 1 from public.assignments a
      where a.teacher_id = auth.uid() and a.classroom_id = p_classroom_id
        and a.subject_name = p_subject and a.title = p_assessment
    )
  );
$$;

create or replace function public.assignment_has_submissions(p_assignment_id uuid)
returns boolean language sql stable security definer
set search_path = public set row_security = off
as $$
  select exists (
    select 1 from public.submissions where assignment_id = p_assignment_id
  );
$$;

-- Berkas kiriman hanya boleh ditambah atau ditimpa selama kiriman masih terbuka.
create or replace function public.can_edit_submission_files(p_assignment_id uuid)
returns boolean language sql stable security definer
set search_path = public set row_security = off
as $$
  select exists (
    select 1 from public.assignments a
    left join public.submissions s
      on s.assignment_id = a.id and s.student_id = auth.uid()
    where a.id = p_assignment_id and a.status = 'terbit'
      and public.is_enrolled_student(a.classroom_id)
      and (
        s.status = 'perlu_revisi'
        or ((s.id is null or s.status = 'draf')
          and (a.allow_late or a.due_at is null or now() <= a.due_at))
      )
  );
$$;

create or replace function public.is_locked_submission_file(p_path text)
returns boolean language sql stable security definer
set search_path = public set row_security = off
as $$
  select exists (
    select 1 from public.submissions
    where file_path = p_path and status in ('terkirim', 'dinilai')
  );
$$;

-- Hanya nama guru yang dibagikan ke warga kelas, bukan nomor identitas/kontak.
create or replace function public.class_teacher_directory()
returns table (id uuid, full_name text) language sql stable security definer
set search_path = public set row_security = off
as $$
  with my_classes as (
    select c.id, c.homeroom_teacher_id from public.classrooms c
    where public.can_access_classroom(c.id)
  )
  select distinct p.id, p.full_name
  from public.profiles p
  where p.role = 'guru' and (
    exists (select 1 from my_classes c where c.homeroom_teacher_id = p.id)
    or exists (select 1 from public.teacher_assignments ta
      join my_classes c on c.id = ta.classroom_id where ta.teacher_id = p.id)
    or exists (select 1 from public.schedule_entries s
      join my_classes c on c.id = s.classroom_id where s.teacher_id = p.id)
    or exists (select 1 from public.materials m
      join my_classes c on c.id = m.classroom_id where m.teacher_id = p.id)
    or exists (select 1 from public.assignments a
      join my_classes c on c.id = a.classroom_id where a.teacher_id = p.id)
  );
$$;

-- ---------------------------------------------------------------------------
-- Pengaman perubahan kiriman
-- ---------------------------------------------------------------------------
create or replace function public.guard_submission_changes()
returns trigger language plpgsql security definer
set search_path = public set row_security = off
as $$
declare
  actor_role public.portal_role := public.current_portal_role();
  target public.assignments%rowtype;
begin
  if actor_role = 'siswa' then
    if tg_op = 'INSERT' then
      if new.status not in ('draf', 'terkirim') then
        raise exception 'Status pengumpulan tidak valid.' using errcode = '42501';
      end if;
      new.score := null;
      new.feedback := null;
      new.graded_by := null;
      new.graded_at := null;
    else
      if old.student_id <> auth.uid()
        or old.status not in ('draf', 'perlu_revisi')
        or new.student_id <> old.student_id
        or new.assignment_id <> old.assignment_id then
        raise exception 'Pengumpulan ini tidak dapat diubah.' using errcode = '42501';
      end if;
      if (old.status = 'draf' and new.status not in ('draf', 'terkirim'))
        or (old.status = 'perlu_revisi' and new.status not in ('perlu_revisi', 'terkirim')) then
        raise exception 'Perubahan status tidak valid.' using errcode = '42501';
      end if;
      new.score := old.score;
      new.feedback := old.feedback;
      new.graded_by := old.graded_by;
      new.graded_at := old.graded_at;
    end if;

    if new.file_path is not null
      and (tg_op = 'INSERT' or new.file_path is distinct from old.file_path)
      and new.file_path not like new.assignment_id::text || '/' || new.student_id::text || '/%' then
      raise exception 'Lokasi berkas jawaban tidak valid.' using errcode = '42501';
    end if;

    select * into target from public.assignments where id = new.assignment_id;
    if target.status is distinct from 'terbit' then
      raise exception 'Tugas ini belum terbit atau sudah ditutup.' using errcode = '23514';
    end if;
    -- Revisi diminta guru, sehingga tenggat awal tidak lagi berlaku.
    if new.status = 'terkirim'
      and (tg_op = 'INSERT' or old.status <> 'perlu_revisi')
      and not target.allow_late
      and target.due_at is not null
      and now() > target.due_at then
      raise exception 'Tenggat tugas sudah lewat dan pengumpulan terlambat tidak diizinkan.'
        using errcode = '23514';
    end if;
    new.submitted_at := case when new.status = 'terkirim' then now() else null end;
  elsif actor_role = 'guru' then
    if tg_op = 'UPDATE' then
      if new.student_id <> old.student_id or new.assignment_id <> old.assignment_id then
        raise exception 'Identitas pengumpulan tidak dapat diubah.' using errcode = '42501';
      end if;
      if new.answer_text is distinct from old.answer_text
        or new.file_path is distinct from old.file_path
        or new.submitted_at is distinct from old.submitted_at then
        raise exception 'Jawaban siswa tidak dapat diubah oleh guru.' using errcode = '42501';
      end if;
      if old.status = 'draf' or new.status not in ('terkirim', 'dinilai', 'perlu_revisi') then
        raise exception 'Kiriman ini belum dapat dinilai.' using errcode = '42501';
      end if;
    end if;
    if new.status = 'dinilai' then
      new.graded_by := auth.uid();
      new.graded_at := now();
    end if;
  end if;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Penilaian kiriman dalam satu transaksi
-- ---------------------------------------------------------------------------
create or replace function public.grade_submission(
  p_submission_id uuid,
  p_score numeric,
  p_feedback text,
  p_request_revision boolean default false
)
returns void language plpgsql security definer
set search_path = public set row_security = off
as $$
declare
  sub public.submissions%rowtype;
  task public.assignments%rowtype;
  grade_id uuid;
  grade_name text;
  suffix integer := 1;
begin
  select * into sub from public.submissions where id = p_submission_id for update;
  if not found or not public.can_grade_submission(sub.assignment_id, sub.student_id) then
    raise exception 'Kiriman tidak ditemukan atau bukan tugas mapel Anda.'
      using errcode = '42501';
  end if;
  select * into task from public.assignments where id = sub.assignment_id;

  if p_request_revision then
    if btrim(coalesce(p_feedback, '')) = '' then
      raise exception 'Berikan catatan yang perlu diperbaiki siswa.' using errcode = '23514';
    end if;
    update public.submissions
    set status = 'perlu_revisi', feedback = btrim(p_feedback)
    where id = sub.id;
    return;
  end if;

  if p_score is null or not (p_score >= 0 and p_score <= 100) then
    raise exception 'Nilai harus antara 0 dan 100.' using errcode = '23514';
  end if;
  update public.submissions
  set status = 'dinilai', score = p_score, feedback = btrim(coalesce(p_feedback, ''))
  where id = sub.id;

  select id into grade_id from public.grades
  where student_id = sub.student_id and assignment_id = task.id;

  -- Nilai lama dari tugas ini belum menyimpan assignment_id.
  if grade_id is null and sub.graded_at is not null then
    select id into grade_id from public.grades
    where student_id = sub.student_id and term_id = task.term_id
      and subject_name = task.subject_name and assessment_name = task.title
      and assignment_id is null and score is not distinct from sub.score;
  end if;

  if grade_id is not null then
    update public.grades
    set score = p_score, teacher_id = auth.uid(), assignment_id = task.id,
        weight = task.weight, published_at = now()
    where id = grade_id;
    return;
  end if;

  grade_name := task.title;
  loop
    insert into public.grades(
      student_id, teacher_id, classroom_id, term_id, subject_name,
      assessment_name, score, published_at, assignment_id, weight
    ) values (
      sub.student_id, auth.uid(), task.classroom_id, task.term_id,
      task.subject_name, grade_name, p_score, now(), task.id, task.weight
    )
    on conflict (student_id, term_id, subject_name, assessment_name) do nothing
    returning id into grade_id;
    exit when grade_id is not null;
    suffix := suffix + 1;
    grade_name := task.title || ' (' || suffix || ')';
  end loop;
end;
$$;

create or replace function public.sync_grade_weight()
returns trigger language plpgsql security definer
set search_path = public set row_security = off
as $$
begin
  update public.grades set weight = new.weight where assignment_id = new.id;
  return new;
end;
$$;
drop trigger if exists assignments_sync_grade_weight on public.assignments;
create trigger assignments_sync_grade_weight
after update of weight on public.assignments
for each row when (old.weight is distinct from new.weight)
execute function public.sync_grade_weight();

-- ---------------------------------------------------------------------------
-- Jejak audit nilai
-- ---------------------------------------------------------------------------
create or replace function public.audit_grade_changes()
returns trigger language plpgsql security definer
set search_path = public set row_security = off
as $$
declare
  item public.grades%rowtype;
begin
  if tg_op = 'UPDATE'
    and new.score is not distinct from old.score
    and (new.published_at is null) = (old.published_at is null)
    and new.assessment_name = old.assessment_name then
    return null;
  end if;
  if tg_op = 'DELETE' then item := old; else item := new; end if;
  insert into public.audit_logs(actor_id, action, entity_type, entity_id, details)
  values (
    (select id from public.profiles where id = auth.uid()),
    lower(tg_op), 'grade', item.id::text,
    jsonb_build_object(
      'student_id', item.student_id,
      'subject_name', item.subject_name,
      'assessment_name', item.assessment_name,
      'old_score', case when tg_op = 'INSERT' then null else old.score end,
      'new_score', case when tg_op = 'DELETE' then null else new.score end
    )
  );
  return null;
end;
$$;
drop trigger if exists grades_audit_changes on public.grades;
create trigger grades_audit_changes
after insert or update or delete on public.grades
for each row execute function public.audit_grade_changes();

-- ---------------------------------------------------------------------------
-- Jadwal: tolak bentrok dan cabut penugasan yang tidak lagi terjadwal
-- ---------------------------------------------------------------------------
create or replace function public.guard_schedule_overlap()
returns trigger language plpgsql security definer
set search_path = public set row_security = off
as $$
declare
  is_break boolean := lower(btrim(new.subject_name)) = 'istirahat';
begin
  perform pg_advisory_xact_lock(hashtext(new.term_id::text || ':' || new.weekday));
  if exists (
    select 1 from public.schedule_entries s
    where s.id <> new.id and s.term_id = new.term_id and s.weekday = new.weekday
      and s.classroom_id = new.classroom_id
      and s.starts_at < new.ends_at and s.ends_at > new.starts_at
  ) then
    raise exception 'Jadwal bertabrakan dengan jadwal lain pada rombel dan hari tersebut.'
      using errcode = '23514';
  end if;
  if is_break then return new; end if;
  if new.teacher_id is not null and exists (
    select 1 from public.schedule_entries s
    where s.id <> new.id and s.term_id = new.term_id and s.weekday = new.weekday
      and s.teacher_id = new.teacher_id and lower(btrim(s.subject_name)) <> 'istirahat'
      and s.starts_at < new.ends_at and s.ends_at > new.starts_at
  ) then
    raise exception 'Guru tersebut sudah mengajar di rombel lain pada jam yang sama.'
      using errcode = '23514';
  end if;
  if new.room_id is not null and exists (
    select 1 from public.schedule_entries s
    where s.id <> new.id and s.term_id = new.term_id and s.weekday = new.weekday
      and s.room_id = new.room_id and lower(btrim(s.subject_name)) <> 'istirahat'
      and s.starts_at < new.ends_at and s.ends_at > new.starts_at
  ) then
    raise exception 'Ruang tersebut sudah dipakai pada jam yang sama.'
      using errcode = '23514';
  end if;
  return new;
end;
$$;
drop trigger if exists schedule_entries_guard_overlap on public.schedule_entries;
create trigger schedule_entries_guard_overlap
before insert or update of term_id, classroom_id, teacher_id, room_id, weekday, starts_at, ends_at
on public.schedule_entries
for each row execute function public.guard_schedule_overlap();

create or replace function public.revoke_unscheduled_assignment()
returns trigger language plpgsql security definer
set search_path = public set row_security = off
as $$
begin
  if old.teacher_id is null then return null; end if;
  if tg_op = 'UPDATE' and new.teacher_id is not distinct from old.teacher_id
    and new.classroom_id = old.classroom_id and new.subject_name = old.subject_name then
    return null;
  end if;
  delete from public.teacher_assignments ta
  where ta.teacher_id = old.teacher_id and ta.classroom_id = old.classroom_id
    and lower(btrim(ta.subject_name)) = lower(btrim(old.subject_name))
    and not exists (
      select 1 from public.schedule_entries s
      where s.teacher_id = ta.teacher_id and s.classroom_id = ta.classroom_id
        and s.subject_name = ta.subject_name
    );
  return null;
end;
$$;
drop trigger if exists schedule_entries_revoke_assignment on public.schedule_entries;
create trigger schedule_entries_revoke_assignment
after update or delete on public.schedule_entries
for each row execute function public.revoke_unscheduled_assignment();

-- ---------------------------------------------------------------------------
-- Tahun ajaran aktif dalam satu langkah
-- ---------------------------------------------------------------------------
create or replace function public.set_current_academic_year(p_year_id uuid)
returns void language plpgsql security definer
set search_path = public set row_security = off
as $$
begin
  if not public.is_portal_admin() then
    raise exception 'Akses khusus admin.' using errcode = '42501';
  end if;
  perform 1 from public.academic_years where id = p_year_id for update;
  if not found then
    raise exception 'Tahun ajaran tidak ditemukan.' using errcode = '23514';
  end if;
  update public.academic_years set is_current = false where is_current and id <> p_year_id;
  update public.academic_years set is_current = true where id = p_year_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- Hak eksekusi
-- ---------------------------------------------------------------------------
revoke all on function public.is_scheduled_teacher(uuid) from public, anon;
revoke all on function public.is_assigned_teacher(uuid) from public, anon;
revoke all on function public.teaches_subject(uuid, text) from public, anon;
revoke all on function public.can_manage_assignment(uuid) from public, anon;
revoke all on function public.can_grade_submission(uuid, uuid) from public, anon;
revoke all on function public.can_write_grade(uuid, text, text) from public, anon;
revoke all on function public.assignment_has_submissions(uuid) from public, anon;
revoke all on function public.can_edit_submission_files(uuid) from public, anon;
revoke all on function public.is_locked_submission_file(text) from public, anon;
revoke all on function public.class_teacher_directory() from public, anon;
revoke all on function public.grade_submission(uuid, numeric, text, boolean) from public, anon;
revoke all on function public.set_current_academic_year(uuid) from public, anon;
grant execute on function public.is_scheduled_teacher(uuid) to authenticated;
grant execute on function public.is_assigned_teacher(uuid) to authenticated;
grant execute on function public.teaches_subject(uuid, text) to authenticated;
grant execute on function public.can_manage_assignment(uuid) to authenticated;
grant execute on function public.can_grade_submission(uuid, uuid) to authenticated;
grant execute on function public.can_write_grade(uuid, text, text) to authenticated;
grant execute on function public.assignment_has_submissions(uuid) to authenticated;
grant execute on function public.can_edit_submission_files(uuid) to authenticated;
grant execute on function public.is_locked_submission_file(text) to authenticated;
grant execute on function public.class_teacher_directory() to authenticated;
grant execute on function public.grade_submission(uuid, numeric, text, boolean) to authenticated;
grant execute on function public.set_current_academic_year(uuid) to authenticated;
revoke all on function public.sync_grade_weight() from public, anon, authenticated;
revoke all on function public.audit_grade_changes() from public, anon, authenticated;
revoke all on function public.guard_schedule_overlap() from public, anon, authenticated;
revoke all on function public.revoke_unscheduled_assignment() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Kebijakan RLS
-- ---------------------------------------------------------------------------
drop policy if exists profiles_class_teacher_read on public.profiles;

drop policy if exists assignments_member_read on public.assignments;
create policy assignments_member_read on public.assignments
  for select to authenticated using (
    public.can_access_classroom(classroom_id)
    and (status <> 'draft' or public.is_assigned_teacher(classroom_id))
  );
drop policy if exists assignments_teacher_insert on public.assignments;
create policy assignments_teacher_insert on public.assignments
  for insert to authenticated with check (
    teacher_id = auth.uid() and public.is_assigned_teacher(classroom_id)
  );
drop policy if exists assignments_teacher_delete on public.assignments;
create policy assignments_teacher_delete on public.assignments
  for delete to authenticated using (
    teacher_id = auth.uid() and public.is_assigned_teacher(classroom_id)
      and not public.assignment_has_submissions(id)
  );

drop policy if exists grades_teacher_insert on public.grades;
create policy grades_teacher_insert on public.grades
  for insert to authenticated with check (
    teacher_id = auth.uid()
    and public.can_write_grade(classroom_id, subject_name, assessment_name)
    and exists (select 1 from public.student_enrollments e
      where e.student_id = grades.student_id and e.classroom_id = grades.classroom_id
        and e.ended_at is null)
  );
drop policy if exists grades_teacher_update on public.grades;
create policy grades_teacher_update on public.grades
  for update to authenticated using (
    public.can_write_grade(classroom_id, subject_name, assessment_name)
  ) with check (
    teacher_id = auth.uid()
    and public.can_write_grade(classroom_id, subject_name, assessment_name)
    and exists (select 1 from public.student_enrollments e
      where e.student_id = grades.student_id and e.classroom_id = grades.classroom_id
        and e.ended_at is null)
  );

drop policy if exists portal_submissions_insert on storage.objects;
create policy portal_submissions_insert on storage.objects
  for insert to authenticated with check (
    bucket_id = 'portal-submissions'
    and case when bucket_id = 'portal-submissions'
      then (storage.foldername(name))[2] = auth.uid()::text
        and public.can_edit_submission_files(public.try_uuid((storage.foldername(name))[1]))
      else false end
  );
drop policy if exists portal_submissions_update on storage.objects;
create policy portal_submissions_update on storage.objects
  for update to authenticated using (
    bucket_id = 'portal-submissions'
    and (storage.foldername(name))[2] = auth.uid()::text
    and not public.is_locked_submission_file(name)
    and public.can_edit_submission_files(public.try_uuid((storage.foldername(name))[1]))
  ) with check (
    bucket_id = 'portal-submissions'
    and (storage.foldername(name))[2] = auth.uid()::text
    and not public.is_locked_submission_file(name)
    and public.can_edit_submission_files(public.try_uuid((storage.foldername(name))[1]))
  );
drop policy if exists portal_submissions_delete on storage.objects;
create policy portal_submissions_delete on storage.objects
  for delete to authenticated using (
    bucket_id = 'portal-submissions'
    and public.current_portal_role() = 'siswa'
    and (storage.foldername(name))[2] = auth.uid()::text
    and not public.is_locked_submission_file(name)
  );
