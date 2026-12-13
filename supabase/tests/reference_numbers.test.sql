-- Reference numbers (2026-12-11): DR-2026-0042, and for work orders
-- WO-2026-0017 until 2026-12-13, WOF-A-2026-1001 since
-- (work_order_form_numbers.test.sql).

begin;
select tests.create_fixtures();
select plan(10);

select matches(
  (select ref_no from public.damage_reports where id = 'r-3'),
  '^DR-[0-9]{4}-[0-9]{4,}$',
  'a report is numbered when it is filed'
);
select matches(
  (select ref_no from public.work_orders where id = 'w-1'),
  '^WOF-[A-Z0-9]+-[0-9]{4}-[0-9]{4,}$',
  'a work order is numbered when it is raised'
);

-- 2031 has no rows yet, so its count starts at 1. Half past midnight on
-- New Year's Day in Manila is still the last day of 2030 in UTC.
insert into public.damage_reports (id, reporter_id, reporter_name, title, description,
    requestor_priority, submitted_at, ref_no) values
  ('GenRefA0000000000001', 'u-req', 'Maria Santos', 'Door', 'Stuck.', 'low',
    '2030-12-31 16:30:00+00', 'DR-1999-0001'),
  ('GenRefB0000000000002', 'u-req', 'Maria Santos', 'Window', 'Cracked.', 'low',
    '2031-02-01 08:00:00+00', null);

select is(
  (select ref_no from public.damage_reports where id = 'GenRefA0000000000001'),
  'DR-2031-0001',
  'the year is the Philippines'', and a number the insert gives is ignored'
);
select is(
  (select ref_no from public.damage_reports where id = 'GenRefB0000000000002'),
  'DR-2031-0002',
  'the next report of the year takes the next number'
);

insert into public.work_orders (id, report_ids, title, description, category, priority,
    created_by, created_at) values
  ('GenRefW0000000000001', array['GenRefB0000000000002'], 'Window', 'Cracked.', 'plumbing',
    'low', 'u-admin', '2031-02-02 08:00:00+00');
select is(
  (select ref_no from public.work_orders where id = 'GenRefW0000000000001'),
  'WOF-GEN-2031-1001',
  'work orders keep a count of their own'
);

update public.damage_reports set ref_no = 'DR-2031-9999' where id = 'GenRefB0000000000002';
select is(
  (select ref_no from public.damage_reports where id = 'GenRefB0000000000002'),
  'DR-2031-0002',
  'a number never changes'
);

select is(
  app.display_id('GenRefB0000000000002', 'DR'),
  '#DR-2031-0002',
  'a report is named by its number'
);
select is(
  app.display_id('GenRefW0000000000001', 'WO'),
  '#WOF-GEN-2031-1001',
  'so is a work order'
);
select is(
  app.display_id('r-1', 'DR'),
  '#R-1',
  'a seeded id that already reads well is shown as it is'
);
select is(
  app.format_ref_no('DR', 2031, 12345),
  'DR-2031-12345',
  'past 9999 the number grows a digit rather than being cut'
);

select * from finish();
rollback;
