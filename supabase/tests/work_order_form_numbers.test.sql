-- Work Order Form numbers (20261213160000_work_order_form_numbers):
-- WOF-<building code>-<year>-<number>, the code set by the administrator.

begin;
select tests.create_fixtures();
select plan(16);

-- ---------------------------------------------------------------- codes

select is(
  tests.attempt('u-admin', $$select public.create_building('Administration Building', code => ' a ')$$),
  'ok',
  'an administrator adds a building with its code'
);
select is(
  (select code from public.buildings where name = 'Administration Building'),
  'A',
  '…kept in capitals, without spaces around it'
);
select is(
  tests.error_of('u-admin', $$select public.create_building('Annex', code => 'a')$$),
  'The code A is already Administration Building''s.',
  'one building to a code'
);
select is(
  tests.error_of('u-admin', $$select public.create_building('Annex', code => 'A-1')$$),
  'Use letters and digits for the code, at most 10, with no spaces: A, AB, FACET.',
  'letters and digits only: the hyphen separates the parts of the number'
);
select is(
  tests.error_of('u-admin', $$select public.create_building('Annex', code => 'gen')$$),
  'GEN is kept for work in a room with no building. Choose another code.',
  'GEN is kept for rooms with no building'
);
select is(
  tests.attempt('u-admin', $$select public.create_building('Old Hall')$$),
  'ok',
  'a building may be added without one, as an older console does'
);
select is(
  tests.attempt('u-admin', format(
    $$select public.update_building(%L, 'Administration Building', 'By the gate')$$,
    (select id from public.buildings where name = 'Administration Building'))),
  'ok',
  'an edit from an older console, without the code…'
);
select is(
  (select code from public.buildings where name = 'Administration Building'),
  'A',
  '…keeps the code'
);
select is(
  tests.attempt('u-admin', format(
    $$select public.update_building(%L, 'Old Hall', code => 'OH')$$,
    (select id from public.buildings where name = 'Old Hall'))),
  'ok',
  'an administrator sets a code on an edit'
);
select is(
  tests.attempt('u-req', $$select public.create_building('Library', code => 'LIB')$$),
  'PT403',
  'only an administrator adds buildings'
);

-- ---------------------------------------------------------------- numbers

-- r-3 is in the Administration Building's room; r-x in a room of no
-- building. Both approved and classified, ready to assign.
update public.facilities
set building_id = (select id from public.buildings where name = 'Administration Building')
where id = 'f-1';
insert into public.facilities (id, name, building_name, room_identifier, qr_code, is_active)
values ('f-x', 'Field', 'Field', 'Bleachers', 'FAC-F-X', true);
insert into public.damage_reports (id, reporter_id, reporter_name, title, description,
    requestor_priority, status, facility_id, category, official_priority) values
  ('r-x', 'u-req', 'Maria Santos', 'Broken bench', 'A plank.', 'low', 'approved', 'f-x',
    'carpentry', 'low');
update public.damage_reports
set status = 'approved', category = 'carpentry', official_priority = 'low'
where id = 'r-3';

select is(
  tests.attempt('u-admin', $$select public.assign_work_order('r-3', 'u-tech')$$),
  'ok',
  'GSU assigns the report in the Administration Building'
);
select matches(
  (select w.ref_no from public.work_orders w join public.damage_reports r on r.work_order_id = w.id
   where r.id = 'r-3'),
  '^WOF-A-' || app.ref_year(now()) || '-1[0-9]{3}$',
  '…and its work order is WOF-A-<year>-1…'
);
select is(
  tests.attempt('u-admin', $$select public.assign_work_order('r-x', 'u-tech')$$),
  'ok',
  'GSU assigns the report in a room of no building'
);
select is(
  (select w.ref_no from public.work_orders w join public.damage_reports r on r.work_order_id = w.id
   where r.id = 'r-x'),
  'WOF-GEN-' || app.ref_year(now()) || '-'
    || (substring((select w.ref_no from public.work_orders w
                   join public.damage_reports r on r.work_order_id = w.id
                   where r.id = 'r-3') from '[0-9]+$')::integer + 1),
  '…GEN, and the next number of the year: one count across every building'
);

update public.buildings set code = 'ADM'
where name = 'Administration Building';
select matches(
  (select w.ref_no from public.work_orders w join public.damage_reports r on r.work_order_id = w.id
   where r.id = 'r-3'),
  '^WOF-A-',
  'a number keeps its code when the building''s code changes'
);

-- A new year starts at 1001.
insert into public.work_orders (id, report_ids, title, description, category, priority,
    created_by, created_at, facility_id) values
  ('GenWofW000000000001', array['r-x'], 'Bench', 'A plank.', 'carpentry', 'low', 'u-admin',
    '2032-03-01 08:00:00+00', 'f-1');
select is(
  (select ref_no from public.work_orders where id = 'GenWofW000000000001'),
  'WOF-ADM-2032-1001',
  'each year counts from 1001'
);

select * from finish();
rollback;
