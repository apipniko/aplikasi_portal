-- Remove inherited/existing grants to anon on RLS helper functions.
-- These functions are used only by authenticated policy checks.
revoke all on function public.is_portal_admin() from public, anon;
revoke all on function public.is_enrolled_student(uuid) from public, anon;
revoke all on function public.is_assigned_teacher(uuid) from public, anon;
revoke all on function public.is_scheduled_teacher(uuid) from public, anon;
revoke all on function public.can_access_classroom(uuid) from public, anon;
revoke all on function public.can_access_assignment(uuid) from public, anon;
revoke all on function public.can_manage_assignment(uuid) from public, anon;
revoke all on function public.can_grade_submission(uuid, uuid) from public, anon;
revoke all on function public.current_portal_role() from public, anon;
revoke all on function public.try_uuid(text) from public, anon;

grant execute on function public.is_portal_admin() to authenticated;
grant execute on function public.is_enrolled_student(uuid) to authenticated;
grant execute on function public.is_assigned_teacher(uuid) to authenticated;
grant execute on function public.is_scheduled_teacher(uuid) to authenticated;
grant execute on function public.can_access_classroom(uuid) to authenticated;
grant execute on function public.can_access_assignment(uuid) to authenticated;
grant execute on function public.can_manage_assignment(uuid) to authenticated;
grant execute on function public.can_grade_submission(uuid, uuid) to authenticated;
grant execute on function public.current_portal_role() to authenticated;
grant execute on function public.try_uuid(text) to authenticated;

-- Login throttling state must only be writable by the trusted Edge Function.
revoke all on function public.register_login_failure(text) from public, anon, authenticated;
revoke all on function public.clear_login_failures(text) from public, anon, authenticated;
grant execute on function public.register_login_failure(text) to service_role;
grant execute on function public.clear_login_failures(text) to service_role;
