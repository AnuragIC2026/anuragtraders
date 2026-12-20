-- Complete activity log, admin only.
-- Written by the server: sign-ins (successful, failed, blocked), password and staff changes (staff
-- service), and every save or delete of app data (docs trigger). Written by phones, best effort:
-- sign-outs and report downloads, through log_event(), which takes the name, role and address from
-- the server, never from the phone.

create table if not exists app_private.activity (
  n bigserial primary key,
  at timestamptz not null default now(),
  user_id uuid,
  kind text not null,
  detail text,
  ip text,
  device text
);
alter table app_private.activity enable row level security;
create index if not exists activity_at on app_private.activity (at desc);

alter table app_private.docs_audit add column if not exists ip text;
create index if not exists docs_audit_at on app_private.docs_audit (at desc);

create or replace function app_private.req_ip() returns text
language sql stable set search_path = '' as $$
  select left(split_part(coalesce(nullif(current_setting('request.headers', true), '')::json->>'x-forwarded-for', ''), ',', 1), 60)
$$;

-- every save and delete now also records the internet address
create or replace function app_private.docs_log() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'DELETE' then
    insert into app_private.docs_audit (by, action, coll, doc_id, ip) values (auth.uid(), 'delete', old.coll, old.id, app_private.req_ip());
    return old;
  end if;
  insert into app_private.docs_audit (by, action, coll, doc_id, bytes, ip)
    values (auth.uid(), lower(tg_op), new.coll, new.id, pg_column_size(new.data), app_private.req_ip());
  return new;
end $$;

-- the staff service writes server-side events
create or replace function public.activity_add(p_user uuid, p_kind text, p_detail text, p_ip text, p_device text)
returns void language sql security definer set search_path = '' as $$
  insert into app_private.activity (user_id, kind, detail, ip, device)
  values (p_user, left(p_kind, 40), left(p_detail, 300), left(p_ip, 60), left(p_device, 60))
$$;
revoke all on function public.activity_add(uuid, text, text, text, text) from public, anon, authenticated;
grant execute on function public.activity_add(uuid, text, text, text, text) to service_role;

-- phones report sign-outs and downloads; who and from where is filled in by the server
create or replace function public.log_event(p_kind text, p_detail text, p_device text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or p_kind not in ('signout', 'download') then return; end if;
  insert into app_private.activity (user_id, kind, detail, ip, device)
  values (auth.uid(), p_kind, left(p_detail, 200), app_private.req_ip(), left(p_device, 40));
end $$;
revoke all on function public.log_event(text, text, text) from public, anon;
grant execute on function public.log_event(text, text, text) to authenticated;

-- admin reads everything, newest first
create or replace function public.activity_feed(p_since timestamptz, p_limit int default 3000)
returns table (at timestamptz, src text, kind text, user_id uuid, who text, role text, detail text, coll text, doc_id text, bytes int, ip text, device text)
language sql stable security definer set search_path = '' as $$
  select * from (
    select a.at, 'event', a.kind, a.user_id, p.name, p.role, a.detail, null::text, null::text, null::int, a.ip, a.device
      from app_private.activity a left join public.profiles p on p.id = a.user_id
      where a.at >= p_since
    union all
    select d.at, 'data', d.action, d.by, p.name, p.role, null, d.coll, d.doc_id, d.bytes, d.ip, null
      from app_private.docs_audit d left join public.profiles p on p.id = d.by
      where d.at >= p_since
  ) x
  where app_private.my_level() >= 3
  order by 1 desc
  limit least(greatest(p_limit, 1), 10000)
$$;
revoke all on function public.activity_feed(timestamptz, int) from public, anon;
grant execute on function public.activity_feed(timestamptz, int) to authenticated;

-- keep the earlier sign-in entries
insert into app_private.activity (at, user_id, kind, detail, device)
  select at, user_id, 'signin', 'recorded by the phone (before 21 Dec 2026)', device from public.signin_log;
