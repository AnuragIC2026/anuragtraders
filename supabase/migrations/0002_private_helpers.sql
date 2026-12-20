-- Move the role helpers out of the public API so they cannot be called directly,
-- and lock down Supabase's own auto-RLS helper.
create schema if not exists app_private;
revoke all on schema app_private from public, anon;
grant usage on schema app_private to authenticated;

create or replace function app_private.role_level(r text) returns int
language sql immutable set search_path = '' as $$
  select case r when 'admin' then 3 when 'manager' then 2 when 'salesman' then 1 else 0 end
$$;
create or replace function app_private.my_level() returns int
language sql stable security definer set search_path = '' as $$
  select coalesce((select app_private.role_level(p.role) from public.profiles p where p.id = auth.uid() and p.active), 0)
$$;
create or replace function app_private.can_read(c text) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((select app_private.my_level() >= app_private.role_level(r.read_role) from public.coll_rules r where r.coll = c), false)
$$;
create or replace function app_private.can_write(c text) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((select app_private.my_level() >= app_private.role_level(r.write_role) from public.coll_rules r where r.coll = c), false)
$$;
revoke all on all functions in schema app_private from public, anon;
grant execute on all functions in schema app_private to authenticated;

drop policy "read own profile, admin reads all" on public.profiles;
drop policy "admin manages profiles" on public.profiles;
create policy "read own profile, admin reads all" on public.profiles for select using (id = auth.uid() or app_private.my_level() >= 3);
create policy "admin manages profiles" on public.profiles for all using (app_private.my_level() >= 3) with check (app_private.my_level() >= 3);

drop policy "read by role" on public.docs;
drop policy "insert by role" on public.docs;
drop policy "update by role" on public.docs;
drop policy "delete by role" on public.docs;
create policy "read by role"   on public.docs for select using (app_private.can_read(coll));
create policy "insert by role" on public.docs for insert with check (app_private.can_write(coll));
create policy "update by role" on public.docs for update using (app_private.can_write(coll)) with check (app_private.can_write(coll));
create policy "delete by role" on public.docs for delete using (app_private.can_write(coll));

drop policy "admin reads sign-ins" on public.signin_log;
create policy "admin reads sign-ins" on public.signin_log for select using (app_private.my_level() >= 3);

create or replace function public.db_size_mb() returns numeric
language sql stable security definer set search_path = '' as $$
  select case when app_private.my_level() >= 3 then round(pg_database_size(current_database()) / 1048576.0, 1) end
$$;
revoke execute on function public.db_size_mb() from public, anon;
grant execute on function public.db_size_mb() to authenticated;

drop function public.can_read(text);
drop function public.can_write(text);
drop function public.my_level();
drop function public.role_level(text);

-- Supabase's helper that turns on RLS for new tables runs from an event trigger; nobody needs to call it over the API.
revoke execute on function public.rls_auto_enable() from public, anon, authenticated;
