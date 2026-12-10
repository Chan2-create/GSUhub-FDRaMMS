-- GSU puts work on hold, or resumes it, from the console
-- (20261210150000_gsu_hold): no diagnosis needed for GSU, and the
-- technicians on the work are told.

begin;
select tests.create_fixtures();
select plan(14);

-- w-1 is in progress, assigned to u-tech, diagnosed (fixture). w-g is
-- in progress with no diagnosis yet; w-2 has not started.
insert into public.work_orders (id, report_ids, title, description, category, priority, status,
  assigned_personnel_ids, created_by)
values ('w-g', array['r-3'], 'Broken chair', 'A leg.', 'carpentry', 'low', 'inProgress', array['u-tech'], 'u-admin');
update public.damage_reports set status = 'inProgress', work_order_id = 'w-g' where id = 'r-3';

-- ------------------------------------------------------------ GSU holds

select is(
  tests.error_of('u-admin', $$select public.hold_work_order('w-g', '   ')$$),
  'Say why the work is on hold: what it is waiting for.',
  'GSU says why too'
);
select is(
  tests.attempt('u-admin', $$select public.hold_work_order('w-g', 'Waiting for access: the room is locked.')$$),
  'ok',
  'GSU holds work before anyone has recorded a diagnosis'
);
select is(
  (select array[w.status, r.status, w.hold_reason]
     from public.work_orders w, public.damage_reports r where w.id = 'w-g' and r.id = 'r-3'),
  array['onHold', 'onHold', 'Waiting for access: the room is locked.'],
  '…the work order and its report are on hold, with the reason'
);
select is(
  (select body from public.notifications
   where recipient_id = 'u-tech' and type = 'workOnHold' and related_entity_id = 'w-g'),
  'Ramon Dela Cruz put #W-G (Broken chair) on hold. Stop the work until it is resumed. '
    || 'Reason: Waiting for access: the room is locked.',
  '…and the technician on it is told'
);
select ok(
  exists (select 1 from public.notifications
          where recipient_id = 'u-req' and related_entity_id = 'r-3' and title = 'Work on hold'),
  '…as is the requestor, as before'
);
select is(
  tests.attempt('u-admin', $$select public.resume_work_order('w-g')$$),
  'ok',
  'GSU resumes it'
);
select is(
  (select body from public.notifications
   where recipient_id = 'u-tech' and type = 'workResumed' and related_entity_id = 'w-g'),
  'Ramon Dela Cruz resumed #W-G (Broken chair). You can carry on with the work.',
  '…and the technician is told to carry on'
);

-- ------------------------------------------------------------ technician

select is(
  tests.error_of('u-tech', $$select public.hold_work_order('w-g', 'Waiting for glue.')$$),
  'Record the diagnosis first: what you found.',
  'a technician still records the diagnosis first'
);
select is(
  tests.attempt('u-tech', $$select public.hold_work_order('w-1', 'Waiting for a ballast.')$$),
  'ok',
  'the technician holds diagnosed work'
);
select is(
  (select count(*)::integer from public.notifications
   where recipient_id = 'u-tech' and type = 'workOnHold' and related_entity_id = 'w-1'),
  0,
  '…and is not told of their own hold'
);
select is(
  (select count(*)::integer from public.notifications
   where recipient_id = 'u-tech-off' and type = 'workOnHold' and related_entity_id = 'w-1'),
  1,
  '…while the other technician on it is'
);
select is(
  tests.attempt('u-tech', $$select public.resume_work_order('w-1')$$),
  'ok',
  'the technician resumes it'
);
select is(
  (select count(*)::integer from public.notifications
   where recipient_id = 'u-tech' and type = 'workResumed' and related_entity_id = 'w-1'),
  0,
  '…not told of their own resume either'
);

-- ------------------------------------------------------------ not started

select is(
  tests.error_of('u-admin', $$select public.hold_work_order('w-2', 'Waiting for parts.')$$),
  'Only work in progress can go on hold. This work order is Pending.',
  'work not started does not go on hold, even for GSU'
);

select * from finish();
rollback;
