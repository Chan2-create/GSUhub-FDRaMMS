-- No work for someone on leave (20261219100000_no_work_for_someone_on_leave):
-- the database refuses it too, whichever way the work is given.

begin;
select tests.create_fixtures();
select plan(8);

-- r-3 approved and classified, ready to assign; Marcus Wright (u-tech)
-- holds w-1 and goes on leave.
update public.damage_reports
set status = 'approved', category = 'electrical', official_priority = 'low'
where id = 'r-3';
update public.users set availability = 'onLeave' where id = 'u-tech';

select is(
  tests.error_of('u-admin', $$select public.assign_work_order('r-3', 'u-tech')$$),
  'Marcus Wright is on leave and cannot take work. Choose someone who is not on leave.',
  'a new work order is not given to someone on leave'
);
select is(
  (select work_order_id from public.damage_reports where id = 'r-3'),
  null::text,
  '…and the report stays unassigned'
);
select is(
  tests.error_of('u-admin', $$select public.reassign_work_order('w-2', 'u-tech', 'Juan is busy.')$$),
  'Marcus Wright is on leave and cannot take work. Choose someone who is not on leave.',
  'nor is work handed over to them'
);
select is(
  (select assigned_personnel_ids from public.work_orders where id = 'w-2'),
  array['u-tech2'],
  '…and the work stays with who had it'
);

-- What they held before their leave stays theirs, and moves on.
select lives_ok(
  $$update public.work_orders
    set assigned_personnel_ids = assigned_personnel_ids, updated_at = now()
    where id = 'w-1'$$,
  'work already theirs is not refused when it changes'
);
select is(
  tests.attempt('u-admin', $$select public.reassign_work_order('w-1', 'u-tech2', 'Marcus is on leave.')$$),
  'ok',
  'and it can be handed to someone else'
);

-- Back from leave, they take work again.
update public.users set availability = 'available' where id = 'u-tech';
select is(
  tests.attempt('u-admin', $$select public.assign_work_order('r-3', 'u-tech')$$),
  'ok',
  'back from leave, they are assigned as before'
);
select is(
  (select assigned_personnel_ids from public.work_orders w
   join public.damage_reports r on r.work_order_id = w.id where r.id = 'r-3'),
  array['u-tech'],
  '…and hold the new work order'
);

select * from finish();
rollback;
