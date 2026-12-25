-- Tasks: a salesman can read only tasks given to him and tasks for everyone (who = '').
-- Managers and the admin still read all tasks. No data is changed, only who may read it.
update public.coll_rules set own = true where coll = 'tasks';

drop policy if exists "read by role" on public.docs;
create policy "read by role" on public.docs for select using (
  app_private.can_read2(coll, owner)
  or (coll = 'visits' and app_private.my_salesman() is not null
      and (upper(data ->> 's') = app_private.my_salesman() or upper(data ->> 'w') = app_private.my_salesman()))
  or (coll = 'tasks' and app_private.my_salesman() is not null
      and (coalesce(data ->> 'who', '') = '' or upper(data ->> 'who') = app_private.my_salesman()))
);
