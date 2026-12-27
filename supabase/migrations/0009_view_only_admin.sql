-- View-only admin: sees everything an admin sees, changes nothing.
-- The block is in the database itself, so no screen, old app copy or direct request can write.
alter table public.profiles add column if not exists ro boolean not null default false;

create or replace function app_private.my_ro() returns boolean
  language sql stable security definer set search_path to ''
as $$ select coalesce((select p.ro from public.profiles p where p.id = auth.uid()), false) $$;

create or replace function app_private.can_write2(c text, o text) returns boolean
  language sql stable security definer set search_path to ''
as $$
  select coalesce((
    select app_private.my_level() >= app_private.role_level(r.write_role)
       and not app_private.my_ro()
       and (app_private.my_level() >= 2 or not r.own or (o is not null and o = app_private.my_salesman()))
    from public.coll_rules r where r.coll = c), false)
$$;

create or replace function app_private.can_write(c text) returns boolean
  language sql stable security definer set search_path to ''
as $$
  select coalesce((select app_private.my_level() >= app_private.role_level(r.write_role) and not app_private.my_ro()
    from public.coll_rules r where r.coll = c), false)
$$;

-- profiles: any admin can read all; only a full admin can add, change or remove
drop policy if exists "admin manages profiles" on public.profiles;
create policy "full admin adds profiles" on public.profiles for insert
  with check (app_private.my_level() >= 3 and not app_private.my_ro());
create policy "full admin changes profiles" on public.profiles for update
  using (app_private.my_level() >= 3 and not app_private.my_ro())
  with check (app_private.my_level() >= 3 and not app_private.my_ro());
create policy "full admin removes profiles" on public.profiles for delete
  using (app_private.my_level() >= 3 and not app_private.my_ro());

revoke all on function app_private.my_ro() from public, anon;
grant execute on function app_private.my_ro() to authenticated;
