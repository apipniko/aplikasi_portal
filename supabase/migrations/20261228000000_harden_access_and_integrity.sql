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
