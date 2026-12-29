-- Payments check: parties that admin or a manager has looked at and marked "Checked, it's fine".
-- One record per party (party key, amount not explained when checked, who and when). Admin and managers read and save them;
-- salesmen only get a yes/no flag per party inside their own copy.
insert into public.coll_rules (coll, read_role, write_role, own) values ('bchk', 'manager', 'manager', false)
on conflict (coll) do nothing;
