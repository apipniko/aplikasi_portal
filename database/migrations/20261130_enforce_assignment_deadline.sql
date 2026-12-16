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
        where a.id = new.assignment_id and not a.allow_late
          and a.due_at is not null and now() > a.due_at
      ) then
        raise exception 'Tenggat tugas sudah lewat dan pengumpulan terlambat tidak diizinkan.' using errcode = '23514';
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
        where a.id = new.assignment_id and not a.allow_late
          and a.due_at is not null and now() > a.due_at
      ) then
        raise exception 'Tenggat tugas sudah lewat dan pengumpulan terlambat tidak diizinkan.' using errcode = '23514';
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
