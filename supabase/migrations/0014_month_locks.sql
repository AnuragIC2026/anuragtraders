-- Locked months: one record ('open') saying from which month the admin has opened months again for a correction.
-- Admin and managers read it (uploads check it); only the admin can open or lock months.
insert into public.coll_rules (coll, read_role, write_role, own) values ('lock', 'manager', 'admin', false)
on conflict (coll) do nothing;
