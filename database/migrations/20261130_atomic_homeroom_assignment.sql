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
