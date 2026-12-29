-- Proforma invoices (PI): made in the app by the admin and managers. Nothing is written to Tally.
-- pi: one record per PI. pdet: party bill-to details (address, GSTIN...). pitem: item HSN, GST % and unit.
insert into public.coll_rules (coll, read_role, write_role, own) values
  ('pi', 'manager', 'manager', false),
  ('pdet', 'manager', 'manager', false),
  ('pitem', 'manager', 'manager', false)
on conflict (coll) do nothing;

-- running PI number per financial year, handed out one at a time so two people never get the same number
create table if not exists app_private.pi_seq (fy text primary key, n integer not null default 0);
alter table app_private.pi_seq enable row level security;

create or replace function public.pi_next(p_fy text) returns integer
  language plpgsql security definer set search_path to ''
as $$
declare v integer;
begin
  if app_private.my_level() < 2 or app_private.my_ro() then raise exception 'not allowed'; end if;
  if p_fy !~ '^[0-9]{4}-[0-9]{2}$' then raise exception 'bad year'; end if;
  insert into app_private.pi_seq (fy, n) values (p_fy, 1)
    on conflict (fy) do update set n = app_private.pi_seq.n + 1
    returning n into v;
  return v;
end $$;

revoke all on function public.pi_next(text) from public, anon;
grant execute on function public.pi_next(text) to authenticated;
