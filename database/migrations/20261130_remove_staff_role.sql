-- Preserve existing staff accounts as teacher accounts so they remain usable.
update public.profiles
set role = 'guru',
    assignment_label = case
      when lower(coalesce(assignment_label, '')) = 'tata usaha' then null
      else assignment_label
    end
where role::text = 'staf';

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.profiles'::regclass
      and conname = 'profiles_role_not_staff'
  ) then
    alter table public.profiles
      add constraint profiles_role_not_staff check (role::text <> 'staf');
  end if;
end;
$$;
