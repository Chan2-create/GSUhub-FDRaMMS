-- A report whose work is on hold is still open (20261213150000_on_hold_is_open):
-- a new report of the same damage merges into it, its equipment is kept,
-- and the weekly summary counts it.

begin;
select tests.create_fixtures();
select plan(7);

select ok(app.report_is_open('onHold'), 'On Hold is open');
select ok(not app.report_is_open('merged'), '…and Merged is still not');

-- w-1 is in progress and diagnosed (fixture); GSU holds it, so r-1 is on
-- hold. r-1 is about the Ceiling Fan.
update public.damage_reports set asset_id = 'a-1' where id = 'r-1';
select is(
  tests.attempt('u-admin', $$select public.hold_work_order('w-1', 'Waiting for a ballast.')$$),
  'ok',
  'GSU puts the work on hold'
);

-- ---------------------------------------------------------------- merge

select is(
  tests.attempt('u-admin', $$select public.merge_duplicates('r-1', array['r-3'])$$),
  'ok',
  'a new report of the same damage merges into a report on hold'
);
select is(
  (select array[r.status, r.duplicate_of] from public.damage_reports r where r.id = 'r-3'),
  array['merged', 'r-1'],
  '…and points at it'
);

-- ---------------------------------------------------------------- equipment

select is(
  tests.error_of('u-admin', $$select public.delete_asset('a-1')$$),
  'Ceiling Fan has 1 open report. Finish, reject or merge them first.',
  'equipment with a report on hold is not deleted'
);

-- ---------------------------------------------------------------- summary

-- Only r-1 open: r-2 done, r-3 merged, r-4 done, the demo data set aside.
update public.damage_reports set status = 'completed' where id = 'r-2';
update public.damage_reports set archived_at = now()
where id in (select key from tests.pre_existing where tbl = 'damage_reports');
select is(
  (select public.weekly_summary(now() + interval '1 minute') -> 'topBuildings' -> 0),
  '{"building": "Engineering Building", "open": 1}'::jsonb,
  'the weekly summary counts the report on hold as open'
);

select * from finish();
rollback;
