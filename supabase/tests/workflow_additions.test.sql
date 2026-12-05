-- The steps from GSU's paper forms (20261205120000_workflow_additions):
-- diagnosis, on hold, issuing and returning unused materials, the
-- requestor's confirmation (and rework), automatic confirmation, and the
-- date needed.

begin;
select tests.create_fixtures();
select plan(49);

-- w-1 is in progress, assigned to u-tech, diagnosed (fixture); r-1 is its
-- report, filed by u-req. i-1 holds 20 units; 2 recorded as used on w-1,
-- 4 pre-assigned to it.

-- ------------------------------------------------------------ diagnosis

select is(
  tests.attempt('u-tech', $$select public.record_diagnosis('w-1', '  Two ballasts are burnt out. ')$$),
  'ok',
  'the technician records what they found'
);
select is(
  (select array[diagnosis, diagnosed_by] from public.work_orders where id = 'w-1'),
  array['Two ballasts are burnt out.', 'u-tech'],
  '…on the work order'
);
select is(
  (select note from public.report_status_history
   where report_id = 'r-1' and status = 'diagnosed' order by changed_at desc limit 1),
  'Two ballasts are burnt out.',
  '…and on the report''s timeline'
);
select is(
  (select description from public.audit_logs
   where entity_id = 'w-1' and description like 'Diagnosis%' order by "timestamp" desc limit 1),
  'Diagnosis changed on #W-1',
  '…audited'
);
select is(
  tests.error_of('u-tech', $$select public.record_diagnosis('w-1', '   ')$$),
  'Say what you found: the cause of the damage.',
  'a diagnosis says something'
);
select is(
  tests.attempt('u-tech2', $$select public.record_diagnosis('w-1', 'Not mine.')$$),
  'PT403',
  'only the technician on the work, or GSU'
);
select is(
  tests.error_of('u-tech2', $$select public.record_diagnosis('w-2', 'Too early.')$$),
  'Start the work before recording what you found.',
  'not before the work has started'
);

-- ------------------------------------------------------------ on hold

select is(
  tests.attempt('u-tech', $$select public.set_work_order_status('w-1', 'onHold')$$),
  'PT403',
  'on hold is not a plain status change'
);
select is(
  tests.error_of('u-admin', $$select public.set_work_order_status('w-1', 'onHold')$$),
  'Put the work on hold with a reason.',
  '…not even for GSU: it takes a reason'
);
select is(
  tests.error_of('u-tech', $$select public.hold_work_order('w-1', '  ')$$),
  'Say why the work is on hold: what it is waiting for.',
  'a hold says why'
);
select is(
  tests.attempt('u-tech', $$select public.hold_work_order('w-1', 'Waiting for a replacement ballast.')$$),
  'ok',
  'the technician puts the work on hold'
);
select is(
  (select array[w.status, r.status, w.hold_reason]
     from public.work_orders w, public.damage_reports r where w.id = 'w-1' and r.id = 'r-1'),
  array['onHold', 'onHold', 'Waiting for a replacement ballast.'],
  '…the work order and its report are on hold, with the reason'
);
select is(
  (select note from public.report_status_history
   where report_id = 'r-1' and status = 'onHold' order by changed_at desc limit 1),
  'Waiting for a replacement ballast.',
  '…the reason is on the requestor''s timeline'
);
select is(
  (select body from public.notifications
   where recipient_id = 'u-req' and related_entity_id = 'r-1' and title = 'Work on hold'),
  'Work on your report "Flickering lights" is on hold: Waiting for a replacement ballast.',
  '…and the requestor is told why'
);
select is(
  (select count(*)::integer from public.notifications
   where type = 'workOnHold' and related_entity_id = 'w-1' and recipient_id = 'u-admin'),
  1,
  '…as is GSU'
);
select is(
  tests.error_of('u-tech', $$select public.submit_accomplishment('ac-h', 'w-1', 'Done.', array['x.jpg'])$$),
  'Resume the work before marking it complete.',
  'work on hold is not filed'
);
select is(
  tests.attempt('u-tech', $$select public.resume_work_order('w-1')$$),
  'ok',
  'the technician resumes it'
);
select is(
  (select array[w.status, r.status, coalesce(w.hold_reason, '-')]
     from public.work_orders w, public.damage_reports r where w.id = 'w-1' and r.id = 'r-1'),
  array['inProgress', 'inProgress', '-'],
  '…back in progress, the reason cleared'
);
select ok(
  exists (select 1 from public.notifications
          where recipient_id = 'u-req' and related_entity_id = 'r-1' and title = 'Work resumed'),
  '…the requestor is told it resumed'
);
select is(
  tests.error_of('u-tech', $$select public.resume_work_order('w-1')$$),
  'This work order is not on hold.',
  'only work on hold resumes'
);
insert into public.work_orders (id, report_ids, title, description, category, priority, status,
  assigned_personnel_ids, created_by)
values ('w-new', array['r-3'], 'Broken chair', 'A leg.', 'carpentry', 'low', 'inProgress', array['u-tech'], 'u-admin');
update public.damage_reports set status = 'inProgress', work_order_id = 'w-new' where id = 'r-3';
select is(
  tests.error_of('u-tech', $$select public.hold_work_order('w-new', 'Waiting for glue.')$$),
  'Record the diagnosis first: what you found.',
  'a hold needs the diagnosis first'
);
select is(
  tests.error_of('u-tech', $$select public.submit_accomplishment('ac-nd', 'w-new', 'Done.', array['x.jpg'])$$),
  'Record the diagnosis first: what you found.',
  '…and so does filing the work'
);

-- ------------------------------------------------------------ unused materials

select is(
  tests.attempt('u-tech', $$select public.issue_material('w-1', 'i-1', 3)$$),
  'PT403',
  'only GSU issues material'
);
select is(
  tests.attempt('u-admin', $$select public.issue_material('w-1', 'i-1', 3)$$),
  'ok',
  'GSU issues pre-assigned material'
);
select is(
  (select quantity_available from public.inventory_items where id = 'i-1'),
  17::double precision,
  '…and it leaves the store'
);
select is(
  tests.error_of('u-admin', $$select public.issue_material('w-1', 'i-1', 2)$$),
  'Only 1 unit of LED Bulbs is pre-assigned and not yet issued.',
  'not more than was pre-assigned'
);
select is(
  tests.error_of('u-tech', $$select public.return_unused_material('w-1', 'i-1', 2)$$),
  'Only 1 unit of LED Bulbs is unused: 3 issued, 2 used, 0 returned.',
  'used and returned never come to more than was issued'
);
select is(
  tests.attempt('u-tech', $$select public.return_unused_material('w-1', 'i-1', 1, 'One left over.')$$),
  'ok',
  'the technician returns what is left'
);
select is(
  (select array[(select quantity_available::text from public.inventory_items where id = 'i-1'),
                (select notes from public.inventory_transactions where type = 'returned' and work_order_id = 'w-1')]),
  array['18', 'One left over.'],
  '…it is back in the store, through the ledger'
);
select is(
  tests.attempt('u-req', $$select * from public.material_reconciliation('w-1')$$),
  'PT403',
  'the reconciliation is not the requestor''s to read'
);
select is(
  tests.attempt('u-tech', $$select * from public.material_reconciliation('w-1')$$),
  'ok',
  '…but the technician on the work reads it'
);
select is(
  (select array[t.issued, t.used, t.returned]
     from app.material_balance('w-1', 'i-1') t),
  array[3, 2, 1]::double precision[],
  '…issued 3, used 2, returned 1'
);
select is(
  tests.attempt('u-tech', $$select public.submit_accomplishment('ac-r', 'w-1', 'Replaced the ballasts.',
    array['x.jpg'],
    '[{"inventoryItemId":"i-1","itemName":"LED Bulbs","quantityUsed":2,"unitOfMeasurement":"units"}]')$$),
  'ok',
  'filing the work afterwards'
);
select is(
  (select array[(select quantity_available::text from public.inventory_items where id = 'i-1'),
                (select count(*)::text from public.inventory_transactions
                 where type = 'consumption' and accomplishment_report_id = 'ac-r')]),
  array['18', '0'],
  '…takes nothing more off stock: the 2 used came from what was issued'
);

-- ------------------------------------------------------------ conformed by

-- The fixtures rate r-1 already; this flow rates it afresh.
delete from public.feedback where id = 'r-1';

select is(
  tests.attempt('u-admin', $$select public.review_accomplishment('ac-r', true)$$),
  'ok',
  'GSU signs the work off'
);
select is(
  tests.error_of('u-req', $$select public.rate_service('r-1', 5, 5, 5)$$),
  'Confirm whether the repair fixed it before rating the service.',
  'the requestor confirms the repair before rating it'
);
select is(
  tests.error_of('u-req', $$select public.confirm_repair('r-1', false, '  ')$$),
  'Say what is still wrong, so GSU can fix it.',
  'not fixed says what is still wrong'
);
select is(
  tests.attempt('u-req', $$select public.confirm_repair('r-1', false, 'One light still flickers.',
    'damage_reports/u-req/r-1/still.jpg')$$),
  'ok',
  'the requestor says it is not fixed, with a photo'
);
select is(
  (select array[requestor_confirmation, confirmation_note, confirmation_photo_url]
     from public.damage_reports where id = 'r-1'),
  array['notFixed', 'One light still flickers.', 'damage_reports/u-req/r-1/still.jpg'],
  '…recorded on the report'
);
select is(
  (select count(*)::integer from public.notifications
   where type = 'reworkRequested' and related_entity_id = 'r-1' and recipient_id = 'u-admin'),
  1,
  '…and GSU is told, for rework'
);
select is(
  tests.error_of('u-req', $$select public.rate_service('r-1', 5, 5, 5)$$),
  'GSU has been told it is not fixed. Rate the service once the rework is done.',
  '…it is not rated meanwhile'
);
select is(
  tests.attempt('u-admin', $$select public.reopen_for_rework('r-1', 'Check the second fixture.')$$),
  'ok',
  'GSU reopens the work'
);
select is(
  (select array[w.status, r.status, coalesce(r.requestor_confirmation, '-'), w.admin_notes,
                 coalesce(w.completed_at::text, 'not signed off')]
     from public.work_orders w, public.damage_reports r where w.id = 'w-1' and r.id = 'r-1'),
  array['inProgress', 'inProgress', '-', 'Check the second fixture.', 'not signed off'],
  '…in progress again, no longer signed off, the answer cleared, with GSU''s note'
);
select ok(
  exists (select 1 from public.notifications
          where recipient_id = 'u-tech' and related_entity_id = 'w-1' and title = 'Rework needed'),
  '…and the technician is told'
);

-- ------------------------------------------------------------ automatic confirmation

update public.work_orders set status = 'completed', completed_at = now() - interval '14 days'
where id = 'w-1';
update public.damage_reports set status = 'completed' where id = 'r-1';
select app.sweep_confirmations();
select is(
  (select array[requestor_confirmation, confirmed_automatically::text] from public.damage_reports where id = 'r-1'),
  array['fixed', 'true'],
  'with no answer after the set working days, it confirms itself'
);
select is(
  (select note from public.report_status_history
   where report_id = 'r-1' and status = 'confirmed' order by changed_at desc limit 1),
  'Confirmed automatically: no answer within 3 working days of completion.',
  '…and the timeline says so'
);
select is(
  tests.error_of('u-admin', $$select public.update_config('requestor_confirmation', '{"autoConfirmWorkingDays": 0}')$$),
  'Confirm automatically after a whole number of working days from 1 to 30.',
  'the working days are set in Settings, 1 to 30'
);

-- ------------------------------------------------------------ date needed

select is(
  tests.error_of('u-req', $$select public.submit_report('dn-1', 'Leak', 'Water.', 'medium',
    date_needed => app.local_day(now()) - 1)$$),
  'The date needed cannot be in the past.',
  'the date needed is not in the past'
);
select is(
  tests.attempt('u-req', $$select public.submit_report('dn-2', 'Leak', 'Water.', 'medium',
    date_needed => (select d::date from generate_series(app.local_day(now()) + 1,
      app.local_day(now()) + 10, interval '1 day') d where app.is_working_day(d::date) limit 1))$$),
  'ok',
  'the requestor says by when it is needed'
);

select * from finish();
rollback;
