-- Anurag Traders field app: database setup for Supabase (Postgres).
-- Tally data reaches this database only through Excel uploads made in the app.
-- Nothing here connects to Tally or writes to it.

-- ---------- people who can sign in ----------
create table if not exists public.profiles (
  id          uuid primary key references auth.users on delete cascade,
  name        text not null,
  role        text not null check (role in ('admin','manager','salesman')),
  salesman    text,                       -- party-sheet salesman name for a salesman, e.g. JOY
  active      boolean not null default true,
  created_at  timestamptz not null default now()
);
alter table public.profiles enable row level security;

create or replace function public.role_level(r text) returns int
language sql immutable as $$
  select case r when 'admin' then 3 when 'manager' then 2 when 'salesman' then 1 else 0 end
$$;

create or replace function public.my_level() returns int
language sql stable security definer set search_path = public as $$
  select coalesce((select role_level(role) from profiles where id = auth.uid() and active), 0)
$$;

create policy "read own profile, admin reads all" on public.profiles
  for select using (id = auth.uid() or my_level() >= 3);
create policy "admin manages profiles" on public.profiles
  for all using (my_level() >= 3) with check (my_level() >= 3);

-- ---------- app data: collection + document id + JSON, the shape the app already uses ----------
create table if not exists public.docs (
  coll        text not null,
  id          text not null,
  data        jsonb not null,
  updated_at  timestamptz not null default now(),
  updated_by  uuid default auth.uid(),
  primary key (coll, id)
);
alter table public.docs enable row level security;

-- who may read and write each collection (lowest role that may)
create table if not exists public.coll_rules (
  coll        text primary key,
  read_role   text not null,
  write_role  text not null
);
alter table public.coll_rules enable row level security;
create policy "signed-in users read the rules" on public.coll_rules for select using (auth.uid() is not null);

insert into public.coll_rules (coll, read_role, write_role) values
  ('book','salesman','manager'), ('master','salesman','manager'), ('outs','salesman','manager'),
  ('rcpt','salesman','manager'), ('sales','salesman','manager'), ('osnap','salesman','manager'),
  ('rates','salesman','manager'), ('assign','salesman','manager'),
  ('visits','salesman','salesman'), ('att','salesman','salesman'), ('bounce','salesman','salesman'),
  ('route','salesman','salesman'), ('tdone','salesman','salesman'),
  ('tasks','salesman','manager'), ('cfg','salesman','manager'),
  ('people','manager','manager'), ('cost','admin','admin'), ('team','admin','admin')
on conflict (coll) do update set read_role = excluded.read_role, write_role = excluded.write_role;

create or replace function public.can_read(c text) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select my_level() >= role_level(read_role) from coll_rules where coll = c), false)
$$;
create or replace function public.can_write(c text) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select my_level() >= role_level(write_role) from coll_rules where coll = c), false)
$$;

create policy "read by role"   on public.docs for select using (can_read(coll));
create policy "insert by role" on public.docs for insert with check (can_write(coll));
create policy "update by role" on public.docs for update using (can_write(coll)) with check (can_write(coll));
create policy "delete by role" on public.docs for delete using (can_write(coll));

-- live updates to open phones (respects the policies above)
alter publication supabase_realtime add table public.docs;

-- ---------- sign-in log ----------
create table if not exists public.signin_log (
  id      bigserial primary key,
  at      timestamptz not null default now(),
  user_id uuid not null default auth.uid(),
  name    text,
  role    text,
  device  text
);
alter table public.signin_log enable row level security;
create policy "everyone logs own sign-in" on public.signin_log for insert with check (user_id = auth.uid());
create policy "admin reads sign-ins"      on public.signin_log for select using (my_level() >= 3);

-- ---------- database size, for the usage meter on the admin page ----------
create or replace function public.db_size_mb() returns numeric
language sql stable security definer set search_path = public as $$
  select case when my_level() >= 3 then round(pg_database_size(current_database()) / 1048576.0, 1) end
$$;
grant execute on function public.db_size_mb() to authenticated;

-- ---------- API access (new tables are not exposed automatically on this project) ----------
grant usage on schema public to authenticated;
grant select, insert, update, delete on public.docs to authenticated;
grant select on public.coll_rules to authenticated;
grant select, insert, update, delete on public.profiles to authenticated;
grant select, insert on public.signin_log to authenticated;
grant usage on sequence public.signin_log_id_seq to authenticated;
revoke all on public.docs, public.coll_rules, public.profiles, public.signin_log from anon;
revoke execute on function public.my_level(), public.role_level(text), public.can_read(text), public.can_write(text), public.db_size_mb() from public, anon;
grant execute on function public.my_level(), public.role_level(text), public.can_read(text), public.can_write(text), public.db_size_mb() to authenticated;
