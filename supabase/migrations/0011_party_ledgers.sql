-- Party ledgers exported from Tally (Ledger Vouchers), one record per party. Admin and managers read and save them.
-- They fill in what the Sales and Receipts files miss: credit notes, journals, debit notes, discounts and late receipts.
insert into public.coll_rules (coll, read_role, write_role, own) values ('pled', 'manager', 'manager', false)
on conflict (coll) do nothing;
