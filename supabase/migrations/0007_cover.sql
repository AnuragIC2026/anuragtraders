-- A salesman can record a visit for another salesman's party (travelling with / covering for him).
-- 1. pdir: a small list of all parties (name, area, dues) per salesman, written by admin/manager. Salesmen get one salesman's part at a time through the staff function (logged).
insert into public.coll_rules(coll, read_role, write_role, own) values ('pdir','manager','manager',false)
on conflict (coll) do update set read_role = excluded.read_role, write_role = excluded.write_role, own = excluded.own;

-- 2. visits: the party's salesman (data.s) and the salesman he travelled with (data.w) can also read the visit.
--    Writing is unchanged: the row is always owned by the salesman who saved it.
drop policy if exists "read by role" on public.docs;
create policy "read by role" on public.docs for select using (
  app_private.can_read2(coll, owner)
  or (coll = 'visits' and app_private.my_salesman() is not null
      and (upper(data->>'s') = app_private.my_salesman() or upper(data->>'w') = app_private.my_salesman()))
);
