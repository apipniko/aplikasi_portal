create or replace function public.is_scheduled_teacher(p_classroom_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
set row_security = off
as $$
  select exists (
    select 1
    from public.schedule_entries s
    join public.profiles p on p.id = s.teacher_id
    where s.classroom_id = p_classroom_id
      and s.teacher_id = auth.uid()
      and p.role = 'guru'
      and p.status = 'aktif'
  );
$$;

revoke all on function public.is_scheduled_teacher(uuid) from public, anon;
grant execute on function public.is_scheduled_teacher(uuid) to authenticated;

drop policy if exists assignments_teacher_insert on public.assignments;
create policy assignments_teacher_insert on public.assignments
  for insert to authenticated
  with check (
    teacher_id = auth.uid()
    and (
      public.is_assigned_teacher(classroom_id)
      or public.is_scheduled_teacher(classroom_id)
    )
  );
