-- Broken, the fifth condition (20261216100000): a broken tool is in
-- repair, never on the shelf; a poor one still works and stays on it.

begin;
select tests.create_fixtures();
select plan(14);

insert into public.tools (id, tool_code, name, status, condition, qr_code) values
  ('tl-8', 'TL-0008', 'Claw Hammer', 'available', 'good', 'TOOL-TL-0008'),
  ('tl-9', 'TL-0009', 'Hand Saw', 'reserved', 'fair', 'TOOL-TL-0009');

select is(
  (select array[app.is_condition('poor'), app.is_condition('broken'), app.is_condition('lost')]::text
     || app.condition_label('broken')),
  '{t,t,f}Broken',
  'broken is a condition, by its name'
);

-- ---------------------------------------------------------------- added broken

select is(
  tests.attempt('u-admin', $$select public.create_tool('TL-0100', 'Old Grinder', 'broken', 'TOOL-TL-0100')$$),
  'ok',
  'a broken tool can be added'
);
select is(
  (select array[t.status, t.condition, a.description] from public.tools t
     join public.audit_logs a on a.entity_id = t.id where t.tool_code = 'TL-0100'),
  array['inRepair', 'broken', 'Added Old Grinder (TL-0100) to the tools, in repair'],
  '…in repair, not on the shelf'
);

-- ---------------------------------------------------------------- marked broken

select is(
  tests.attempt('u-admin', $$select public.update_tool('tl-8', 'TL-0008', 'Claw Hammer', 'poor', 'TOOL-TL-0008')$$),
  'ok',
  'a tool on the shelf can be marked poor…'
);
select is(
  (select status || ' ' || condition from public.tools where id = 'tl-8'),
  'available poor',
  '…and stays on the shelf'
);
select is(
  tests.attempt('u-admin', $$select public.update_tool('tl-8', 'TL-0008', 'Claw Hammer', 'broken', 'TOOL-TL-0008')$$),
  'ok',
  'a tool on the shelf can be marked broken'
);
select is(
  (select array[t.status, t.condition, a.description, a.changes -> 'status' ->> 'to', a.changes -> 'condition' ->> 'to']
     from public.tools t join public.audit_logs a on a.entity_id = t.id
     where t.id = 'tl-8' and position('broken' in a.description) > 0),
  array['inRepair', 'broken', 'Updated Claw Hammer (TL-0008): broken, sent to repair', 'inRepair', 'broken'],
  '…and goes to repair, on the record'
);
select is(
  tests.error_of('u-tech', $$select public.borrow_tool_by_scan('tl-8', 'TOOL-TL-0008')$$),
  'Claw Hammer cannot be borrowed: it is in repair.',
  'nobody borrows it'
);
select is(
  tests.error_of('u-admin', $$select public.update_tool('tl-9', 'TL-0009', 'Hand Saw', 'broken', 'TOOL-TL-0009')$$),
  'Hand Saw is waiting to be collected; cancel that checkout first.',
  'a tool a technician is coming for is not marked broken behind them'
);

-- ---------------------------------------------------------------- back from repair

select is(
  tests.attempt('u-admin', $$select public.set_tool_status('tl-8', 'available')$$),
  'ok',
  'a repaired tool comes back'
);
select is(
  (select array[t.status, t.condition, a.changes -> 'condition' ->> 'from', a.changes -> 'condition' ->> 'to']
     from public.tools t join public.audit_logs a on a.entity_id = t.id and a.action = 'statusChanged'
     where t.id = 'tl-8'),
  array['available', 'good', 'broken', 'good'],
  '…broken no longer'
);
select is(
  tests.attempt('u-admin', $$select public.update_tool('tl-8', 'TL-0008', 'Claw Hammer', 'fair', 'TOOL-TL-0008')$$)
    || tests.attempt('u-admin', $$select public.set_tool_status('tl-8', 'inRepair')$$)
    || tests.attempt('u-admin', $$select public.set_tool_status('tl-8', 'available')$$),
  'okokok',
  'a fair tool is sent to repair and brought back'
);
select is(
  (select condition from public.tools where id = 'tl-8'),
  'fair',
  '…and one that was not broken keeps its condition'
);
select is(
  tests.attempt('u-tech', $$select public.set_tool_status('tl-8', 'inRepair')$$),
  'PT403',
  'only GSU moves a tool'
);

select * from finish();
rollback;
