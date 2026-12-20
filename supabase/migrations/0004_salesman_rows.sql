-- Each salesman can read only his own data, enforced by the database.
-- * Full Tally data (party sheet, outstanding, receipts, sales, snapshots, assignments, targets) is
--   readable by manager and admin only.
-- * Each salesman gets a copy of just his parties in collection "sv", in rows marked with his name.
-- * Rows salesmen write themselves (visits, check-ins, bounced cheques, routes, task ticks) are marked
--   with the writer's salesman name by the database, and a salesman reads only his own.

alter table public.docs add column if not exists owner text;
alter table public.coll_rules add column if not exists own boolean not null default false;

insert into public.coll_rules (coll, read_role, write_role, own) values ('sv', 'salesman', 'manager', true)
  on conflict (coll) do update set read_role = excluded.read_role, write_role = excluded.write_role, own = excluded.own;
update public.coll_rules set read_role = 'manager' where coll in ('book','master','outs','rcpt','sales','osnap','assign','cfg');
update public.coll_rules set own = true where coll in ('visits','att','bounce','route','tdone','sv');

create or replace function app_private.my_salesman() returns text
language sql stable security definer set search_path = '' as $$
  select upper(p.salesman) from public.profiles p where p.id = auth.uid() and p.active and p.role = 'salesman'
$$;

create or replace function app_private.can_read2(c text, o text) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((
    select app_private.my_level() >= app_private.role_level(r.read_role)
       and (app_private.my_level() >= 2 or not r.own or (o is not null and o = app_private.my_salesman()))
    from public.coll_rules r where r.coll = c), false)
$$;
create or replace function app_private.can_write2(c text, o text) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((
    select app_private.my_level() >= app_private.role_level(r.write_role)
       and (app_private.my_level() >= 2 or not r.own or (o is not null and o = app_private.my_salesman()))
    from public.coll_rules r where r.coll = c), false)
$$;
revoke all on function app_private.my_salesman(), app_private.can_read2(text,text), app_private.can_write2(text,text) from public, anon;
grant execute on function app_private.my_salesman(), app_private.can_read2(text,text), app_private.can_write2(text,text) to authenticated;

drop policy "read by role" on public.docs;
drop policy "insert by role" on public.docs;
drop policy "update by role" on public.docs;
drop policy "delete by role" on public.docs;
create policy "read by role"   on public.docs for select using (app_private.can_read2(coll, owner));
create policy "insert by role" on public.docs for insert with check (app_private.can_write2(coll, owner));
create policy "update by role" on public.docs for update using (app_private.can_write2(coll, owner)) with check (app_private.can_write2(coll, owner));
create policy "delete by role" on public.docs for delete using (app_private.can_write2(coll, owner));

-- owner: a salesman's own writes are always marked as his; for manager and admin writes the owner is
-- the one the app gives, or the salesman named in the record
create or replace function app_private.docs_stamp() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  new.updated_by := auth.uid();
  new.updated_at := now();
  if app_private.my_level() = 1 then
    new.owner := app_private.my_salesman();
  else
    new.owner := upper(nullif(coalesce(new.owner, new.data->>'s', ''), ''));
  end if;
  return new;
end $$;
revoke all on function app_private.docs_stamp() from public, anon, authenticated;

create index if not exists docs_coll_owner on public.docs (coll, owner);
