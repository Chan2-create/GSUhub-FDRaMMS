-- The stuck-report limits in Settings (2026-12-01).

begin;
select tests.create_fixtures();
select plan(6);

select is(
  (select data from public.app_config where id = 'stuck_reports'),
  '{"pendingDays": 2, "underReviewDays": 2, "assignedDays": 3}'::jsonb,
  'the migration stores the defaults: 2, 2 and 3 working days'
);
select is(
  tests.attempt('u-admin', $$select public.update_config('stuck_reports',
    '{"pendingDays": 3, "underReviewDays": 5, "assignedDays": 7}')$$),
  'ok',
  'an administrator changes them'
);
select is(
  (select data ->> 'underReviewDays' from public.app_config where id = 'stuck_reports'),
  '5',
  '…and they are saved'
);
select is(
  tests.error_of('u-admin', $$select public.update_config('stuck_reports',
    '{"pendingDays": 0, "underReviewDays": 2, "assignedDays": 3}')$$),
  'Each limit is a whole number of working days from 1 to 60.',
  'a limit under one working day is refused'
);
select is(
  tests.error_of('u-admin', $$select public.update_config('stuck_reports',
    '{"pendingDays": 2.5, "underReviewDays": 2, "assignedDays": 3}')$$),
  'Each limit is a whole number of working days from 1 to 60.',
  'a part of a day is refused'
);
select is(
  tests.error_of('u-admin', $$select public.update_config('something_else', '{}')$$),
  'There are no settings called something_else.',
  'the earlier ids are still checked as before'
);

select * from finish();
rollback;
