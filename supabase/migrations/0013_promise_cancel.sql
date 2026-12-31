-- Promises cancelled by admin or a manager (wrong entry, party disputes it). One record per visit: visit id, party,
-- salesman, amount, promised date, who and when. Everyone signed in reads them so the promise leaves every list;
-- only admin and managers save or remove them.
insert into public.coll_rules (coll, read_role, write_role, own) values ('pcan', 'salesman', 'manager', false)
on conflict (coll) do nothing;
