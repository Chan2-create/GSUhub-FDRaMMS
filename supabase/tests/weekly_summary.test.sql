-- The weekly summary's content and recipients (2026-12-02).

begin;
select tests.create_fixtures();
select plan(13);

-- The demo data, when the tests run after `supabase db reset`, set aside
-- (2026-12-22): it is recent, so it fell in the week and the counts were
-- the fixtures' plus its own. Moved out of every week the summary reads,
-- and archived; rolled back with the rest.
update public.damage_reports
set submitted_at = now() - interval '400 days', archived_at = now() - interval '400 days'
where id in (select key from tests.pre_existing where tbl = 'damage_reports');
update public.work_orders
set completed_at = case when completed_at is not null then now() - interval '400 days' end,
    archived_at = now() - interval '400 days'
where id in (select key from tests.pre_existing where tbl = 'work_orders');

-- ---------------------------------------------------------------- content

select is(
  (select public.weekly_summary(now() + interval '1 minute') ->> 'newReports'),
  '4',
  'the reports filed in the week are counted'
);
select is(
  (select public.weekly_summary(now() + interval '10 days') ->> 'newReports'),
  '0',
  '…and only that week''s'
);
select is(
  (select public.weekly_summary(now() + interval '10 days') ->> 'stuck'),
  '2',
  'stuck: the Pending report and the assigned one not started, past their limits'
);

update public.work_orders set scheduled_for = now() - interval '3 days' where id = 'w-1';
select is(
  (select public.weekly_summary(now() + interval '1 minute') ->> 'overdue'),
  '1',
  'a work order past its day and not finished is overdue'
);
update public.work_orders set completed_at = now() where id = 'w-1';
select is(
  (select public.weekly_summary(now() + interval '1 minute') ->> 'completed'),
  '1',
  'work finished in the week is counted as completed…'
);
select is(
  (select public.weekly_summary(now() + interval '1 minute') ->> 'overdue'),
  '0',
  '…and is no longer overdue'
);

select is(
  (select public.weekly_summary(now() + interval '1 minute') -> 'topBuildings' -> 0 ->> 'building'),
  'Engineering Building',
  'the building with the most open reports comes first'
);

update public.inventory_items set minimum_threshold = 1000 where id = 'i-1';
select is(
  (select public.weekly_summary(now() + interval '1 minute') -> 'lowStock' -> 0 ->> 'name'),
  'LED Bulbs',
  'a material at or below its alert level is listed'
);

-- ---------------------------------------------------------------- who gets it

select is(
  tests.attempt('u-admin', $$select public.set_admin_preference('weeklySummary', '{"enabled": true, "day": "friday"}')$$),
  'ok',
  'an administrator asks for it on Fridays'
);
select is(
  (select string_agg(user_id, ',') from public.weekly_summary_recipients('friday'))
    || ' / ' || coalesce((select string_agg(user_id, ',') from public.weekly_summary_recipients('monday')), 'none'),
  'u-admin / none',
  'they are sent it on Fridays, and not on Mondays'
);

-- ---------------------------------------------------------------- access

select is(
  tests.attempt('u-req', $$select public.weekly_summary_preview()$$),
  'PT403',
  'only an administrator sees the preview'
);
select is(
  tests.attempt('u-admin', $$select public.weekly_summary_recipients('friday')$$),
  'PT403',
  'the list of recipients and their addresses is for the Edge Function alone'
);
select is(
  tests.query_with_claims('{"role": "service_role"}', $$select string_agg(user_id, ',') from public.weekly_summary_recipients('friday')$$),
  'u-admin',
  '…which reads it under the service role'
);

select * from finish();
rollback;
