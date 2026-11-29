-- Keep one active enrollment per student while allowing a student to return to
-- a classroom they attended in an earlier term.
alter table public.student_enrollments
  drop constraint if exists student_enrollments_student_id_classroom_id_key;

create unique index if not exists student_one_current_classroom
  on public.student_enrollments(student_id)
  where ended_at is null;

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
begin
  if not exists (
    select 1 from public.profiles
    where id = p_student_id and role = 'siswa'
  ) then
    raise exception 'Akun siswa tidak ditemukan.' using errcode = '23514';
  end if;
  if not exists (select 1 from public.classrooms where id = p_classroom_id) then
    raise exception 'Rombel tidak ditemukan.' using errcode = '23514';
  end if;

  select * into current_enrollment
  from public.student_enrollments
  where student_id = p_student_id and ended_at is null
  for update;

  if found and current_enrollment.classroom_id = p_classroom_id then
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
  return new_enrollment_id;
end;
$$;

revoke all on function public.admin_move_student_enrollment(uuid, uuid) from public, anon, authenticated;
grant execute on function public.admin_move_student_enrollment(uuid, uuid) to service_role;
