-- What the requestor's report page says about the work (2026-12-22,
-- 20261222120000): who made each step, the material steps, and the
-- planned day and the work done.

begin;
select tests.create_fixtures();
select plan(26);

-- ---------------------------------------------------------------- who

select is(
  (select array[changed_by_role, coalesce(changed_by_name, '-')]
     from public.report_status_history where id = 'h-3'),
  array['requestor', '-'],
  'an entry the requestor made says so, without a name'
);

select is(
  tests.attempt('u-admin', $$select public.transition_report('r-3', 'underReview')$$),
  'ok',
  'GSU takes a report up for review'
);
select is(
  (select array[status, changed_by_role, coalesce(changed_by_name, '-')]
     from public.report_status_history
     where report_id = 'r-3' and status = 'underReview'),
  array['underReview', 'admin', '-'],
  '…the entry says GSU made it, and never which administrator'
);

insert into public.report_status_history (id, report_id, status, changed_by, changed_by_role, changed_by_name)
values ('h-forged', 'r-3', 'underReview', 'u-req', 'admin', 'Ramon Dela Cruz');
select is(
  (select array[changed_by_role, coalesce(changed_by_name, '-')]
     from public.report_status_history where id = 'h-forged'),
  array['requestor', '-'],
  'who made an entry comes from their account, whatever the writer said'
);

insert into public.report_status_history (id, report_id, status, changed_by)
values ('h-system', 'r-3', 'underReview', 'system');
select is(
  (select coalesce(changed_by_role, '-') || ':' || coalesce(changed_by_name, '-')
     from public.report_status_history where id = 'h-system'),
  '-:-',
  'an entry GSUhub made itself names nobody'
);

select is(
  tests.attempt('u-admin', $$update public.report_status_history set changed_by_name = 'x' where id = 'h-3'$$),
  '42501',
  'the history is still insert-only'
);

-- ---------------------------------------------------------------- materials

-- The fixtures' own requests out of the way first: declining a request
-- nothing was waiting for adds nothing.
select is(
  tests.attempt('u-admin', $$select public.decline_material_request('m-1', 'Filed twice.')$$)
    || ':' || tests.attempt('u-admin', $$select public.decline_material_request('m-2', 'Filed twice.')$$),
  'ok:ok',
  'GSU declines the requests already there'
);
select is(
  (select count(*)::int from public.report_status_history where step is not null),
  0,
  '…declining a request nothing was waiting for puts nothing on the timeline'
);

select is(
  tests.attempt('u-tech', $$select public.submit_material_request('m-new', 'w-1', '[{"inventoryItemId":"i-1","quantity":2}]')$$),
  'ok',
  'the technician asks GSU for materials'
);
select is(
  (select array[status, step, changed_by, changed_by_role, changed_by_name, note]
     from public.report_status_history
     where report_id = 'r-1' and step = 'waitingForMaterials'),
  array['inProgress', 'waitingForMaterials', 'u-tech', 'maintenancePersonnel', 'Marcus Wright',
        'Waiting for materials: the technician asked GSU for what the work needs.'],
  '…"waiting" goes on the report, by them, under the report''s own status'
);

select is(
  tests.attempt('u-tech', $$select public.submit_material_request('m-more', 'w-1', '[{"inventoryItemId":"i-1","quantity":1}]')$$),
  'ok',
  'the technician asks for more while the first is still waiting'
);
select is(
  (select count(*)::int from public.report_status_history
     where report_id = 'r-1' and step = 'waitingForMaterials'),
  1,
  '…the report is already waiting: no second step'
);

select is(
  tests.attempt('u-admin', $$select public.approve_material_request('m-new')$$),
  'ok',
  'GSU approves the first'
);
select is(
  (select count(*)::int from public.report_status_history
     where report_id = 'r-1' and step = 'materialsReady'),
  0,
  '…not ready while another is still waiting'
);

select is(
  tests.attempt('u-admin', $$select public.decline_material_request('m-more', 'Out of stock.')$$),
  'ok',
  'GSU declines the second'
);
select is(
  (select array[status, step, changed_by, changed_by_role, coalesce(changed_by_name, '-'), note]
     from public.report_status_history
     where report_id = 'r-1' and step = 'materialsReady'),
  array['inProgress', 'materialsReady', 'u-admin', 'admin', '-',
        'Materials ready: GSU approved the materials, so the work can go on.'],
  '…nothing is waiting and GSU approved one: ready, by GSU'
);

select is(
  tests.attempt('u-tech2', $$select public.submit_material_request('m-pipe', 'w-2', '[{"inventoryItemId":"i-1","quantity":1}]')$$),
  'ok',
  'materials asked for before the work has started'
);
select is(
  (select status from public.report_status_history
     where report_id = 'r-2' and step = 'waitingForMaterials'),
  'assigned',
  '…waiting, under Assigned'
);
select is(
  tests.attempt('u-admin', $$select public.decline_material_request('m-pipe', 'Use the spare one.')$$),
  'ok',
  'GSU declines the only request'
);
select is(
  (select count(*)::int from public.report_status_history
     where report_id = 'r-2' and step = 'materialsReady'),
  0,
  '…nothing was approved, so nothing is ready'
);

-- ---------------------------------------------------------------- the work

update public.work_orders set scheduled_for = '2026-12-28 01:00:00+00' where id = 'w-2';
select is(
  tests.query_as('u-req2', $$select public.report_work_details('r-2')::text$$),
  '{"plannedFor": "2026-12-28T01:00:00+00:00"}',
  'an assigned report: the day the work is planned for'
);
select is(
  tests.query_as('u-req', $$select public.report_work_details('r-3')::text$$),
  '{}',
  'a report with no work order yet: nothing'
);

insert into public.accomplishment_reports (id, work_order_id, submitted_by, completion_notes, photo_urls, submitted_at)
values ('ac-later', 'w-1', 'u-tech', 'Replaced the ballast and two tubes.',
  array['https://example.test/after-1.jpg'], now() + interval '1 hour');
update public.damage_reports set status = 'forReview' where id = 'r-1';
update public.work_orders set scheduled_for = '2026-12-28 01:00:00+00' where id = 'w-1';
select is(
  tests.query_as('u-req', $$select public.report_work_details('r-1') -> 'workDone' ->> 'description'$$)
    || ' | ' || tests.query_as('u-req', $$select public.report_work_details('r-1') -> 'workDone' ->> 'technicianName'$$)
    || ' | ' || tests.query_as('u-req', $$select public.report_work_details('r-1') -> 'workDone' ->> 'photoUrls'$$),
  'Replaced the ballast and two tubes. | Marcus Wright | ["https://example.test/after-1.jpg"]',
  'work sent in: what the technician wrote, their name and photos, from their latest report'
);
select is(
  tests.query_as('u-req', $$select (public.report_work_details('r-1') ? 'plannedFor')::text$$),
  'false',
  '…and no planned day once the work is done'
);

select is(
  tests.query_as('u-req2', $$select public.report_work_details('r-1')::text$$)
    || ' ' || tests.query_as('u-inactive', $$select public.report_work_details('r-4')::text$$),
  'ERROR PT404 ERROR PT404',
  'nobody else''s report, and nothing for a deactivated account'
);
select is(
  tests.query_as(null, $$select public.report_work_details('r-1')::text$$),
  'ERROR 42501',
  'nothing for anyone signed out'
);

select * from finish();
rollback;
