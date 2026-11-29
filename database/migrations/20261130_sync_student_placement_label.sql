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
