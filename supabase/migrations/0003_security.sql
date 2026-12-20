-- Security hardening, 20 Dec 2026.
-- 1. A secret "pepper" that turns each PIN into a long password. It is created inside the
--    database and never leaves it except to the staff service. Nobody can guess PINs
--    directly against Supabase sign-in, because the real password is not the PIN.
-- 2. Lockout after repeated wrong PINs, per user ID and per internet address.
-- 3. Data checks, a trustworthy "who saved this", an audit trail, and an honest sign-in log.

create table if not exists app_private.secrets (k text primary key, v text not null);
alter table app_private.secrets enable row level security;
insert into app_private.secrets (k, v)
  values ('pin_pepper', encode(extensions.gen_random_bytes(32), 'hex'))
  on conflict (k) do nothing;

create table if not exists app_private.login_attempts (
  k text primary key,              -- 'u:<user id>' or 'ip:<address>'
  fails int not null default 0,
  locked_until timestamptz,
  last_fail timestamptz
);
alter table app_private.login_attempts enable row level security;

create or replace function public.staff_pepper() returns text
language sql stable security definer set search_path = '' as $$
  select v from app_private.secrets where k = 'pin_pepper'
$$;

-- seconds left on a lock, 0 when open
create or replace function public.login_gate(p_key text) returns int
language sql stable security definer set search_path = '' as $$
  select coalesce((select greatest(0, ceil(extract(epoch from (locked_until - now()))))::int
                   from app_private.login_attempts where k = p_key), 0)
$$;

-- record a wrong PIN; returns the lock in seconds now in force.
-- Per user ID: 5 wrong -> 15 min, 10 -> 1 hour, 15 or more -> 24 hours.
-- Per address: 20 wrong in a row -> 1 hour. A count older than 24 hours starts again.
create or replace function public.login_failed(p_key text) returns int
language plpgsql security definer set search_path = '' as $$
declare f int; lock interval;
begin
  insert into app_private.login_attempts as a (k, fails, last_fail) values (p_key, 1, now())
  on conflict (k) do update
    set fails = case when a.last_fail < now() - interval '24 hours' then 1 else a.fails + 1 end,
        last_fail = now()
  returning fails into f;
  if p_key like 'ip:%' then
    lock := case when f >= 20 then interval '1 hour' end;
  else
    lock := case when f >= 15 then interval '24 hours' when f >= 10 then interval '1 hour' when f >= 5 then interval '15 minutes' end;
  end if;
  if lock is not null and f % 5 = 0 then
    update app_private.login_attempts set locked_until = now() + lock where k = p_key;
  end if;
  return public.login_gate(p_key);
end $$;

create or replace function public.login_ok(p_key text) returns void
language sql security definer set search_path = '' as $$
  delete from app_private.login_attempts where k = p_key
$$;

revoke all on function public.staff_pepper(), public.login_gate(text), public.login_failed(text), public.login_ok(text) from public, anon, authenticated;
grant execute on function public.staff_pepper(), public.login_gate(text), public.login_failed(text), public.login_ok(text) to service_role;

-- ---------- data checks ----------
alter table public.docs add constraint docs_id_ok check (length(id) between 1 and 200 and id !~ '[<>"''[:cntrl:]]');
alter table public.docs add constraint docs_size_ok check (pg_column_size(data) < 2000000);
alter table public.docs add constraint docs_coll_known foreign key (coll) references public.coll_rules (coll);

-- who saved it and when: always set by the database, never by the phone
create or replace function app_private.docs_stamp() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_by := auth.uid();
  new.updated_at := now();
  return new;
end $$;
drop trigger if exists docs_stamp on public.docs;
create trigger docs_stamp before insert or update on public.docs
  for each row execute function app_private.docs_stamp();

-- audit trail: every save and delete, with who and when (not the data itself)
create table if not exists app_private.docs_audit (
  n bigserial primary key,
  at timestamptz not null default now(),
  by uuid,
  action text not null,
  coll text not null,
  doc_id text not null,
  bytes int
);
alter table app_private.docs_audit enable row level security;
create or replace function app_private.docs_log() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'DELETE' then
    insert into app_private.docs_audit (by, action, coll, doc_id) values (auth.uid(), 'delete', old.coll, old.id);
    return old;
  end if;
  insert into app_private.docs_audit (by, action, coll, doc_id, bytes)
    values (auth.uid(), lower(tg_op), new.coll, new.id, pg_column_size(new.data));
  return new;
end $$;
drop trigger if exists docs_log on public.docs;
create trigger docs_log after insert or update or delete on public.docs
  for each row execute function app_private.docs_log();

-- admin can read the audit trail
create or replace function public.audit_recent(p_limit int default 200)
returns table (at timestamptz, by_name text, action text, coll text, doc_id text, bytes int)
language sql stable security definer set search_path = '' as $$
  select a.at, p.name, a.action, a.coll, a.doc_id, a.bytes
  from app_private.docs_audit a left join public.profiles p on p.id = a.by
  where app_private.my_level() >= 3
  order by a.n desc limit least(greatest(p_limit, 1), 1000)
$$;
revoke all on function public.audit_recent(int) from public, anon;
grant execute on function public.audit_recent(int) to authenticated;

-- sign-in log: name and role come from the staff profile, not from the phone
create or replace function app_private.signin_stamp() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  new.user_id := auth.uid();
  new.at := now();
  select p.name, p.role into new.name, new.role from public.profiles p where p.id = auth.uid();
  new.device := left(coalesce(new.device, ''), 40);
  return new;
end $$;
drop trigger if exists signin_stamp on public.signin_log;
create trigger signin_stamp before insert on public.signin_log
  for each row execute function app_private.signin_stamp();

-- trigger functions are not callable through the API
revoke all on function app_private.docs_stamp(), app_private.docs_log(), app_private.signin_stamp() from public, anon, authenticated;
