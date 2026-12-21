-- Stock from Tally's Stock Summary.
-- stockq: items and quantities, readable by every signed-in staff member (salesmen see stock on the Rates screen).
-- stockv: stock value and rate, which are at cost, readable by the admin only.
insert into public.coll_rules(coll, read_role, write_role, own) values
  ('stockq', 'salesman', 'manager', false),
  ('stockv', 'admin',    'admin',   false)
on conflict (coll) do update set read_role = excluded.read_role, write_role = excluded.write_role, own = excluded.own;
